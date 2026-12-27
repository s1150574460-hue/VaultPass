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
import com.vaultpass.app.MainActivity
import com.vaultpass.app.R

class AutofillAuthActivity : Activity() {

    private var usernameId: AutofillId? = null
    private var passwordId: AutofillId? = null
    private var activePickToken: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)

        usernameId = readParcelableCompat(EXTRA_USERNAME_ID)
        passwordId = readParcelableCompat(EXTRA_PASSWORD_ID)
        if (savedInstanceState == null) {
            val webDomain = intent.getStringExtra(EXTRA_WEB_DOMAIN) ?: ""
            val packageName = intent.getStringExtra(EXTRA_PACKAGE_NAME) ?: ""
            val pickToken = AutofillSessionStore.issueAutofillPickToken(webDomain, packageName)
            activePickToken = pickToken

            val pickerIntent = Intent(this, MainActivity::class.java).apply {
                putExtra(MainActivity.EXTRA_AUTOFILL_MODE, true)
                putExtra(MainActivity.EXTRA_AUTOFILL_TOKEN, pickToken)
                putExtra(MainActivity.EXTRA_WEB_DOMAIN, webDomain)
                putExtra(MainActivity.EXTRA_PACKAGE_NAME, packageName)
            }
            startActivityForResult(pickerIntent, REQ_PICK_CREDENTIAL)
        } else {
            activePickToken = savedInstanceState.getString(STATE_PICK_TOKEN)
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        activePickToken?.let { outState.putString(STATE_PICK_TOKEN, it) }
    }

    override fun onDestroy() {
        if (isFinishing) {
            AutofillSessionStore.clearAutofillPickTokenIfMatches(activePickToken)
        }
        activePickToken = null
        super.onDestroy()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_PICK_CREDENTIAL && resultCode == RESULT_OK && data != null) {
            val username = data.getStringExtra(MainActivity.EXTRA_SELECTED_USERNAME) ?: ""
            val password = data.getStringExtra(MainActivity.EXTRA_SELECTED_PASSWORD) ?: ""

            val presentation = RemoteViews(packageName, R.layout.autofill_suggestion_item).apply {
                setTextViewText(R.id.autofill_title, "VaultPass 已填充")
                setTextViewText(R.id.autofill_subtitle, username)
            }

            val ds = Dataset.Builder(presentation)
            var hasValue = false
            usernameId?.let {
                if (username.isNotEmpty()) {
                    ds.setValue(it, AutofillValue.forText(username))
                    hasValue = true
                }
            }
            passwordId?.let {
                if (password.isNotEmpty()) {
                    ds.setValue(it, AutofillValue.forText(password))
                    hasValue = true
                }
            }

            if (hasValue) {
                val reply = Intent().putExtra(
                    AutofillManager.EXTRA_AUTHENTICATION_RESULT,
                    ds.build(),
                )
                setResult(RESULT_OK, reply)
            } else {
                setResult(RESULT_CANCELED)
            }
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
        const val EXTRA_USERNAME_ID = "vp_username_id"
        const val EXTRA_PASSWORD_ID = "vp_password_id"
        private const val STATE_PICK_TOKEN = "vp_state_pick_token"
        const val EXTRA_WEB_DOMAIN = "vp_web_domain"
        const val EXTRA_PACKAGE_NAME = "vp_package_name"
        private const val REQ_PICK_CREDENTIAL = 9101
    }
}
