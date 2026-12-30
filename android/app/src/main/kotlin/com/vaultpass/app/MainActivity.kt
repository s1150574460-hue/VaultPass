package com.vaultpass.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.util.Base64
import android.view.WindowManager
import android.view.autofill.AutofillManager
import java.io.File
import com.vaultpass.app.autofill.AutofillAuthActivity
import com.vaultpass.app.autofill.AutofillEntry
import com.vaultpass.app.autofill.AutofillSessionStore
import com.vaultpass.app.autofill.SensitiveClipboardHelper
import com.vaultpass.app.security.HardwareKeystoreManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterFragmentActivity() {

    private var nativeChannel: MethodChannel? = null

    private var pendingAutofillActive = false
    private var pendingAutofillAuthorized = false
    private var pendingWebDomain = ""
    private var pendingPackageName = ""
    private var pendingAutofillSaveActive = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        readAutofillIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        readAutofillIntent(intent)
        nativeChannel?.invokeMethod(
            "onPendingAutofillChanged",
            mapOf(
                "active" to pendingAutofillActive,
                "webDomain" to pendingWebDomain,
                "packageName" to pendingPackageName,
            ),
        )
        val pendingSave = if (pendingAutofillSaveActive) {
            AutofillSessionStore.getPendingSave()
        } else {
            null
        }
        nativeChannel?.invokeMethod(
            "onPendingAutofillSaveChanged",
            mapOf(
                "active" to (pendingAutofillSaveActive && pendingSave != null),
                "username" to (pendingSave?.username ?: ""),
                "password" to (pendingSave?.password ?: ""),
                "webDomain" to (pendingSave?.webDomain ?: ""),
                "packageName" to (pendingSave?.packageName ?: ""),
            ),
        )
    }

    // Do not cancel SensitiveClipboardHelper's process-wide clear timer here:
    // autofill selection calls finish() immediately after copying TOTP, and
    // configuration changes recreate the Activity.

    private fun isTrustedAutofillCaller(): Boolean {
        val caller = callingActivity ?: return false
        return caller.packageName == packageName &&
            caller.className == AutofillAuthActivity::class.java.name
    }

    private fun readAutofillIntent(intent: Intent?) {
        if (intent?.getBooleanExtra(EXTRA_AUTOFILL_MODE, false) == true) {
            val verified = if (isTrustedAutofillCaller()) {
                AutofillSessionStore.consumeAutofillPickToken(
                    intent.getStringExtra(EXTRA_AUTOFILL_TOKEN),
                )
            } else {
                null
            }
            if (verified != null) {
                pendingAutofillActive = true
                pendingAutofillAuthorized = true
                pendingWebDomain = verified.webDomain
                pendingPackageName = verified.packageName
            } else {
                pendingAutofillActive = false
                pendingAutofillAuthorized = false
                pendingWebDomain = ""
                pendingPackageName = ""
            }
        } else {
            pendingAutofillActive = false
            pendingAutofillAuthorized = false
            pendingWebDomain = ""
            pendingPackageName = ""
        }
        pendingAutofillSaveActive =
            intent?.getBooleanExtra(EXTRA_AUTOFILL_SAVE_MODE, false) == true &&
            AutofillSessionStore.getPendingSave() != null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        )
        nativeChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setFlagSecure" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(null)
                }

                "copySensitive" -> {
                    val text = call.argument<String>("text") ?: ""
                    val clearSec = call.argument<Int>("clearAfterSeconds") ?: 30
                    SensitiveClipboardHelper.copy(applicationContext, text, clearSec)
                    result.success(null)
                }

                "clearSensitiveClipboardIfUnchanged" -> {
                    SensitiveClipboardHelper.clearIfUnchanged(applicationContext)
                    result.success(null)
                }

                "isAutofillEnabled" -> {
                    val afm = getSystemService(AutofillManager::class.java)
                    result.success(afm?.hasEnabledAutofillServices() == true)
                }

                "requestAutofillSettings" -> {
                    val intent = Intent(Settings.ACTION_REQUEST_SET_AUTOFILL_SERVICE).apply {
                        data = Uri.parse("package:$packageName")
                    }
                    try {
                        startActivity(intent)
                        result.success(true)
                    } catch (e: ActivityNotFoundException) {
                        result.error(
                            "UNAVAILABLE",
                            e.message ?: "当前系统不支持自动填充设置页面",
                            null,
                        )
                    }
                }

                "updateAutofillCache" -> {
                    val rawList = call.argument<List<Map<String, Any?>>>("entries") ?: emptyList()
                    val parsed = rawList.map { map ->
                        val domain = map["domain"]?.toString() ?: ""
                        val rawDomains = map["domains"] as? List<*>
                        val domains = rawDomains
                            ?.mapNotNull { it?.toString()?.takeIf { s -> s.isNotEmpty() } }
                            ?: if (domain.isNotEmpty()) listOf(domain) else emptyList()
                        AutofillEntry(
                            id = map["id"]?.toString() ?: "",
                            title = map["title"]?.toString() ?: "",
                            username = map["username"]?.toString() ?: "",
                            password = map["password"]?.toString() ?: "",
                            domain = domain.ifEmpty { domains.firstOrNull() ?: "" },
                            domains = domains,
                            totpUri = map["totpUri"]?.toString() ?: "",
                        )
                    }
                    AutofillSessionStore.update(parsed)
                    result.success(null)
                }

                "clearAutofillCache" -> {
                    AutofillSessionStore.clear()
                    result.success(null)
                }

                "getPendingAutofillRequest" -> {
                    result.success(
                        mapOf(
                            "active" to pendingAutofillActive,
                            "webDomain" to pendingWebDomain,
                            "packageName" to pendingPackageName,
                        ),
                    )
                }

                "getPendingAutofillSave" -> {
                    val pendingSave = if (pendingAutofillSaveActive) {
                        AutofillSessionStore.getPendingSave()
                    } else {
                        null
                    }
                    result.success(
                        mapOf(
                            "active" to (pendingAutofillSaveActive && pendingSave != null),
                            "username" to (pendingSave?.username ?: ""),
                            "password" to (pendingSave?.password ?: ""),
                            "webDomain" to (pendingSave?.webDomain ?: ""),
                            "packageName" to (pendingSave?.packageName ?: ""),
                        ),
                    )
                }

                "clearPendingAutofillSave" -> {
                    pendingAutofillSaveActive = false
                    AutofillSessionStore.clearPendingSave()
                    result.success(null)
                }

                "completeAutofillSelection" -> {
                    if (!pendingAutofillAuthorized || !isTrustedAutofillCaller()) {
                        pendingAutofillActive = false
                        pendingAutofillAuthorized = false
                        pendingWebDomain = ""
                        pendingPackageName = ""
                        setResult(Activity.RESULT_CANCELED)
                        result.error(
                            "UNAUTHORIZED_CALLER",
                            "拒绝向未授权调用方返回自动填充凭据",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    val username = call.argument<String>("username") ?: ""
                    val password = call.argument<String>("password") ?: ""
                    pendingAutofillActive = false
                    pendingAutofillAuthorized = false
                    pendingWebDomain = ""
                    pendingPackageName = ""
                    val reply = Intent().apply {
                        putExtra(EXTRA_SELECTED_USERNAME, username)
                        putExtra(EXTRA_SELECTED_PASSWORD, password)
                    }
                    setResult(Activity.RESULT_OK, reply)
                    result.success(null)
                    finish()
                }

                "getSystemBootId" -> {
                    result.success(resolveSystemBootId())
                }

                "hardwareKeyCapability" -> {
                    val (supported, backing) = HardwareKeystoreManager.getCapability(this)
                    result.success(
                        mapOf(
                            "supported" to supported,
                            "backing" to backing,
                        ),
                    )
                }

                "sealDekHardware" -> {
                    val vaultId = call.argument<String>("vaultId") ?: ""
                    val dekBase64 = call.argument<String>("dekBase64") ?: ""
                    val reason = call.argument<String>("reason") ?: "验证身份以绑定硬件密钥"
                    val dekBytes = try {
                        Base64.decode(dekBase64, Base64.DEFAULT)
                    } catch (_: Exception) {
                        ByteArray(0)
                    }
                    if (vaultId.isEmpty() || dekBytes.isEmpty()) {
                        dekBytes.fill(0)
                        result.error("INVALID_ARG", "缺少保险库或密钥参数", null)
                        return@setMethodCallHandler
                    }
                    val replied = AtomicBoolean(false)
                    runOnUiThread {
                        HardwareKeystoreManager.sealDek(
                            activity = this,
                            vaultId = vaultId,
                            dek = dekBytes,
                            reason = reason,
                            onSuccess = { res ->
                                if (replied.compareAndSet(false, true)) {
                                    result.success(
                                        mapOf(
                                            "wrappedBase64" to Base64.encodeToString(
                                                res.wrappedBytes,
                                                Base64.NO_WRAP,
                                            ),
                                            "ivBase64" to Base64.encodeToString(
                                                res.ivBytes,
                                                Base64.NO_WRAP,
                                            ),
                                            "backing" to res.backing,
                                        ),
                                    )
                                }
                            },
                            onError = { code, message ->
                                if (replied.compareAndSet(false, true)) {
                                    result.error(code, message, null)
                                }
                            },
                        )
                    }
                }

                "unsealDekHardware" -> {
                    val vaultId = call.argument<String>("vaultId") ?: ""
                    val wrappedBase64 = call.argument<String>("wrappedBase64") ?: ""
                    val ivBase64 = call.argument<String>("ivBase64") ?: ""
                    val reason = call.argument<String>("reason") ?: "验证身份以解锁保险库"
                    val wrappedBytes = try {
                        Base64.decode(wrappedBase64, Base64.DEFAULT)
                    } catch (_: Exception) {
                        ByteArray(0)
                    }
                    val ivBytes = try {
                        Base64.decode(ivBase64, Base64.DEFAULT)
                    } catch (_: Exception) {
                        ByteArray(0)
                    }
                    if (vaultId.isEmpty() || wrappedBytes.isEmpty() || ivBytes.isEmpty()) {
                        result.error("INVALID_ARG", "硬件密钥封装数据无效", null)
                        return@setMethodCallHandler
                    }
                    val replied = AtomicBoolean(false)
                    runOnUiThread {
                        HardwareKeystoreManager.unsealDek(
                            activity = this,
                            vaultId = vaultId,
                            wrapped = wrappedBytes,
                            iv = ivBytes,
                            reason = reason,
                            onSuccess = { plainDek ->
                                val b64 = Base64.encodeToString(plainDek, Base64.NO_WRAP)
                                plainDek.fill(0)
                                if (replied.compareAndSet(false, true)) {
                                    result.success(mapOf("dekBase64" to b64))
                                }
                            },
                            onError = { code, message ->
                                if (replied.compareAndSet(false, true)) {
                                    result.error(code, message, null)
                                }
                            },
                        )
                    }
                }

                "deleteHardwareKey" -> {
                    val vaultId = call.argument<String>("vaultId") ?: ""
                    try {
                        HardwareKeystoreManager.deleteKey(vaultId)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error(
                            "DELETE_KEY_FAILED",
                            e.message ?: "删除硬件密钥失败",
                            null,
                        )
                    }
                }

                "launchExternalUrl" -> {
                    val rawUrl = call.argument<String>("url")?.trim() ?: ""
                    val isHttp = rawUrl.startsWith("http://", ignoreCase = true) ||
                        rawUrl.startsWith("https://", ignoreCase = true)
                    if (!isHttp || rawUrl.length > 4096) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(rawUrl)).apply {
                        addCategory(Intent.CATEGORY_BROWSABLE)
                    }
                    try {
                        startActivity(viewIntent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun resolveSystemBootId(): String? {
        val bootCount = try {
            Settings.Global.getInt(
                contentResolver,
                Settings.Global.BOOT_COUNT,
                -1,
            )
        } catch (_: Exception) {
            -1
        }
        if (bootCount > 0) {
            return "android:$bootCount"
        }

        val bootUuid = try {
            File("/proc/sys/kernel/random/boot_id").readText().trim()
        } catch (_: Exception) {
            ""
        }
        if (bootUuid.length in 16..128 &&
            bootUuid != "00000000-0000-0000-0000-000000000000"
        ) {
            return "android-uuid:$bootUuid"
        }

        val elapsedMs = SystemClock.elapsedRealtime()
        val bootEpochSec = (System.currentTimeMillis() - elapsedMs) / 1000L
        if (elapsedMs > 0L && bootEpochSec > 0L) {
            return "android-time:$bootEpochSec"
        }

        return null
    }

    companion object {
        private const val CHANNEL_NAME = "com.vaultpass.app/native"
        const val EXTRA_AUTOFILL_MODE = "vp_autofill_mode"
        const val EXTRA_AUTOFILL_TOKEN = "vp_autofill_token"
        const val EXTRA_AUTOFILL_SAVE_MODE = "vp_autofill_save_mode"
        const val EXTRA_WEB_DOMAIN = "vp_web_domain"
        const val EXTRA_PACKAGE_NAME = "vp_package_name"
        const val EXTRA_SELECTED_USERNAME = "vp_selected_username"
        const val EXTRA_SELECTED_PASSWORD = "vp_selected_password"
    }
}
