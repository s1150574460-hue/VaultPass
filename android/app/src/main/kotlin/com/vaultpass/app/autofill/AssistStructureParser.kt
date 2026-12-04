package com.vaultpass.app.autofill

import android.app.assist.AssistStructure
import android.os.Build
import android.text.InputType
import android.view.View
import android.view.autofill.AutofillId

data class ParsedStructure(
    val usernameId: AutofillId? = null,
    val passwordId: AutofillId? = null,
    val usernameValue: String = "",
    val passwordValue: String = "",
    val webDomain: String = "",
    val packageName: String = "",
) {
    val allIds: List<AutofillId>
        get() = listOfNotNull(usernameId, passwordId)

    val hasLoginFields: Boolean
        get() = usernameId != null || passwordId != null
}

object AssistStructureParser {
    private val trustedBrowserPackages = setOf(
        "com.android.chrome",
        "com.chrome.beta",
        "com.chrome.dev",
        "com.chrome.canary",
        "com.microsoft.emmx",
        "com.microsoft.emmx.beta",
        "com.microsoft.emmx.dev",
        "com.microsoft.emmx.canary",
        "org.mozilla.firefox",
        "org.mozilla.firefox_beta",
        "org.mozilla.fenix",
        "org.mozilla.focus",
        "org.mozilla.klar",
        "org.mozilla.fennec_fdroid",
        "com.brave.browser",
        "com.brave.browser_beta",
        "com.brave.browser_nightly",
        "com.opera.browser",
        "com.opera.browser.beta",
        "com.opera.mini.native",
        "com.opera.gx",
        "com.opera.touch",
        "com.sec.android.app.sbrowser",
        "com.sec.android.app.sbrowser.beta",
        "com.vivaldi.browser",
        "com.vivaldi.browser.snapshot",
        "com.duckduckgo.mobile.android",
        "com.kiwibrowser.browser",
        "mark.via.gp",
        "mark.via",
        "com.quark.browser",
        "com.ucmobile.intl",
        "com.uc.browser.en",
        "com.android.browser",
        "com.mi.globalbrowser",
        "com.huawei.browser",
        "org.torproject.torbrowser",
        "com.yandex.browser",
        "org.bromite.bromite",
        "org.cromite.cromite",
        "org.ironfoxoss.ironfox",
        "us.spotco.fennec_dos",
    )

    internal fun isTrustedBrowserPackage(pkg: String): Boolean {
        return trustedBrowserPackages.contains(pkg.lowercase().trim())
    }

    fun parse(structure: AssistStructure): ParsedStructure {
        var usernameId: AutofillId? = null
        var passwordId: AutofillId? = null
        var usernameValue = ""
        var passwordValue = ""
        var webDomain = ""
        val packageName = structure.activityComponent?.packageName ?: ""
        val trustedBrowser = isTrustedBrowserPackage(packageName)

        fun extractNodeText(node: AssistStructure.ViewNode): String {
            val af = node.autofillValue
            if (af != null && af.isText) {
                return af.textValue?.toString() ?: ""
            }
            return node.text?.toString() ?: ""
        }

        fun walk(node: AssistStructure.ViewNode) {
            if (trustedBrowser && webDomain.isEmpty() && !node.webDomain.isNullOrEmpty()) {
                val schemeOk = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val scheme = node.webScheme?.lowercase()?.trim() ?: ""
                    scheme.isEmpty() || scheme == "http" || scheme == "https"
                } else {
                    true
                }
                if (schemeOk) {
                    webDomain = node.webDomain ?: ""
                }
            }

            val id = node.autofillId
            if (id != null && node.autofillType != View.AUTOFILL_TYPE_NONE) {
                val hints = node.autofillHints?.map { it.lowercase() } ?: emptyList()
                val hintText = (node.hint ?: "").lowercase()
                val idEntry = (node.idEntry ?: "").lowercase()
                val htmlAttrs = node.htmlInfo?.attributes
                    ?.associate { it.first.lowercase() to it.second.lowercase() }
                    ?: emptyMap()
                val htmlType = htmlAttrs["type"] ?: ""
                val htmlName = htmlAttrs["name"] ?: ""

                val isPasswordInput = isPasswordInputType(node.inputType) ||
                    htmlType == "password" ||
                    hints.any { it.contains("password") } ||
                    hintText.contains("password") ||
                    hintText.contains("密码") ||
                    idEntry.contains("password") ||
                    htmlName.contains("pass")

                val isUsernameInput = hints.any {
                    it.contains("username") || it.contains("email") || it.contains("phone")
                } ||
                    htmlType == "email" ||
                    hintText.contains("email") ||
                    hintText.contains("user") ||
                    hintText.contains("account") ||
                    hintText.contains("账号") ||
                    hintText.contains("用户名") ||
                    hintText.contains("邮箱") ||
                    hintText.contains("手机") ||
                    idEntry.contains("user") ||
                    idEntry.contains("email") ||
                    idEntry.contains("account") ||
                    idEntry.contains("login")

                if (isPasswordInput && passwordId == null) {
                    passwordId = id
                    passwordValue = extractNodeText(node)
                } else if (isUsernameInput && usernameId == null) {
                    usernameId = id
                    usernameValue = extractNodeText(node)
                } else if (node.className?.contains("EditText") == true &&
                    usernameId == null &&
                    passwordId == null
                ) {
                    usernameId = id
                    usernameValue = extractNodeText(node)
                }
            }

            for (i in 0 until node.childCount) {
                walk(node.getChildAt(i))
            }
        }

        for (i in 0 until structure.windowNodeCount) {
            val root = structure.getWindowNodeAt(i).rootViewNode
            if (root != null) {
                walk(root)
            }
        }

        return ParsedStructure(
            usernameId = usernameId,
            passwordId = passwordId,
            usernameValue = usernameValue,
            passwordValue = passwordValue,
            webDomain = webDomain,
            packageName = packageName,
        )
    }

    private fun isPasswordInputType(inputType: Int): Boolean {
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        return variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
            variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
            variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD
    }
}
