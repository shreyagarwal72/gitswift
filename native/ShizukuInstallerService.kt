package __PKG__

import android.os.ParcelFileDescriptor
import kotlin.system.exitProcess

/** Runs inside Shizuku's process, with the shell's right to install apps. */
class ShizukuInstallerService : IShizukuInstaller.Stub() {
    override fun install(
        apk: ParcelFileDescriptor,
        size: Long,
        installer: String?,
        userId: Int
    ): String = try {
        // Arguments are passed as a list, so no shell reads them.
        val command = mutableListOf("pm", "install", "-r", "--user", userId.toString())
        if (!installer.isNullOrBlank()) command.addAll(listOf("-i", installer))
        command.addAll(listOf("-S", size.toString()))
        val process = ProcessBuilder(command).redirectErrorStream(true).start()
        ParcelFileDescriptor.AutoCloseInputStream(apk).use { input ->
            process.outputStream.use { input.copyTo(it) }
        }
        val output = process.inputStream.bufferedReader().readText().trim()
        if (process.waitFor() == 0 && output.contains("Success")) "Success"
        else output.ifEmpty { "Install failed" }
    } catch (e: Exception) {
        e.message ?: "Install failed"
    }

    override fun destroy() {
        exitProcess(0)
    }
}
