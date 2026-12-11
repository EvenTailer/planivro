package com.eventailer.planivro

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors

/** Only accepts an authenticated update of this package in its private cache. */
class AndroidUpdateBridge(private val activity: MainActivity) {
    private val executor = Executors.newSingleThreadExecutor()
    private var closed = false

    @Suppress("DEPRECATION")
    private val signatureFlags: Int
        get() = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
            else PackageManager.GET_SIGNATURES

    @Suppress("DEPRECATION")
    private fun version(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners
            else info.signatures
        if (signatures.isNullOrEmpty()) throw UpdateError("signature")
        return signatures.map { signature ->
            MessageDigest.getInstance("SHA-256").digest(signature.toByteArray())
                .joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    @Suppress("DEPRECATION")
    fun handle(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "installed") {
            val info = activity.packageManager.getPackageInfo(activity.packageName, 0)
            result.success(mapOf(
                "version" to (info.versionName ?: ""),
                "build" to version(info),
                "sdk" to Build.VERSION.SDK_INT,
                "cacheDirectory" to File(activity.cacheDir, "updates").absolutePath,
                "sourceApk" to activity.applicationInfo.takeIf {
                    it.splitSourceDirs.isNullOrEmpty()
                }?.sourceDir,
            ))
            return
        }
        if (call.method != "install") { result.notImplemented(); return }
        val path = call.argument<String>("path")
        val digest = call.argument<String>("sha256")
        val expectedBuild = call.argument<Number>("build")?.toLong()
        val bytes = call.argument<Number>("bytes")?.toLong()
        if (path == null || digest == null || expectedBuild == null || bytes == null ||
            !digest.matches(Regex("[a-f0-9]{64}")) || expectedBuild <= 0 ||
            bytes <= 0 || bytes > 300L * 1024 * 1024) {
            result.error("integrity", "Invalid update request", null)
            return
        }
        executor.execute {
            try {
                val apk = File(path).canonicalFile
                val permitted = File(activity.cacheDir, "updates/update-$expectedBuild.apk").canonicalFile
                if (apk != permitted || !apk.isFile || apk.length() != bytes) throw UpdateError("integrity")
                val hash = MessageDigest.getInstance("SHA-256")
                apk.inputStream().use { stream ->
                    val buffer = ByteArray(65536)
                    while (true) {
                        val read = stream.read(buffer)
                        if (read < 0) break
                        hash.update(buffer, 0, read)
                    }
                }
                if (hash.digest().joinToString("") { "%02x".format(it) } != digest) throw UpdateError("integrity")
                val manager = activity.packageManager
                val current = manager.getPackageInfo(activity.packageName, signatureFlags)
                val candidate = manager.getPackageArchiveInfo(apk.absolutePath, signatureFlags)
                    ?: throw UpdateError("package")
                if (candidate.packageName != activity.packageName) throw UpdateError("package")
                if ((candidate.applicationInfo?.minSdkVersion ?: Int.MAX_VALUE) > Build.VERSION.SDK_INT) {
                    throw UpdateError("unsupported_android")
                }
                if (version(candidate) != expectedBuild || expectedBuild <= version(current)) throw UpdateError("version")
                if (signers(candidate) != signers(current)) throw UpdateError("signature")
                activity.runOnUiThread {
                    if (!closed) openInstaller(apk, result)
                }
            } catch (error: Exception) {
                val code = if (error is UpdateError) error.code else "platform"
                activity.runOnUiThread {
                    if (!closed) result.error(code, "Update verification failed", null)
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun openInstaller(apk: File, result: MethodChannel.Result) {
        try {
            if (Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
                activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}")))
                result.success("permission_required")
                return
            }
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", apk)
            activity.startActivity(Intent(Intent.ACTION_INSTALL_PACKAGE)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
            // The system installer, not this app, reports actual installation.
            result.success("opened")
        } catch (_: Exception) {
            result.error("platform", "Cannot open the system installer", null)
        }
    }

    fun close() { closed = true; executor.shutdownNow() }
    private class UpdateError(val code: String) : Exception()
}
