package com.smoothoperator.testpilot

import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.util.Base64
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * Inspects local `.apk` archives, checks installed packages, lists launchable apps,
 * and launches Android's user-approved package installer.
 */
object ApkInspector {

    fun inspectApk(context: Context, filePath: String): Map<String, Any?> {
        val file = File(filePath)
        if (!file.exists() || !file.isFile) {
            throw IllegalArgumentException("APK file does not exist: $filePath")
        }

        val pm = context.packageManager
        val pkgInfo = getArchivePackageInfo(pm, file.absolutePath)
            ?: throw IllegalStateException("Unable to parse APK archive: ${file.name}")

        val appInfo = pkgInfo.applicationInfo?.apply {
            sourceDir = file.absolutePath
            publicSourceDir = file.absolutePath
        }

        val packageName = pkgInfo.packageName ?: ""
        val appName = appInfo?.loadLabel(pm)?.toString()?.takeIf { it.isNotBlank() }
            ?: file.nameWithoutExtension
        val versionName = pkgInfo.versionName ?: "0.0.0"
        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pkgInfo.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            pkgInfo.versionCode.toLong()
        }
        val minSdk = appInfo?.minSdkVersion ?: 0
        val targetSdk = appInfo?.targetSdkVersion ?: 0
        val isInstalled = packageName.isNotBlank() && isAppInstalled(context, packageName)
        val iconBase64 = appInfo?.let { encodeDrawableBase64(it.loadIcon(pm)) }

        return hashMapOf(
            "schemaVersion" to 1,
            "filePath" to file.absolutePath,
            "fileSizeBytes" to file.length(),
            "appName" to appName,
            "packageName" to packageName,
            "versionName" to versionName,
            "versionCode" to versionCode,
            "minSdk" to minSdk,
            "targetSdk" to targetSdk,
            "isInstalled" to isInstalled,
            "iconBase64" to iconBase64,
            "metadataResolvedNatively" to true,
        )
    }

    fun isAppInstalled(context: Context, packageName: String): Boolean {
        if (packageName.isBlank()) return false
        return try {
            getInstalledPackageInfo(context.packageManager, packageName) != null
        } catch (_: PackageManager.NameNotFoundException) {
            false
        }
    }

    fun installApk(context: Context, filePath: String) {
        val file = File(filePath)
        if (!file.exists() || !file.isFile) {
            throw IllegalArgumentException("APK file does not exist: $filePath")
        }

        val uri: Uri = try {
            FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                file,
            )
        } catch (_: IllegalArgumentException) {
            // Fallback for paths outside configured FileProvider roots
            val copied = File(context.cacheDir, "install_${file.name}")
            file.copyTo(copied, overwrite = true)
            FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                copied,
            )
        }

        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    fun launchApp(context: Context, packageName: String, fresh: Boolean = false) {
        if (packageName.isBlank()) {
            throw IllegalArgumentException("packageName must not be empty")
        }
        val launchIntent = context.packageManager.getLaunchIntentForPackage(packageName)
            ?: throw IllegalStateException("No launchable activity found for $packageName")
        // fresh drops the app's open screens, so a test can reach its first screen again.
        val reset = if (fresh) Intent.FLAG_ACTIVITY_CLEAR_TASK else Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or reset)
        context.startActivity(launchIntent)
    }

    fun listInstalledApps(context: Context): List<Map<String, Any?>> {
        val pm = context.packageManager
        val mainIntent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(mainIntent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(mainIntent, 0)
        }

        val seenPackages = HashSet<String>()
        val results = ArrayList<Map<String, Any?>>()
        for (ri in resolveInfos) {
            val pkg = ri.activityInfo?.packageName ?: continue
            if (pkg == context.packageName || !seenPackages.add(pkg)) continue
            val pkgInfo = try {
                getInstalledPackageInfo(pm, pkg)
            } catch (_: PackageManager.NameNotFoundException) {
                null
            }
            val appInfo = pkgInfo?.applicationInfo
            val isSystemApp = appInfo != null &&
                (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            val versionCode = if (pkgInfo != null) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    pkgInfo.longVersionCode
                } else {
                    @Suppress("DEPRECATION")
                    pkgInfo.versionCode.toLong()
                }
            } else {
                0L
            }

            results.add(
                hashMapOf(
                    "packageName" to pkg,
                    "appName" to ri.loadLabel(pm).toString(),
                    "versionName" to (pkgInfo?.versionName ?: "0.0.0"),
                    "versionCode" to versionCode,
                    "isSystemApp" to isSystemApp,
                )
            )
        }
        return results.sortedBy { (it["appName"] as? String)?.lowercase() ?: "" }
    }

    private fun getArchivePackageInfo(pm: PackageManager, path: String): PackageInfo? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageArchiveInfo(
                path,
                PackageManager.PackageInfoFlags.of(PackageManager.GET_ACTIVITIES.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageArchiveInfo(path, PackageManager.GET_ACTIVITIES)
        }
    }

    private fun getInstalledPackageInfo(pm: PackageManager, packageName: String): PackageInfo? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageInfo(packageName, 0)
        }
    }

    private fun encodeDrawableBase64(drawable: Drawable): String? {
        return try {
            val size = 96
            val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                Bitmap.createScaledBitmap(drawable.bitmap, size, size, true)
            } else {
                val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bmp)
                drawable.setBounds(0, 0, canvas.width, canvas.height)
                drawable.draw(canvas)
                bmp
            }
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 90, out)
            Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
        } catch (_: Throwable) {
            null
        }
    }
}
