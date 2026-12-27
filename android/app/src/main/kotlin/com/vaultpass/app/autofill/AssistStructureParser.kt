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

    private fun hasHint(hints: Array<String>?, needle: String): Boolean {
        if (hints == null) return false
        for (h in hints) {
            if (h.contains(needle, ignoreCase = true)) return true
        }
        return false
    }

    private fun hasAnyUsernameHint(hints: Array<String>?): Boolean {
        if (hints == null) return false
        for (h in hints) {
            if (h.contains("username", ignoreCase = true) ||
                h.contains("email", ignoreCase = true) ||
                h.contains("phone", ignoreCase = true)
            ) {
                return true
            }
        }
        return false
    }

    fun parse(structure: AssistStructure): ParsedStructure {
        var usernameId: AutofillId? = null
        var passwordId: AutofillId? = null
        var lastPrecedingEditTextId: AutofillId? = null
        var lastPrecedingEditTextValue = ""
        var hasExplicitUsername = false
        var usernameValue = ""
        var passwordValue = ""
        var webDomain = ""
        var fallbackWebDomain = ""
        val packageName = structure.activityComponent?.packageName ?: ""
        val trustedBrowser = isTrustedBrowserPackage(packageName)

        fun isDone(): Boolean =
            passwordId != null && hasExplicitUsername && (!trustedBrowser || webDomain.isNotEmpty())

        fun extractNodeText(node: AssistStructure.ViewNode): String {
            val af = node.autofillValue
            if (af != null && af.isText) {
                return af.textValue?.toString() ?: ""
            }
            return node.text?.toString() ?: ""
        }

        fun walk(
            node: AssistStructure.ViewNode,
            inheritedWebDomain: String,
            inGoneSubtree: Boolean,
        ) {
            if (isDone()) return
            val isHidden = inGoneSubtree ||
                node.visibility == View.GONE ||
                node.visibility == View.INVISIBLE ||
                node.alpha <= 0.01f
            var nodeDomain = inheritedWebDomain
            if (trustedBrowser && !node.webDomain.isNullOrEmpty()) {
                val schemeOk = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    val scheme = node.webScheme?.trim() ?: ""
                    scheme.isEmpty() ||
                        scheme.equals("http", ignoreCase = true) ||
                        scheme.equals("https", ignoreCase = true)
                } else {
                    true
                }
                if (schemeOk) {
                    val candidateDomain = node.webDomain ?: ""
                    if (candidateDomain.isNotEmpty()) {
                        nodeDomain = candidateDomain
                        if (fallbackWebDomain.isEmpty()) {
                            fallbackWebDomain = candidateDomain
                        }
                    }
                } else {
                    nodeDomain = ""
                }
            }
            if (isHidden && (!trustedBrowser || nodeDomain.isNotEmpty())) {
                return
            }

            if (!isHidden) {
                val id = node.autofillId
                if (id != null && node.autofillType != View.AUTOFILL_TYPE_NONE) {
                    val hints = node.autofillHints
                    val hintText = node.hint?.toString() ?: ""
                    val idEntry = node.idEntry ?: ""
                    var htmlType = ""
                    var htmlName = ""
                    val attrs = node.htmlInfo?.attributes
                    if (attrs != null) {
                        for (attr in attrs) {
                            val attrKey = attr.first ?: continue
                            val attrVal = attr.second ?: ""
                            if (attrKey.equals("type", ignoreCase = true)) {
                                htmlType = attrVal
                            } else if (attrKey.equals("name", ignoreCase = true)) {
                                htmlName = attrVal
                            }
                        }
                    }

                    val isPasswordInput = isPasswordInputType(node.inputType) ||
                        htmlType.equals("password", ignoreCase = true) ||
                        hasHint(hints, "password") ||
                        hintText.contains("password", ignoreCase = true) ||
                        hintText.contains("密码") ||
                        idEntry.contains("password", ignoreCase = true) ||
                        htmlName.contains("pass", ignoreCase = true)

                    if (isPasswordInput && passwordId == null) {
                        passwordId = id
                        passwordValue = extractNodeText(node)
                        if (nodeDomain.isNotEmpty()) {
                            webDomain = nodeDomain
                        }
                        if (usernameId == null && lastPrecedingEditTextId != null) {
                            usernameId = lastPrecedingEditTextId
                            usernameValue = lastPrecedingEditTextValue
                        }
                    } else {
                        val isUsernameInput = hasAnyUsernameHint(hints) ||
                            htmlType.equals("email", ignoreCase = true) ||
                            htmlType.equals("tel", ignoreCase = true) ||
                            htmlName.contains("user", ignoreCase = true) ||
                            htmlName.contains("email", ignoreCase = true) ||
                            htmlName.contains("account", ignoreCase = true) ||
                            htmlName.contains("login", ignoreCase = true) ||
                            htmlName.contains("phone", ignoreCase = true) ||
                            hintText.contains("email", ignoreCase = true) ||
                            hintText.contains("user", ignoreCase = true) ||
                            hintText.contains("account", ignoreCase = true) ||
                            hintText.contains("账号") ||
                            hintText.contains("用户名") ||
                            hintText.contains("邮箱") ||
                            hintText.contains("手机") ||
                            idEntry.contains("user", ignoreCase = true) ||
                            idEntry.contains("email", ignoreCase = true) ||
                            idEntry.contains("account", ignoreCase = true) ||
                            idEntry.contains("login", ignoreCase = true)

                        if (isUsernameInput && (!hasExplicitUsername || usernameId == null)) {
                            usernameId = id
                            usernameValue = extractNodeText(node)
                            hasExplicitUsername = true
                            if (nodeDomain.isNotEmpty() && webDomain.isEmpty()) {
                                webDomain = nodeDomain
                            }
                        } else if (node.className?.contains("EditText") == true &&
                            passwordId == null
                        ) {
                            lastPrecedingEditTextId = id
                            lastPrecedingEditTextValue = extractNodeText(node)
                        }
                    }
                }
            }

            if (isDone()) return
            for (i in 0 until node.childCount) {
                walk(node.getChildAt(i), nodeDomain, isHidden)
                if (isDone()) return
            }
        }

        for (i in 0 until structure.windowNodeCount) {
            val root = structure.getWindowNodeAt(i).rootViewNode
            if (root != null) {
                walk(root, "", false)
            }
        }

        val resolvedWebDomain = if (webDomain.isNotEmpty()) webDomain else fallbackWebDomain

        return ParsedStructure(
            usernameId = usernameId,
            passwordId = passwordId,
            usernameValue = usernameValue,
            passwordValue = passwordValue,
            webDomain = resolvedWebDomain,
            packageName = packageName,
        )
    }

    private fun isPasswordInputType(inputType: Int): Boolean {
        val inputClass = inputType and InputType.TYPE_MASK_CLASS
        val variation = inputType and InputType.TYPE_MASK_VARIATION
        return when (inputClass) {
            InputType.TYPE_CLASS_TEXT ->
                variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                    variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD ||
                    variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
            InputType.TYPE_CLASS_NUMBER ->
                variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD
            else -> false
        }
    }
}
