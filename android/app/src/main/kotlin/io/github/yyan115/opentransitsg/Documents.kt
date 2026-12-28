package io.github.yyan115.opentransitsg

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

/** Saves and opens files that the user chooses, without storage permission. */
class Documents(private val activity: Activity) {
    private var pending: MethodChannel.Result? = null
    private var content: String? = null

    fun save(name: String?, text: String?, result: MethodChannel.Result) {
        if (name == null || text == null) {
            result.success(false)
            return
        }
        content = text
        val intent =
            Intent(Intent.ACTION_CREATE_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType(if (name.endsWith(".json")) "application/json" else "text/plain")
                .putExtra(Intent.EXTRA_TITLE, name)
        start(intent, SAVE, result)
    }

    fun open(result: MethodChannel.Result) {
        val intent =
            Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
        start(intent, OPEN, result)
    }

    private fun start(intent: Intent, request: Int, result: MethodChannel.Result) {
        pending?.success(null)
        pending = result
        activity.startActivityForResult(intent, request)
    }

    fun onResult(request: Int, code: Int, data: Intent?) {
        val result = pending
        if (result == null || (request != SAVE && request != OPEN)) return
        pending = null
        val uri = if (code == Activity.RESULT_OK) data?.data else null
        if (request == SAVE) {
            result.success(uri != null && write(uri))
        } else {
            result.success(uri?.let { read(it) })
        }
        content = null
    }

    private fun write(uri: Uri): Boolean =
        try {
            val stream = activity.contentResolver.openOutputStream(uri, "wt")
            stream?.use { it.write(content.orEmpty().toByteArray()) }
            stream != null
        } catch (error: IOException) {
            android.util.Log.w(TAG, "the file was not written", error)
            false
        }

    private fun read(uri: Uri): String? =
        try {
            activity.contentResolver.openInputStream(uri)?.use { stream ->
                val bytes = stream.readNBytesCompat(LIMIT + 1)
                if (bytes.size > LIMIT) null else bytes.decodeToString()
            }
        } catch (error: IOException) {
            android.util.Log.w(TAG, "the file was not read", error)
            null
        }

    private fun java.io.InputStream.readNBytesCompat(limit: Int): ByteArray {
        val buffer = ByteArray(limit)
        var size = 0
        while (size < limit) {
            val count = read(buffer, size, limit - size)
            if (count < 0) break
            size += count
        }
        return buffer.copyOf(size)
    }

    private companion object {
        const val SAVE = 4104
        const val OPEN = 4105
        const val LIMIT = 200_000
        const val TAG = "documents"
    }
}
