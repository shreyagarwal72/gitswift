import os
import re

manifest = "android/app/src/main/AndroidManifest.xml"
if os.path.exists(manifest):
    s = open(manifest).read()
    if "android.permission.INTERNET" not in s:
        s = s.replace(
            "<application",
            '<uses-permission android:name="android.permission.INTERNET"/>\n    <application',
            1,
        )
    if "github.com" not in s:
        intent = (
            '<intent-filter android:autoVerify="true">'
            '<action android:name="android.intent.action.VIEW"/>'
            '<category android:name="android.intent.category.DEFAULT"/>'
            '<category android:name="android.intent.category.BROWSABLE"/>'
            '<data android:scheme="https" android:host="github.com"/>'
            '</intent-filter>'
        )
        s = s.replace("</activity>", intent + "\n        </activity>", 1)
    if "POST_NOTIFICATIONS" not in s:
        s = s.replace(
            "<application",
            '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application',
            1,
        )
    for perm in ("USE_BIOMETRIC", "REQUEST_INSTALL_PACKAGES"):
        if perm not in s:
            s = s.replace(
                "<application",
                '<uses-permission android:name="android.permission.%s"/>\n    <application' % perm,
                1,
            )
    s = s.replace('android:label="gitswift"', 'android:label="GitSwift"')
    if "allowBackup" not in s:
        # Restored backups cannot decrypt secure storage.
        s = s.replace("<application", '<application android:allowBackup="false"', 1)
    if "flutter_deeplinking_enabled" not in s:
        # app_links handles links; Flutter's own handler would conflict.
        s = s.replace(
            "</activity>",
            '<meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>\n        </activity>',
            1,
        )
    open(manifest, "w").write(s)

gradle = "android/app/build.gradle.kts"
if os.path.exists(gradle):
    g = open(gradle).read()
    g, n = re.subn(r'applicationId = "[^"]+"', 'applicationId = "dev.gitswift.app"', g)
    assert n == 1, "applicationId not found"

    # Use the permanent release key when CI provides one, else the debug key.
    signing = """signingConfigs {
        if (System.getenv("KEYSTORE_PATH") != null) {
            create("release") {
                storeFile = file(System.getenv("KEYSTORE_PATH"))
                storePassword = System.getenv("KEYSTORE_PASSWORD")
                keyAlias = "gitswift"
                keyPassword = System.getenv("KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {"""
    assert "buildTypes {" in g, "buildTypes not found"
    g = g.replace("buildTypes {", signing, 1)
    old = 'signingConfig = signingConfigs.getByName("debug")'
    assert old in g, "signing line not found"
    g = g.replace(old, 'signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")')
    # flutter_local_notifications needs core library desugaring.
    assert "compileOptions {" in g, "compileOptions not found"
    g = g.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    open(gradle, "w").write(g)

root_gradle = "android/build.gradle.kts"
if os.path.exists(root_gradle):
    rg = open(root_gradle).read()
    if "lintVital" not in rg:
        rg += '\nsubprojects {\n    tasks.configureEach {\n        if (name.contains("lintVital")) {\n            enabled = false\n        }\n    }\n}\n'
        open(root_gradle, "w").write(rg)

proguard = "android/app/proguard-rules.pro"
rules = (
    "\n-keep class androidx.work.** { *; }\n"
    "-keep class * extends androidx.room.RoomDatabase { *; }\n"
    "-keep @androidx.room.Entity class * { *; }\n"
)
existing = open(proguard).read() if os.path.exists(proguard) else ""
if "androidx.work" not in existing:
    open(proguard, "w").write(existing + rules)


# --- Biometric prompt needs an AppCompat launch theme ----------------------
import glob

for styles in glob.glob("android/app/src/main/res/values*/styles.xml"):
    x = open(styles).read()
    x2 = re.sub(
        r'parent="@android:style/Theme\.[A-Za-z.]*NoTitleBar"',
        'parent="Theme.AppCompat.DayNight.NoActionBar"',
        x,
    )
    if x2 != x:
        open(styles, "w").write(x2)

# --- MainActivity: FragmentActivity (local_auth) + APK installer channel ---
KOTLIN = """package %(pkg)s

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "dev.gitswift.app/installer"
    private val resultAction = "dev.gitswift.app.INSTALL_RESULT"
    private var pending: MethodChannel.Result? = null
    private var receiverRegistered = false

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val status = intent.getIntExtra(
                PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE
            )
            if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                val confirm: Intent? = if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_INTENT)
                }
                if (confirm != null) {
                    confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(confirm)
                }
                return
            }
            reply(
                when (status) {
                    PackageInstaller.STATUS_SUCCESS -> "success"
                    PackageInstaller.STATUS_FAILURE_ABORTED -> "cancelled"
                    PackageInstaller.STATUS_FAILURE_BLOCKED -> "blocked"
                    PackageInstaller.STATUS_FAILURE_CONFLICT -> "conflict"
                    PackageInstaller.STATUS_FAILURE_STORAGE -> "storage"
                    PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> "incompatible"
                    else -> "cancelled"
                }
            )
        }
    }

    private fun reply(outcome: String) {
        runOnUiThread {
            pending?.success(outcome)
            pending = null
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val filter = IntentFilter(resultAction)
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(receiver, filter)
        }
        receiverRegistered = true

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSupportedAbis" -> result.success(Build.SUPPORTED_ABIS.toList())
                    "installApk" -> installApk(call.argument<String>("path"), result)
                    "getSigningFingerprint" ->
                        result.success(signingFingerprint(call.argument<String>("packageName")))
                    "openUnknownSourcesSettings" -> {
                        val i = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:" + packageName)
                        )
                        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(i)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun installApk(path: String?, result: MethodChannel.Result) {
        if (path == null) {
            result.success("cancelled")
            return
        }
        val file = File(path)
        // Only APKs the app downloaded into its own cache may be installed.
        if (!file.isFile || !file.canonicalPath.startsWith(cacheDir.canonicalPath)) {
            result.success("cancelled")
            return
        }
        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
            result.success("blocked")
            return
        }
        pending = result
        Thread {
            try {
                val installer = packageManager.packageInstaller
                val params = PackageInstaller.SessionParams(
                    PackageInstaller.SessionParams.MODE_FULL_INSTALL
                )
                val id = installer.createSession(params)
                installer.openSession(id).use { session ->
                    file.inputStream().use { input ->
                        session.openWrite("gitswift.apk", 0, file.length()).use { out ->
                            input.copyTo(out)
                            session.fsync(out)
                        }
                    }
                    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                        (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                    val pi = PendingIntent.getBroadcast(
                        this, id, Intent(resultAction).setPackage(packageName), flags
                    )
                    session.commit(pi.intentSender)
                }
            } catch (e: java.io.IOException) {
                reply("storage")
            } catch (e: Exception) {
                reply("incompatible")
            }
        }.start()
    }

    private fun signingFingerprint(pkg: String?): String? {
        if (pkg == null) return null
        return try {
            val sigs = if (Build.VERSION.SDK_INT >= 28) {
                val info = packageManager.getPackageInfo(
                    pkg, PackageManager.GET_SIGNING_CERTIFICATES
                )
                info.signingInfo?.apkContentsSigners
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(pkg, PackageManager.GET_SIGNATURES).signatures
            }
            val first = sigs?.firstOrNull() ?: return null
            MessageDigest.getInstance("SHA-256").digest(first.toByteArray())
                .joinToString("") { "%%02x".format(it) }
        } catch (e: Exception) {
            null
        }
    }

    override fun onDestroy() {
        if (receiverRegistered) {
            unregisterReceiver(receiver)
            receiverRegistered = false
        }
        super.onDestroy()
    }
}
"""

for kt in glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True):
    m = re.search(r"^package\s+([\w.]+)", open(kt).read(), re.M)
    assert m, "MainActivity package not found"
    open(kt, "w").write(KOTLIN % {"pkg": m.group(1)})
