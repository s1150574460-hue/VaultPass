package com.vaultpass.app.autofill

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.service.autofill.Dataset
import android.view.WindowManager
import android.view.autofill.AutofillId
import android.view.autofill.AutofillManager
import android.view.autofill.AutofillValue
import android.widget.RemoteViews
import android.widget.Toast
import com.vaultpass.app.R

/**
 * Transparent bridge activity triggered when the user selects an autofill suggestion
 * that includes a 2FA TOTP secret. Immediately returns the login Dataset AND copies
 * the current TOTP code into the sensitive clipboard.
 */
class AutofillTotpBridgeActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)

        val entryId = intent.getStringExtra(EXTRA_ENTRY_ID) ?: ""
        val usernameId = readParcelableCompat(EXTRA_USERNAME_ID)
        val passwordId = readParcelableCompat(EXTRA_PASSWORD_ID)

        val entry = AutofillSessionStore.findById(entryId)
        if (entry == null) {
            setResult(RESULT_CANCELED)
            finish()
            return
        }

        val presentation = RemoteViews(packageName, R.layout.autofill_suggestion_item).apply {
            setTextViewText(R.id.autofill_title, entry.title)
            setTextViewText(
                R.id.autofill_subtitle,
                entry.username.ifEmpty { "VaultPass 已填充" },
            )
        }

        val ds = Dataset.Builder(presentation)
        var hasValue = false
        if (usernameId != null && entry.username.isNotEmpty()) {
            ds.setValue(usernameId, AutofillValue.forText(entry.username))
            hasValue = true
        }
        if (passwordId != null && entry.password.isNotEmpty()) {
            ds.setValue(passwordId, AutofillValue.forText(entry.password))
            hasValue = true
        }

        if (hasValue) {
            if (entry.totpUri.isNotEmpty()) {
                val code = TotpGenerator.generateCode(entry.totpUri)
                if (code != null) {
                    SensitiveClipboardHelper.copy(applicationContext, code, 30)
                    Toast.makeText(
                        applicationContext,
                        "已填充凭据并复制 2FA 验证码（30 秒后清除）",
                        Toast.LENGTH_SHORT,
                    ).show()
                } else {
                    Toast.makeText(
                        applicationContext,
                        "已填充凭据，但 2FA 验证码生成失败，请检查 TOTP 配置",
                        Toast.LENGTH_SHORT,
                    ).show()
                }
            }
            val reply = Intent().putExtra(
                AutofillManager.EXTRA_AUTHENTICATION_RESULT,
                ds.build(),
            )
            setResult(RESULT_OK, reply)
        } else {
            setResult(RESULT_CANCELED)
        }
        finish()
    }

    @Suppress("DEPRECATION")
    private fun readParcelableCompat(key: String): AutofillId? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(key, AutofillId::class.java)
        } else {
            intent.getParcelableExtra(key)
        }
    }

    companion object {
        const val EXTRA_ENTRY_ID = "vp_entry_id"
        const val EXTRA_USERNAME_ID = "vp_username_id"
        const val EXTRA_PASSWORD_ID = "vp_password_id"
    }
}
