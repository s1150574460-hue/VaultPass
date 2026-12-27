package com.vaultpass.app.autofill

import android.app.PendingIntent
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.CancellationSignal
import android.service.autofill.AutofillService
import android.service.autofill.Dataset
import android.service.autofill.FillCallback
import android.service.autofill.FillRequest
import android.service.autofill.FillResponse
import android.service.autofill.InlinePresentation
import android.service.autofill.SaveCallback
import android.service.autofill.SaveInfo
import android.service.autofill.SaveRequest
import android.view.autofill.AutofillId
import android.view.autofill.AutofillValue
import android.widget.RemoteViews
import com.vaultpass.app.MainActivity
import com.vaultpass.app.R

class VaultPassAutofillService : AutofillService() {

    override fun onFillRequest(
        request: FillRequest,
        cancellationSignal: CancellationSignal,
        callback: FillCallback,
    ) {
        val latestStructure = request.fillContexts.lastOrNull()?.structure
        if (latestStructure == null) {
            callback.onSuccess(null)
            return
        }

        val parsed = AssistStructureParser.parse(latestStructure)
        if (!parsed.hasLoginFields) {
            callback.onSuccess(null)
            return
        }

        val responseBuilder = FillResponse.Builder()
        val authIntent = Intent(this, AutofillAuthActivity::class.java).apply {
            putExtra(AutofillAuthActivity.EXTRA_USERNAME_ID, parsed.usernameId)
            putExtra(AutofillAuthActivity.EXTRA_PASSWORD_ID, parsed.passwordId)
            putExtra(AutofillAuthActivity.EXTRA_WEB_DOMAIN, parsed.webDomain)
            putExtra(AutofillAuthActivity.EXTRA_PACKAGE_NAME, parsed.packageName)
        }

        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_CANCEL_CURRENT
        }
        val immutableFlags =
            PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val sender = PendingIntent.getActivity(
            this,
            request.id,
            authIntent,
            pendingFlags,
        ).intentSender
        val attributionIntent = PendingIntent.getActivity(
            this,
            request.id + 50000,
            Intent(this, MainActivity::class.java),
            immutableFlags,
        )

        if (!AutofillSessionStore.isUnlocked()) {
            val targetDesc = parsed.webDomain.ifEmpty { parsed.packageName }
            val presentation = buildPresentation(
                "解锁 VaultPass 以自动填充",
                targetDesc,
            )
            val inlineUnlock = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                InlineSuggestionHelper.buildInlinePresentation(
                    context = this,
                    request = request,
                    index = 0,
                    title = "解锁 VaultPass",
                    subtitle = targetDesc,
                    attributionIntent = attributionIntent,
                    pinned = true,
                )
            } else {
                null
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && inlineUnlock != null) {
                responseBuilder.setAuthentication(
                    parsed.allIds.toTypedArray(),
                    sender,
                    presentation,
                    inlineUnlock,
                )
            } else {
                responseBuilder.setAuthentication(
                    parsed.allIds.toTypedArray(),
                    sender,
                    presentation,
                )
            }
            if (parsed.passwordId != null && parsed.allIds.isNotEmpty()) {
                responseBuilder.setSaveInfo(
                    SaveInfo.Builder(
                        SaveInfo.SAVE_DATA_TYPE_PASSWORD or SaveInfo.SAVE_DATA_TYPE_USERNAME,
                        parsed.allIds.toTypedArray(),
                    ).build(),
                )
            }
            callback.onSuccess(responseBuilder.build())
            return
        }

        val matches = AutofillSessionStore.findMatches(
            parsed.webDomain,
            parsed.packageName,
        )
        val maxInline = InlineSuggestionHelper.maxInlineCount(request)
        val maxInlineMatches = if (maxInline > 1) maxInline - 1 else 0
        val appInlineIcon = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && maxInline > 0) {
            Icon.createWithResource(this, R.mipmap.ic_launcher)
        } else {
            null
        }
        var inlineUsed = 0

        for ((idx, match) in matches.withIndex()) {
            val entry = match.entry
            val subtitleBase = entry.username.ifEmpty { "点击填充凭据" }
            if (!match.isStrongDomainMatch) {
                // Weak package-name heuristic matches must never release plaintext credentials
                // without explicit user confirmation in AutofillAuthActivity.
                val dropdown = buildPresentation(entry.title, "$subtitleBase · 需在 VaultPass 确认")
                val inlinePres = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                    inlineUsed < maxInlineMatches
                ) {
                    InlineSuggestionHelper.buildInlinePresentation(
                        context = this,
                        request = request,
                        index = inlineUsed,
                        title = entry.title,
                        subtitle = "$subtitleBase · 确认",
                        attributionIntent = attributionIntent,
                        startIcon = appInlineIcon,
                    )?.also { inlineUsed++ }
                } else {
                    null
                }

                val fieldPairs = mutableListOf<Pair<AutofillId, AutofillValue?>>()
                if (parsed.usernameId != null) {
                    fieldPairs.add(parsed.usernameId to null)
                }
                if (parsed.passwordId != null) {
                    fieldPairs.add(parsed.passwordId to null)
                }
                if (fieldPairs.isNotEmpty()) {
                    val dsBuilder = buildDatasetBuilder(dropdown, inlinePres, fieldPairs)
                    dsBuilder.setAuthentication(sender)
                    responseBuilder.addDataset(dsBuilder.build())
                }
            } else if (entry.totpUri.isNotEmpty()) {
                val totpIntent = Intent(this, AutofillTotpBridgeActivity::class.java).apply {
                    putExtra(AutofillTotpBridgeActivity.EXTRA_ENTRY_ID, entry.id)
                    putExtra(AutofillAuthActivity.EXTRA_USERNAME_ID, parsed.usernameId)
                    putExtra(AutofillAuthActivity.EXTRA_PASSWORD_ID, parsed.passwordId)
                }
                val totpSender = PendingIntent.getActivity(
                    this,
                    request.id * 100 + idx + 1,
                    totpIntent,
                    pendingFlags,
                ).intentSender
                val dropdown = buildPresentation(entry.title, "$subtitleBase · 含 2FA")
                val inlinePres = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                    inlineUsed < maxInlineMatches
                ) {
                    InlineSuggestionHelper.buildInlinePresentation(
                        context = this,
                        request = request,
                        index = inlineUsed,
                        title = entry.title,
                        subtitle = "$subtitleBase · 2FA",
                        attributionIntent = attributionIntent,
                        startIcon = appInlineIcon,
                    )?.also { inlineUsed++ }
                } else {
                    null
                }

                val fieldPairs = mutableListOf<Pair<AutofillId, AutofillValue?>>()
                if (parsed.usernameId != null) {
                    fieldPairs.add(parsed.usernameId to null)
                }
                if (parsed.passwordId != null) {
                    fieldPairs.add(parsed.passwordId to null)
                }
                if (fieldPairs.isNotEmpty()) {
                    val dsBuilder = buildDatasetBuilder(dropdown, inlinePres, fieldPairs)
                    dsBuilder.setAuthentication(totpSender)
                    responseBuilder.addDataset(dsBuilder.build())
                }
            } else {
                val dropdown = buildPresentation(entry.title, subtitleBase)
                val inlinePres = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                    inlineUsed < maxInlineMatches
                ) {
                    InlineSuggestionHelper.buildInlinePresentation(
                        context = this,
                        request = request,
                        index = inlineUsed,
                        title = entry.title,
                        subtitle = subtitleBase,
                        attributionIntent = attributionIntent,
                        startIcon = appInlineIcon,
                    )?.also { inlineUsed++ }
                } else {
                    null
                }

                val fieldPairs = mutableListOf<Pair<AutofillId, AutofillValue>>()
                if (parsed.usernameId != null && entry.username.isNotEmpty()) {
                    fieldPairs.add(parsed.usernameId to AutofillValue.forText(entry.username))
                }
                if (parsed.passwordId != null && entry.password.isNotEmpty()) {
                    fieldPairs.add(parsed.passwordId to AutofillValue.forText(entry.password))
                }
                if (fieldPairs.isNotEmpty()) {
                    val dsBuilder = buildDatasetBuilder(dropdown, inlinePres, fieldPairs)
                    responseBuilder.addDataset(dsBuilder.build())
                }
            }
        }

        // Always provide an option to search/pick another item inside VaultPass
        val targetLabel = parsed.webDomain.ifEmpty { parsed.packageName }
        val pickDropdown = buildPresentation(
            "在 VaultPass 中选择其他凭据…",
            targetLabel,
        )
        val pickInline = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && maxInline > 0) {
            InlineSuggestionHelper.buildInlinePresentation(
                context = this,
                request = request,
                index = minOf(inlineUsed, maxInline - 1),
                title = "更多凭据…",
                subtitle = "VaultPass",
                attributionIntent = attributionIntent,
                pinned = true,
                startIcon = appInlineIcon,
            )
        } else {
            null
        }

        val pickPairs = mutableListOf<Pair<AutofillId, AutofillValue?>>()
        if (parsed.usernameId != null) {
            pickPairs.add(parsed.usernameId to null)
        }
        if (parsed.passwordId != null) {
            pickPairs.add(parsed.passwordId to null)
        }
        if (pickPairs.isNotEmpty()) {
            val pickDs = buildDatasetBuilder(pickDropdown, pickInline, pickPairs)
            pickDs.setAuthentication(sender)
            responseBuilder.addDataset(pickDs.build())
        }

        if (parsed.passwordId != null && parsed.allIds.isNotEmpty()) {
            val saveIds = parsed.allIds.toTypedArray()
            responseBuilder.setSaveInfo(
                SaveInfo.Builder(
                    SaveInfo.SAVE_DATA_TYPE_PASSWORD or SaveInfo.SAVE_DATA_TYPE_USERNAME,
                    saveIds,
                ).build(),
            )
        }

        callback.onSuccess(responseBuilder.build())
    }

    private fun buildDatasetBuilder(
        dropdown: RemoteViews,
        inlinePresentation: InlinePresentation?,
        fieldValues: List<Pair<AutofillId, AutofillValue?>>,
    ): Dataset.Builder {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && inlinePresentation != null) {
            val builder = Dataset.Builder()
            for ((id, value) in fieldValues) {
                builder.setValue(id, value, dropdown, inlinePresentation)
            }
            return builder
        }
        val builder = Dataset.Builder(dropdown)
        for ((id, value) in fieldValues) {
            builder.setValue(id, value)
        }
        return builder
    }

    override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
        val latestStructure = request.fillContexts.lastOrNull()?.structure
        if (latestStructure == null) {
            callback.onSuccess()
            return
        }
        val parsed = AssistStructureParser.parse(latestStructure)
        if (parsed.passwordValue.isEmpty()) {
            callback.onSuccess()
            return
        }

        AutofillSessionStore.setPendingSave(
            PendingSaveCredential(
                username = parsed.usernameValue,
                password = parsed.passwordValue,
                webDomain = parsed.webDomain,
                packageName = parsed.packageName,
            ),
        )

        val saveIntent = Intent(this, MainActivity::class.java).apply {
            putExtra(MainActivity.EXTRA_AUTOFILL_SAVE_MODE, true)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val sender = PendingIntent.getActivity(
            this,
            request.hashCode(),
            saveIntent,
            PendingIntent.FLAG_CANCEL_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            callback.onSuccess(sender.intentSender)
        } else {
            startActivity(saveIntent)
            callback.onSuccess()
        }
    }

    private fun buildPresentation(title: String, subtitle: String): RemoteViews {
        return RemoteViews(packageName, R.layout.autofill_suggestion_item).apply {
            setTextViewText(R.id.autofill_title, title)
            setTextViewText(R.id.autofill_subtitle, subtitle)
        }
    }
}
