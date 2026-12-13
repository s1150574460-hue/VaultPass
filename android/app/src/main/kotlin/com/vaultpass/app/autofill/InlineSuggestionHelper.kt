package com.vaultpass.app.autofill

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.content.Context
import android.graphics.drawable.Icon
import android.os.Build
import android.service.autofill.FillRequest
import android.service.autofill.InlinePresentation
import android.util.Log
import androidx.annotation.RequiresApi
import androidx.autofill.inline.UiVersions
import androidx.autofill.inline.v1.InlineSuggestionUi
import com.vaultpass.app.R

object InlineSuggestionHelper {

    fun maxInlineCount(request: FillRequest): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return 0
        return request.inlineSuggestionsRequest?.maxSuggestionCount ?: 0
    }

    @SuppressLint("RestrictedApi")
    @RequiresApi(Build.VERSION_CODES.R)
    fun buildInlinePresentation(
        context: Context,
        request: FillRequest,
        index: Int,
        title: String,
        subtitle: String,
        attributionIntent: PendingIntent,
        pinned: Boolean = false,
        startIcon: Icon? = null,
    ): InlinePresentation? {
        if (index < 0) return null
        val inlineRequest = request.inlineSuggestionsRequest ?: return null
        val maxCount = inlineRequest.maxSuggestionCount
        if (maxCount <= 0 || index >= maxCount) return null
        val specs = inlineRequest.inlinePresentationSpecs
        if (specs.isEmpty()) return null

        val spec = specs[minOf(index, specs.lastIndex)]
        return try {
            val supportedVersions = UiVersions.getVersions(spec.style)
            if (!supportedVersions.contains(UiVersions.INLINE_UI_VERSION_1)) {
                return null
            }
            val icon = startIcon ?: Icon.createWithResource(context, R.mipmap.ic_launcher)
            val contentBuilder = InlineSuggestionUi.newContentBuilder(attributionIntent)
                .setTitle(title)
                .setStartIcon(icon)
                .setContentDescription(
                    if (subtitle.isNotEmpty()) "$title ($subtitle)" else title,
                )
            if (subtitle.isNotEmpty()) {
                contentBuilder.setSubtitle(subtitle)
            }
            InlinePresentation(contentBuilder.build().slice, spec, pinned)
        } catch (e: Exception) {
            Log.w("VaultPassAutofill", "InlinePresentation build failed: ${e.javaClass.simpleName}")
            null
        }
    }
}
