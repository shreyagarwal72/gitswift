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
            '<intent-filter>'
            '<action android:name="android.intent.action.VIEW"/>'
            '<category android:name="android.intent.category.DEFAULT"/>'
            '<category android:name="android.intent.category.BROWSABLE"/>'
            '<data android:scheme="gitswift" android:host="login-callback"/>'
            '</intent-filter>'
            '<intent-filter android:autoVerify="true">'
            '<action android:name="android.intent.action.VIEW"/>'
            '<category android:name="android.intent.category.DEFAULT"/>'
            '<category android:name="android.intent.category.BROWSABLE"/>'
            '<data android:scheme="https" android:host="github.com"/>'
            '<data android:scheme="https" android:host="www.github.com"/>'
            '<data android:scheme="https" android:host="gist.github.com"/>\n'
            '                <data android:scheme="https" android:host="raw.githubusercontent.com"/>'
            '</intent-filter>'
        )
        s = s.replace("</activity>", intent + "\n        </activity>", 1)
    if "POST_NOTIFICATIONS" not in s:
        s = s.replace(
            "<application",
            '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application',
            1,
        )
    for perm in ("USE_BIOMETRIC", "REQUEST_INSTALL_PACKAGES", "QUERY_ALL_PACKAGES", "POST_PROMOTED_NOTIFICATIONS"):
        if perm not in s:
            s = s.replace(
                "<application",
                '<uses-permission android:name="android.permission.%s"/>\n    <application' % perm,
                1,
            )
    if "enableOnBackInvokedCallback" not in s:
        # Without this Android 13-15 never sends predictive back events.
        s = s.replace("<application", '<application android:enableOnBackInvokedCallback="true"', 1)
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

values_dir = "android/app/src/main/res/values"
os.makedirs(values_dir, exist_ok=True)
strings_xml = """<resources>
    <string name="app_name">GitSwift</string>
    <string name="shortcut_new_issue_short">New Issue</string>
    <string name="shortcut_new_issue_long">New Issue</string>
    <string name="shortcut_search_short">Search</string>
    <string name="shortcut_search_long">Search GitHub</string>
    <string name="shortcut_notifications_short">Notifications</string>
    <string name="shortcut_notifications_long">Notifications</string>
    <string name="shortcut_my_work_short">My Work</string>
    <string name="shortcut_my_work_long">My Work</string>
</resources>
"""
open(os.path.join(values_dir, "strings.xml"), "w").write(strings_xml)

# Launcher shortcuts are added at runtime (addShortcuts in MainActivity);
# no static shortcuts.xml is referenced by the manifest.

gradle = "android/app/build.gradle.kts"
if os.path.exists(gradle):
    g = open(gradle).read()
    g, n = re.subn(r'applicationId = "[^"]+"', 'applicationId = "dev.gitswift.app"', g)
    assert n == 1, "applicationId not found"
    g = re.sub(r'compileSdk\s*=\s*\S+', 'compileSdk = 37', g)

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
    g += (
        '\ndependencies {\n'
        '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
        '    implementation("dev.rikka.shizuku:api:13.1.5")\n'
        '    implementation("dev.rikka.shizuku:provider:13.1.5")\n'
        '}\n'
    )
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
    "-keep class rikka.shizuku.** { *; }\n"
)
existing = open(proguard).read() if os.path.exists(proguard) else ""
if "rikka.shizuku" not in existing:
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
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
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
    private var incoming: Incoming? = null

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
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val modes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display?.supportedModes
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay.supportedModes
            }
            val best = modes?.maxByOrNull { it.refreshRate }
            if (best != null) {
                window.attributes = window.attributes.apply {
                    preferredDisplayModeId = best.modeId
                }
            }
        }
        incoming = Incoming(this, flutterEngine.dartExecutor.binaryMessenger)
        val filter = IntentFilter(resultAction)
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            registerReceiver(receiver, filter)
        }
        receiverRegistered = true

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gitswift/live_updates")
            .setMethodCallHandler { call, result ->
                val nm = getSystemService(android.app.NotificationManager::class.java)
                when (call.method) {
                    "canPostPromoted" -> {
                        val ok = Build.VERSION.SDK_INT >= 36 && (nm?.canPostPromotedNotifications() == true)
                        result.success(ok)
                    }
                    "showLiveAction" -> {
                        val id = call.argument<Int>("id") ?: 9001
                        val title = call.argument<String>("title") ?: "GitSwift"
                        val body = call.argument<String>("body") ?: ""
                        val shortText = call.argument<String>("shortCriticalText")
                        val progress = call.argument<Int>("progress")
                        val max = call.argument<Int>("max")
                        val ongoing = call.argument<Boolean>("ongoing") ?: true
                        if (nm != null) {
                            val chId = "gitswift_live_actions"
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(chId) == null) {
                                nm.createNotificationChannel(
                                    android.app.NotificationChannel(
                                        chId,
                                        "Live Actions",
                                        android.app.NotificationManager.IMPORTANCE_LOW
                                    )
                                )
                            }
                            val b = android.app.Notification.Builder(this, chId)
                                .setSmallIcon(applicationInfo.icon)
                                .setContentTitle(title)
                                .setContentText(body)
                                .setOngoing(ongoing)
                                .setOnlyAlertOnce(true)
                            b.extras.putBoolean("android.requestPromotedOngoing", true)
                            if (Build.VERSION.SDK_INT >= 36) {
                                try {
                                    b.javaClass.getMethod("setRequestPromotedOngoing", Boolean::class.javaPrimitiveType).invoke(b, true)
                                    if (shortText != null) {
                                        b.javaClass.getMethod("setShortCriticalText", String::class.java).invoke(b, shortText)
                                    }
                                    if (progress != null && max != null && max > 0) {
                                        val segCls = Class.forName("android.app.Notification\$ProgressStyle\$Segment")
                                        val seg = segCls.getConstructor(Int::class.javaPrimitiveType).newInstance(max)
                                        val styleCls = Class.forName("android.app.Notification\$ProgressStyle")
                                        val style = styleCls.getConstructor().newInstance()
                                        styleCls.getMethod("addProgressSegment", segCls).invoke(style, seg)
                                        styleCls.getMethod("setProgress", Int::class.javaPrimitiveType).invoke(style, progress.coerceIn(0, max))
                                        b.javaClass.getMethod("setStyle", android.app.Notification.Style::class.java).invoke(b, style)
                                    }
                                } catch (_: Throwable) {
                                    if (progress != null && max != null && max > 0) {
                                        b.setProgress(max, progress.coerceIn(0, max), false)
                                    }
                                }
                            } else if (progress != null && max != null && max > 0) {
                                b.setProgress(max, progress.coerceIn(0, max), false)
                            }
                            nm.notify(id, b.build())
                        }
                        result.success(null)
                    }
                    "cancelLiveAction" -> {
                        val id = call.argument<Int>("id") ?: 9001
                        nm?.cancel(id)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSupportedAbis" -> result.success(Build.SUPPORTED_ABIS.toList())
                    "installApk" -> installApk(call.argument<String>("path"), result)
                    "getSigningFingerprint" ->
                        result.success(signingFingerprint(call.argument<String>("packageName")))
                    "shizukuStatus" -> result.success(ShizukuInstaller.status())
                    "shizukuRequestPermission" ->
                        ShizukuInstaller.requestPermission { ok ->
                            runOnUiThread { result.success(ok) }
                        }
                    "shizukuInstall" -> shizukuInstall(
                        call.argument<String>("path"),
                        call.argument<String>("installer"),
                        result
                    )
                    "getApkInfo" -> result.success(apkInfo(call.argument<String>("path")))
                    "getInstalledApp" ->
                        result.success(installedApp(call.argument<String>("packageName")))
                    "getAppIcon" ->
                        result.success(appIcon(call.argument<String>("packageName")))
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

    // Silent install through Shizuku. Reports "success" or "failed:<reason>".
    private fun shizukuInstall(path: String?, installer: String?, result: MethodChannel.Result) {
        val file = if (path == null) null else File(path)
        if (file == null || !file.isFile || !file.canonicalPath.startsWith(cacheDir.canonicalPath)) {
            result.success("failed:file")
            return
        }
        Thread {
            val outcome = ShizukuInstaller.install(file, installer)
            runOnUiThread { result.success(outcome) }
        }.start()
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

    private fun fingerprintOf(info: PackageInfo): String? {
        val sigs = if (Build.VERSION.SDK_INT >= 28) {
            info.signingInfo?.apkContentsSigners
        } else {
            @Suppress("DEPRECATION")
            info.signatures
        }
        val first = sigs?.firstOrNull() ?: return null
        return MessageDigest.getInstance("SHA-256").digest(first.toByteArray())
            .joinToString("") { "%%02x".format(it) }
    }

    private fun signatureFlags(): Int =
        if (Build.VERSION.SDK_INT >= 28) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }

    private fun versionCodeOf(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }

    private fun signingFingerprint(pkg: String?): String? {
        if (pkg == null) return null
        return try {
            fingerprintOf(packageManager.getPackageInfo(pkg, signatureFlags()))
        } catch (e: Exception) {
            null
        }
    }

    // Name, version and signing key of a downloaded APK. Only files in the
    // app's own cache are read, like installApk.
    private fun apkInfo(path: String?): Map<String, Any?>? {
        if (path == null) return null
        val file = File(path)
        if (!file.isFile || !file.canonicalPath.startsWith(cacheDir.canonicalPath)) return null
        return try {
            val info = packageManager.getPackageArchiveInfo(file.absolutePath, signatureFlags())
                ?: return null
            val app = info.applicationInfo
            var label = ""
            if (app != null) {
                app.sourceDir = file.absolutePath
                app.publicSourceDir = file.absolutePath
                label = app.loadLabel(packageManager).toString()
            }
            mapOf(
                "packageName" to info.packageName,
                "versionName" to (info.versionName ?: ""),
                "versionCode" to versionCodeOf(info),
                "label" to label,
                "fingerprint" to fingerprintOf(info)
            )
        } catch (e: Exception) {
            null
        }
    }

    private fun installedApp(pkg: String?): Map<String, Any?>? {
        if (pkg == null) return null
        return try {
            val info = packageManager.getPackageInfo(pkg, signatureFlags())
            mapOf(
                "packageName" to info.packageName,
                "versionName" to (info.versionName ?: ""),
                "versionCode" to versionCodeOf(info),
                "label" to (info.applicationInfo?.loadLabel(packageManager)?.toString() ?: pkg),
                "fingerprint" to fingerprintOf(info)
            )
        } catch (e: Exception) {
            null
        }
    }

    private fun appIcon(pkg: String?): ByteArray? {
        if (pkg == null) return null
        return try {
            val drawable: Drawable = packageManager.getApplicationIcon(pkg)
            val size = 96
            val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                Bitmap.createScaledBitmap(drawable.bitmap, size, size, true)
            } else {
                val b = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(b)
                drawable.setBounds(0, 0, size, size)
                drawable.draw(canvas)
                b
            }
            val out = java.io.ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            out.toByteArray()
        } catch (e: Exception) {
            null
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        incoming?.deliver(intent)
    }

    override fun onStop() {
        super.onStop()
        if (!isChangingConfigurations) incoming?.applyPendingIcon()
        GsWidget.refresh(this)
    }

    override fun onDestroy() {
        if (!isChangingConfigurations) incoming?.applyPendingIcon()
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

# --- Shortcuts, share target, widget, notification actions ------------------
INCOMING = """package __PKG__

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.os.Build
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class Incoming(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "dev.gitswift.app/incoming")
    private var pending: String? = null

    init {
        pending = read(activity.intent)
        channel.setMethodCallHandler { call, result ->
            if (call.method == "take") {
                result.success(pending)
                pending = null
            } else if (call.method == "secure") {
                if (call.arguments == true) {
                    activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            } else if (call.method == "getIcon") {
                result.success(currentIcon())
            } else if (call.method == "iconError") {
                result.success(iconPrefs.getString("icon_error", null))
            } else if (call.method == "setIcon") {
                val name = call.arguments as? String
                if (name != null && name in icons) {
                    setIcon(name)
                    result.success(null)
                } else {
                    result.error("icon", "Unknown icon", null)
                }
            } else {
                result.notImplemented()
            }
        }
        addShortcuts()
    }

    private val icons = listOf(
        "IconDefault", "IconRefined", "IconBoltHead", "IconInverted",
        "IconInkDrop", "IconBranchArms", "IconSleepy", "IconMono"
    )

    private fun component(name: String) = ComponentName(activity, "__PKG__." + name)

    private val iconPrefs by lazy {
        activity.getSharedPreferences("gitswift_launcher_icon", Activity.MODE_PRIVATE)
    }

    // True when the alias is on. A manifest-enabled alias that was never
    // changed reports DEFAULT, so read the manifest value for that case.
    private fun isOn(name: String): Boolean {
        val pm = activity.packageManager
        return try {
            when (pm.getComponentEnabledSetting(component(name))) {
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                PackageManager.COMPONENT_ENABLED_STATE_DEFAULT ->
                    pm.getActivityInfo(component(name), 0).enabled
                else -> false
            }
        } catch (e: Exception) {
            false
        }
    }

    // Aliases this build really has. One missing from the manifest must not
    // break switching between the others.
    private fun registered(name: String): Boolean = try {
        activity.packageManager.getActivityInfo(component(name), PackageManager.MATCH_DISABLED_COMPONENTS)
        true
    } catch (e: Exception) {
        false
    }

    private fun activeIcon(): String = icons.firstOrNull { isOn(it) } ?: "IconDefault"

    private fun pendingIcon(): String? = iconPrefs.getString("pending_icon", null)

    private fun currentIcon(): String = pendingIcon() ?: activeIcon()

    // Store the choice only. The launcher component is intentionally not changed
    // until MainActivity.onStop(), so the running app keeps its current icon.
    private fun setIcon(name: String) {
        if (name in icons) {
            iconPrefs.edit().putString("pending_icon", name).remove("icon_error").commit()
        }
    }

    fun applyPendingIcon() {
        val name = pendingIcon() ?: return
        if (name !in icons) {
            iconPrefs.edit().remove("pending_icon").commit()
            return
        }

        val pm = activity.packageManager
        val flags = PackageManager.DONT_KILL_APP
        val on = PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        val off = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        // The new alias comes first, so there is always a launcher entry.
        if (!registered(name)) {
            iconPrefs.edit().remove("pending_icon")
                .putString("icon_error", name + " is not in this build's manifest").commit()
            return
        }
        val order = listOf(name) + icons.filter { it != name && registered(it) }
        try {
            if (Build.VERSION.SDK_INT >= 33) {
                // One atomic change: the app cannot be stopped half way through.
                pm.setComponentEnabledSettings(order.map {
                    PackageManager.ComponentEnabledSetting(
                        component(it), if (it == name) on else off, flags
                    )
                })
            } else {
                for (icon in order) {
                    pm.setComponentEnabledSetting(
                        component(icon), if (icon == name) on else off, flags
                    )
                }
            }
            check(isOn(name)) {
                "Android did not enable the icon"
            }
            // Clear only after every component update has succeeded.
            iconPrefs.edit().remove("pending_icon").remove("icon_error").commit()
        } catch (e: Throwable) {
            // Keep the pending choice so the next onStop can retry.
            iconPrefs.edit().putString("icon_error", e.toString()).commit()
        }
    }

    fun deliver(intent: Intent) {
        read(intent)?.let { channel.invokeMethod("incoming", it) }
    }

    private fun read(intent: Intent?): String? {
        if (intent == null) return null
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        val shortcut = intent.getStringExtra("gs_shortcut")
        if (shortcut != null) {
            intent.removeExtra("gs_shortcut")
            return "shortcut:" + shortcut
        }
        if (intent.action == Intent.ACTION_SEND) {
            val text = intent.getStringExtra(Intent.EXTRA_TEXT) ?: return null
            intent.removeExtra(Intent.EXTRA_TEXT)
            return "share:" + text
        }
        return null
    }

    private fun addShortcuts() {
        if (Build.VERSION.SDK_INT < 25) return
        val manager = activity.getSystemService(ShortcutManager::class.java) ?: return
        manager.dynamicShortcuts = listOf("new_issue" to "New issue", "search" to "Search", "notifications" to "Notifications", "my_work" to "My work")
            .map { (id, label) ->
                ShortcutInfo.Builder(activity, id)
                    .setShortLabel(label)
                    .setIcon(Icon.createWithResource(activity, activity.applicationInfo.icon))
                    .setIntent(
                        Intent(activity, activity.javaClass)
                            .setAction(Intent.ACTION_MAIN)
                            .putExtra("gs_shortcut", id)
                    )
                    .build()
            }
    }
}
"""

WIDGET = """package __PKG__

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.io.File

open class GsBaseWidget(
    private val fileName: String,
    private val screen: String,
    private val request: Int
) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val file = File(context.filesDir, fileName)
        val lines = if (file.isFile) file.readLines() else emptyList()
        val views = RemoteViews(context.packageName, R.layout.gs_widget)
        views.setTextViewText(R.id.gs_unread, lines.firstOrNull() ?: "Open GitSwift to load")
        views.setTextViewText(R.id.gs_pinned, lines.drop(1).joinToString(separator = System.lineSeparator()))
        val open = Intent(context, MainActivity::class.java)
            .setAction("gs." + screen)
            .putExtra("gs_shortcut", screen)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        views.setOnClickPendingIntent(
            R.id.gs_root,
            PendingIntent.getActivity(
                context, request, open,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
        )
        ids.forEach { manager.updateAppWidget(it, views) }
    }
}

class GsWidget : GsBaseWidget("gs_widget.txt", "notifications", 1) {
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            for (type in listOf(GsWidget::class.java, GsReviewWidget::class.java, GsCiWidget::class.java)) {
                val ids = manager.getAppWidgetIds(ComponentName(context, type))
                if (ids.isEmpty()) continue
                context.sendBroadcast(
                    Intent(context, type)
                        .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                )
            }
        }
    }
}

class GsReviewWidget : GsBaseWidget("gs_widget_reviews.txt", "reviews", 2)

class GsCiWidget : GsBaseWidget("gs_widget_ci.txt", "ci", 3)
"""

LAYOUT = """<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/gs_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="vertical"
    android:padding="12dp"
    android:background="#121212">
    <TextView android:id="@+id/gs_unread" android:layout_width="wrap_content"
        android:layout_height="wrap_content" android:textColor="#FF6B00"
        android:textSize="18sp" android:textStyle="bold" />
    <TextView android:id="@+id/gs_pinned" android:layout_width="wrap_content"
        android:layout_height="wrap_content" android:textColor="#FFFFFF" />
</LinearLayout>
"""

INFO = """<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="180dp"
    android:minHeight="110dp"
    android:updatePeriodMillis="1800000"
    android:initialLayout="@layout/gs_widget" />
"""


SHIZUKU = """package __PKG__

import android.content.pm.PackageManager
import rikka.shizuku.Shizuku
import java.io.File

// Installs APKs through the Shizuku shell service: no confirmation dialog.
object ShizukuInstaller {
    private const val REQUEST_CODE = 4107
    private val packagePattern =
        Regex("^[A-Za-z][A-Za-z0-9_]*([.][A-Za-z][A-Za-z0-9_]*)+$")

    // "unavailable", "needsPermission" or "ready".
    fun status(): String {
        return try {
            if (!Shizuku.pingBinder() || Shizuku.isPreV11()) {
                "unavailable"
            } else if (Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED) {
                "ready"
            } else {
                "needsPermission"
            }
        } catch (e: Throwable) {
            "unavailable"
        }
    }

    fun requestPermission(done: (Boolean) -> Unit) {
        try {
            if (!Shizuku.pingBinder() || Shizuku.isPreV11()) {
                done(false)
                return
            }
            if (Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED) {
                done(true)
                return
            }
            // The user chose "deny and don't ask again" in Shizuku.
            if (Shizuku.shouldShowRequestPermissionRationale()) {
                done(false)
                return
            }
            val listener = object : Shizuku.OnRequestPermissionResultListener {
                override fun onRequestPermissionResult(requestCode: Int, grantResult: Int) {
                    if (requestCode != REQUEST_CODE) return
                    Shizuku.removeRequestPermissionResultListener(this)
                    done(grantResult == PackageManager.PERMISSION_GRANTED)
                }
            }
            Shizuku.addRequestPermissionResultListener(listener)
            Shizuku.requestPermission(REQUEST_CODE)
        } catch (e: Throwable) {
            done(false)
        }
    }

    // The shell user cannot read this app's cache, so the APK is piped in.
    fun install(file: File, installer: String?): String {
        return try {
            val command = StringBuilder("pm install -r -S ").append(file.length())
            if (installer != null && packagePattern.matches(installer)) {
                command.append(" -i ").append(installer)
            }
            // newProcess is private in recent Shizuku API versions.
            val method = Shizuku::class.java.getDeclaredMethod(
                "newProcess",
                Array<String>::class.java,
                Array<String>::class.java,
                String::class.java
            )
            method.isAccessible = true
            val process = method.invoke(
                null, arrayOf("sh", "-c", command.toString()), null, null
            ) as Process
            file.inputStream().use { input ->
                process.outputStream.use { out -> input.copyTo(out) }
            }
            val output = process.inputStream.bufferedReader().readText()
            val error = process.errorStream.bufferedReader().readText()
            process.waitFor()
            if (output.contains("Success")) {
                "success"
            } else {
                "failed:" + (if (error.isBlank()) output else error).trim().take(300)
            }
        } catch (e: Throwable) {
            "failed:" + (e.message ?: "error")
        }
    }
}
"""

for kt in glob.glob("android/app/src/main/kotlin/**/MainActivity.kt", recursive=True):
    pkg = re.search(r"^package\s+([\w.]+)", open(kt).read(), re.M).group(1)
    folder = os.path.dirname(kt)
    for name, body in (("Incoming.kt", INCOMING), ("GsWidget.kt", WIDGET), ("ShizukuInstaller.kt", SHIZUKU)):
        open(os.path.join(folder, name), "w").write(body.replace("__PKG__", pkg))

if os.path.exists(manifest):
    for path, body in (("layout/gs_widget.xml", LAYOUT), ("xml/gs_widget_info.xml", INFO)):
        path = "android/app/src/main/res/" + path
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "w").write(body)
    s = open(manifest).read()
    if "GsWidget" not in s:
        share = (
            '<intent-filter><action android:name="android.intent.action.SEND"/>'
            '<category android:name="android.intent.category.DEFAULT"/>'
            '<data android:mimeType="text/plain"/></intent-filter>'
        )
        s = s.replace("</activity>", share + "\n        </activity>", 1)
        receivers = (
            '<receiver android:name=".GsWidget" android:exported="false">'
            '<intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>'
            '<meta-data android:name="android.appwidget.provider" android:resource="@xml/gs_widget_info"/>'
            '</receiver>\n        '
            '<receiver android:name=".GsReviewWidget" android:exported="false" android:label="Reviews">'
            '<intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>'
            '<meta-data android:name="android.appwidget.provider" android:resource="@xml/gs_widget_info"/>'
            '</receiver>\n        '
            '<receiver android:name=".GsCiWidget" android:exported="false" android:label="CI status">'
            '<intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>'
            '<meta-data android:name="android.appwidget.provider" android:resource="@xml/gs_widget_info"/>'
            '</receiver>\n        '
            '<receiver android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver" android:exported="false"/>'
        )
        s = s.replace("</application>", "    " + receivers + "\n    </application>", 1)
        open(manifest, "w").write(s)

if os.path.exists(manifest):
    s = open(manifest).read()
    if "ShizukuProvider" not in s:
        provider = (
            '<provider android:name="rikka.shizuku.ShizukuProvider"'
            ' android:authorities="${applicationId}.shizuku"'
            ' android:multiprocess="false" android:enabled="true"'
            ' android:exported="true"'
            ' android:permission="android.permission.INTERACT_ACROSS_USERS_FULL"/>'
        )
        s = s.replace("</application>", "    " + provider + "\n    </application>", 1)
        open(manifest, "w").write(s)

values_dir = "android/app/src/main/res/values"
os.makedirs(values_dir, exist_ok=True)
strings_xml = """<resources>
    <string name="app_name">GitSwift</string>
    <string name="shortcut_new_issue_short">New Issue</string>
    <string name="shortcut_new_issue_long">New Issue</string>
    <string name="shortcut_search_short">Search</string>
    <string name="shortcut_search_long">Search GitHub</string>
    <string name="shortcut_notifications_short">Notifications</string>
    <string name="shortcut_notifications_long">Notifications</string>
    <string name="shortcut_my_work_short">My Work</string>
    <string name="shortcut_my_work_long">My Work</string>
</resources>
"""
open(os.path.join(values_dir, "strings.xml"), "w").write(strings_xml)

# Launcher shortcuts are added at runtime (addShortcuts in MainActivity);
# no static shortcuts.xml is referenced by the manifest.

# --- Dark native launch screen, so the animated splash starts seamlessly ----
res = "android/app/src/main/res"

for drawable in glob.glob(res + "/drawable*/launch_background.xml"):
    open(drawable, "w").write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <item><shape><solid android:color="#121212"/></shape></item>\n'
        '</layer-list>\n'
    )

# Android 12+ draws its own splash: keep it plain dark with no icon.
for folder in ("values-v31", "values-night-v31"):
    os.makedirs(os.path.join(res, folder), exist_ok=True)
    open(os.path.join(res, folder, "styles.xml"), "w").write(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources>\n'
        '    <style name="LaunchTheme" parent="Theme.AppCompat.DayNight.NoActionBar">\n'
        '        <item name="android:windowBackground">@drawable/launch_background</item>\n'
        '        <item name="android:windowSplashScreenBackground">#121212</item>\n'
        '        <item name="android:windowSplashScreenAnimatedIcon">@android:color/transparent</item>\n'
        '    </style>\n'
        '</resources>\n'
    )

# --- Selectable launcher icons ----------------------------------------------
if os.path.exists(manifest):
    import app_icons

    app_icons.patch_android()
