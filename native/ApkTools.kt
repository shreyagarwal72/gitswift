package __PKG__

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.ServiceConnection
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.os.Process
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import rikka.shizuku.Shizuku

/** APK details, installed apps and the optional Shizuku installer. */
class ApkTools(private val activity: Activity, messenger: BinaryMessenger) {
    private val main = Handler(Looper.getMainLooper())
    private var permissionResult: MethodChannel.Result? = null
    private var service: IShizukuInstaller? = null
    private val waiting = mutableListOf<(IShizukuInstaller?) -> Unit>()

    private val permissionListener =
        Shizuku.OnRequestPermissionResultListener { code, grant ->
            if (code == REQUEST) {
                permissionResult?.success(
                    if (grant == PackageManager.PERMISSION_GRANTED) "ready" else "denied"
                )
                permissionResult = null
            }
        }

    private val serviceArgs by lazy {
        Shizuku.UserServiceArgs(
            ComponentName(activity.packageName, ShizukuInstallerService::class.java.name)
        ).daemon(false).processNameSuffix("installer").version(1)
    }

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            service = binder?.let { IShizukuInstaller.Stub.asInterface(it) }
            deliver()
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            service = null
        }
    }

    init {
        Shizuku.addRequestPermissionResultListener(permissionListener)
        MethodChannel(messenger, "dev.gitswift.app/apk").setMethodCallHandler { call, result ->
            when (call.method) {
                "apkInfo" -> result.success(apkInfo(call.argument<String>("path")))
                "installedInfo" -> result.success(installed(call.argument<String>("package")))
                "openApp" -> result.success(openApp(call.argument<String>("package")))
                "shizukuStatus" -> result.success(status())
                "shizukuRequest" -> request(result)
                "shizukuInstall" -> install(
                    call.argument<String>("path"),
                    call.argument<String>("installer"),
                    result
                )
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        Shizuku.removeRequestPermissionResultListener(permissionListener)
    }

    private fun status(): String = try {
        when {
            !Shizuku.pingBinder() -> "unavailable"
            Shizuku.isPreV11() -> "unavailable"
            Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED -> "ready"
            else -> "denied"
        }
    } catch (e: Exception) {
        "unavailable"
    }

    private fun request(result: MethodChannel.Result) {
        val now = status()
        if (now != "denied" || permissionResult != null) {
            result.success(now)
            return
        }
        permissionResult = result
        Shizuku.requestPermission(REQUEST)
    }

    private fun deliver() {
        val callbacks = waiting.toList()
        waiting.clear()
        callbacks.forEach { it(service) }
    }

    private fun withService(use: (IShizukuInstaller?) -> Unit) {
        val current = service
        if (current != null && current.asBinder().pingBinder()) {
            use(current)
            return
        }
        waiting.add(use)
        try {
            Shizuku.bindUserService(serviceArgs, connection)
            main.postDelayed({ if (waiting.isNotEmpty()) deliver() }, 10000)
        } catch (e: Exception) {
            deliver()
        }
    }

    private fun install(path: String?, installer: String?, result: MethodChannel.Result) {
        val file = path?.let { File(it) }
        // Only APKs the app downloaded into its own cache may be installed.
        if (file == null || !file.isFile ||
            !file.canonicalPath.startsWith(activity.cacheDir.canonicalPath + File.separator)
        ) {
            result.success("The downloaded file is missing.")
            return
        }
        if (status() != "ready") {
            result.success("Shizuku is not ready.")
            return
        }
        withService { remote ->
            if (remote == null) {
                result.success("Could not start the Shizuku service.")
            } else {
                Thread {
                    val outcome = try {
                        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use {
                            remote.install(it, file.length(), installer, Process.myUid() / 100000)
                        }
                    } catch (e: Exception) {
                        e.message ?: "Install failed"
                    }
                    main.post { result.success(outcome) }
                }.start()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun signer(info: PackageInfo): String? {
        val signatures = if (Build.VERSION.SDK_INT >= 28) {
            info.signingInfo?.apkContentsSigners ?: info.signatures
        } else {
            info.signatures
        }
        val first = signatures?.firstOrNull() ?: return null
        return MessageDigest.getInstance("SHA-256").digest(first.toByteArray())
            .joinToString("") { "%02x".format(it) }
    }

    @Suppress("DEPRECATION")
    private fun flags(): Int =
        if (Build.VERSION.SDK_INT >= 28) {
            PackageManager.GET_SIGNING_CERTIFICATES or PackageManager.GET_SIGNATURES
        } else {
            PackageManager.GET_SIGNATURES
        }

    @Suppress("DEPRECATION")
    private fun describe(info: PackageInfo, label: String): Map<String, Any?> = mapOf(
        "package" to info.packageName,
        "label" to label,
        "versionName" to (info.versionName ?: ""),
        "versionCode" to
            if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong(),
        "signer" to signer(info)
    )

    private fun apkInfo(path: String?): Map<String, Any?>? {
        if (path == null) return null
        val manager = activity.packageManager
        val info = manager.getPackageArchiveInfo(path, flags()) ?: return null
        val app = info.applicationInfo
        app?.sourceDir = path
        app?.publicSourceDir = path
        val label = app?.let { manager.getApplicationLabel(it).toString() } ?: info.packageName
        return describe(info, label)
    }

    private fun installed(pkg: String?): Map<String, Any?>? {
        if (pkg == null) return null
        val manager = activity.packageManager
        return try {
            val info = manager.getPackageInfo(pkg, flags())
            val label = info.applicationInfo?.let { manager.getApplicationLabel(it).toString() }
            describe(info, label ?: pkg)
        } catch (e: PackageManager.NameNotFoundException) {
            null
        }
    }

    private fun openApp(pkg: String?): Boolean {
        val intent = pkg?.let { activity.packageManager.getLaunchIntentForPackage(it) }
            ?: return false
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        activity.startActivity(intent)
        return true
    }

    private companion object {
        const val REQUEST = 4207
    }
}
