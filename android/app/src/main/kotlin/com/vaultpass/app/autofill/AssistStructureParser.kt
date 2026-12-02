package com.vaultpass.app.autofill

import android.app.assist.AssistStructure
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
    fun parse(structure: AssistStructure): ParsedStructure {
        var usernameId: AutofillId? = null
        var passwordId: AutofillId? = null
        var usernameValue = ""
        var passwordValue = ""
        var webDomain = ""
        val packageName = structure.activityComponent?.packageName ?: ""

        fun extractNodeText(node: AssistStructure.ViewNode): String {
            val af = node.autofillValue
            if (af != null && af.isText) {
                return af.textValue?.toString() ?: ""
            }
            return node.text?.toString() ?: ""
        }

        fun walk(node: AssistStructure.ViewNode) {
            if (webDomain.isEmpty() && !node.webDomain.isNullOrEmpty()) {
                webDomain = node.webDomain ?: ""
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
