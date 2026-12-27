package com.vaultpass.app.autofill

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.util.Log
import java.nio.ByteBuffer
import java.util.Locale
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/**
 * Pure-Kotlin RFC 6238 TOTP generator for instant post-autofill 2FA clipboard copy.
 */
object TotpGenerator {
    private val ALGO_CLEAN_REGEX = Regex("[\\s\\-_]")
    private val BASE32_CLEAN_REGEX = Regex("[\\s=-]")

    fun generateCode(rawInput: String, timestampMillis: Long = System.currentTimeMillis()): String? {
        val trimmed = rawInput.trim()
        if (trimmed.isEmpty()) return null

        var secret = trimmed
        var algo = "HmacSHA1"
        var digits = 6
        var period = 30

        if (trimmed.lowercase(Locale.ROOT).startsWith("otpauth://")) {
            val uri = Uri.parse(trimmed)
            if (uri.host?.lowercase(Locale.ROOT) != "totp") {
                return null
            }
            val queryParams = HashMap<String, String>()
            for (name in uri.queryParameterNames) {
                val value = uri.getQueryParameter(name) ?: continue
                queryParams[name.lowercase(Locale.ROOT)] = value
            }
            val s = queryParams["secret"] ?: return null
            secret = s
            val normalizedAlgo = (queryParams["algorithm"] ?: "SHA1")
                .trim()
                .uppercase(Locale.ROOT)
                .replace(ALGO_CLEAN_REGEX, "")
                .removePrefix("HMAC")
            algo = when (normalizedAlgo) {
                "SHA1" -> "HmacSHA1"
                "SHA256" -> "HmacSHA256"
                "SHA512" -> "HmacSHA512"
                else -> return null
            }
            val rawDigits = queryParams["digits"]?.trim()
            if (!rawDigits.isNullOrEmpty()) {
                val parsedDigits = rawDigits.toIntOrNull() ?: return null
                if (parsedDigits !in 6..8) return null
                digits = parsedDigits
            }
            val rawPeriod = queryParams["period"]?.trim()
            if (!rawPeriod.isNullOrEmpty()) {
                val parsedPeriod = rawPeriod.toIntOrNull() ?: return null
                if (parsedPeriod <= 0) return null
                period = parsedPeriod
            }
        }

        val keyBytes = decodeBase32(secret) ?: return null
        if (keyBytes.isEmpty()) return null

        return try {
            val counter = (timestampMillis / 1000L) / period
            val msg = ByteBuffer.allocate(8).putLong(counter).array()
            val mac = Mac.getInstance(algo)
            mac.init(SecretKeySpec(keyBytes, algo))
            val hash = mac.doFinal(msg)
            val offset = hash.last().toInt() and 0x0F
            val binary = ((hash[offset].toInt() and 0x7F) shl 24) or
                ((hash[offset + 1].toInt() and 0xFF) shl 16) or
                ((hash[offset + 2].toInt() and 0xFF) shl 8) or
                (hash[offset + 3].toInt() and 0xFF)
            var mod = 1
            repeat(digits) { mod *= 10 }
            (binary % mod).toString().padStart(digits, '0')
        } catch (e: Exception) {
            Log.w("VaultPassTotp", "TOTP generation failed: ${e.javaClass.simpleName}")
            null
        } finally {
            keyBytes.fill(0)
        }
    }

    private fun decodeBase32(input: String): ByteArray? {
        val clean = input
            .uppercase(Locale.ROOT)
            .replace(BASE32_CLEAN_REGEX, "")
        if (clean.isEmpty()) return null
        val alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
        val out = ArrayList<Byte>(clean.length * 5 / 8)
        var buffer = 0
        var bitsLeft = 0
        for (ch in clean) {
            val valIdx = alphabet.indexOf(ch)
            if (valIdx < 0) return null
            buffer = (buffer shl 5) or valIdx
            bitsLeft += 5
            if (bitsLeft >= 8) {
                bitsLeft -= 8
                out.add(((buffer ushr bitsLeft) and 0xFF).toByte())
            }
        }
        return out.toByteArray()
    }
}

/**
 * Shared sensitive clipboard writer with Android 13+ EXTRA_IS_SENSITIVE & timed clear.
 */
object SensitiveClipboardHelper {
    private val handler = Handler(Looper.getMainLooper())
    private var clearRunnable: Runnable? = null
    private var activeClipboard: ClipboardManager? = null
    private var clipListener: ClipboardManager.OnPrimaryClipChangedListener? = null
    private var externalChangeDetected = false
    private var ignoreNextClipChange = false

    private fun unregisterListener() {
        val cb = activeClipboard
        val listener = clipListener
        if (cb != null && listener != null) {
            try {
                cb.removePrimaryClipChangedListener(listener)
            } catch (_: Throwable) {}
        }
        activeClipboard = null
        clipListener = null
        ignoreNextClipChange = false
    }

    fun copy(context: Context, text: String, clearAfterSeconds: Int) {
        val appContext = context.applicationContext
        val clipboard = appContext.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager

        clearRunnable?.let { handler.removeCallbacks(it) }
        clearRunnable = null
        unregisterListener()

        val clip = ClipData.newPlainText("VaultPass", text)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            clip.description.extras = PersistableBundle().apply {
                putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
            }
        }

        if (clearAfterSeconds > 0 && text.isNotEmpty()) {
            externalChangeDetected = false
            ignoreNextClipChange = true
            lateinit var listener: ClipboardManager.OnPrimaryClipChangedListener
            listener = ClipboardManager.OnPrimaryClipChangedListener {
                if (ignoreNextClipChange) {
                    ignoreNextClipChange = false
                    return@OnPrimaryClipChangedListener
                }
                externalChangeDetected = true
                unregisterListener()
            }
            activeClipboard = clipboard
            clipListener = listener
            clipboard.addPrimaryClipChangedListener(listener)
        }

        clipboard.setPrimaryClip(clip)

        if (clearAfterSeconds > 0 && text.isNotEmpty()) {
            val runnable = Runnable {
                unregisterListener()
                if (externalChangeDetected) return@Runnable
                clearClipboardSafely(clipboard, text)
            }
            clearRunnable = runnable
            handler.postDelayed(runnable, clearAfterSeconds * 1000L)
        }
    }

    private fun clearClipboardSafely(clipboard: ClipboardManager, expectedText: String? = null) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                clipboard.clearPrimaryClip()
            } else {
                val primary = clipboard.primaryClip
                val current = if (primary != null && primary.itemCount > 0) {
                    primary.getItemAt(0)?.text?.toString()
                } else {
                    null
                }
                if (expectedText == null || current == expectedText) {
                    clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
                }
            }
        } catch (_: SecurityException) {
            // OEM background clipboard restriction; nothing else to do safely.
        }
    }

    fun clearIfUnchanged(context: Context) {
        val clipboard = context.applicationContext
            .getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            ?: return
        val shouldClear = clearRunnable != null && !externalChangeDetected
        cancelScheduledClear()
        if (shouldClear) {
            clearClipboardSafely(clipboard)
        }
    }

    fun cancelScheduledClear() {
        clearRunnable?.let { handler.removeCallbacks(it) }
        clearRunnable = null
        unregisterListener()
    }
}
