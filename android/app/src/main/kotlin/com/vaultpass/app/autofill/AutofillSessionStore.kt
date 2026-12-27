package com.vaultpass.app.autofill

import android.os.SystemClock
import android.util.Base64
import java.security.MessageDigest
import java.security.SecureRandom

/**
 * Volatile process-memory store for unlocked autofill entries.
 * Never persisted to disk; cleared immediately when the user locks the vault.
 */
data class AutofillEntry(
    val id: String,
    val title: String,
    val username: String,
    val password: String,
    val domain: String,
    val domains: List<String> = emptyList(),
    val totpUri: String = "",
) {
    val allDomains: List<String>
        get() = if (domains.isNotEmpty()) {
            domains
        } else if (domain.isNotEmpty()) {
            listOf(domain)
        } else {
            emptyList()
        }
}

data class AutofillMatch(
    val entry: AutofillEntry,
    val isStrongDomainMatch: Boolean,
)

data class PendingSaveCredential(
    val username: String,
    val password: String,
    val webDomain: String,
    val packageName: String,
)

data class PendingAutofillPickToken(
    val token: String,
    val webDomain: String,
    val packageName: String,
    val createdAtElapsedMs: Long,
)

object AutofillSessionStore {
    private const val PICK_TOKEN_TTL_MS = 300_000L
    private const val PENDING_SAVE_TTL_MS = 300_000L
    private val secureRandom = SecureRandom()

    @Volatile
    private var entries: List<AutofillEntry> = emptyList()

    @Volatile
    private var unlocked: Boolean = false

    @Volatile
    private var pendingSave: PendingSaveCredential? = null

    @Volatile
    private var pendingSaveCreatedAtMs: Long = 0L

    @Volatile
    private var pendingPickToken: PendingAutofillPickToken? = null

    @Synchronized
    fun issueAutofillPickToken(webDomain: String, packageName: String): String {
        val bytes = ByteArray(32)
        secureRandom.nextBytes(bytes)
        val token = Base64.encodeToString(bytes, Base64.NO_WRAP or Base64.URL_SAFE)
        pendingPickToken = PendingAutofillPickToken(
            token = token,
            webDomain = webDomain,
            packageName = packageName,
            createdAtElapsedMs = SystemClock.elapsedRealtime(),
        )
        return token
    }

    @Synchronized
    fun consumeAutofillPickToken(token: String?): PendingAutofillPickToken? {
        val current = pendingPickToken
        if (token.isNullOrEmpty() || current == null) {
            return null
        }
        val elapsed = SystemClock.elapsedRealtime() - current.createdAtElapsedMs
        val isExpired = elapsed < 0L || elapsed > PICK_TOKEN_TTL_MS
        val isMatch = MessageDigest.isEqual(
            current.token.toByteArray(Charsets.UTF_8),
            token.toByteArray(Charsets.UTF_8),
        )
        if (isMatch || isExpired) {
            pendingPickToken = null
        }
        if (isExpired || !isMatch) {
            return null
        }
        return current
    }

    @Synchronized
    fun clearAutofillPickTokenIfMatches(token: String?) {
        val current = pendingPickToken
        if (token != null && current != null && current.token == token) {
            pendingPickToken = null
        }
    }

    @Synchronized
    fun update(newEntries: List<AutofillEntry>) {
        entries = newEntries
        unlocked = true
    }

    @Synchronized
    fun clear() {
        entries = emptyList()
        unlocked = false
        pendingSave = null
        pendingSaveCreatedAtMs = 0L
    }

    fun isUnlocked(): Boolean = unlocked

    fun findById(id: String): AutofillEntry? {
        if (!unlocked || id.isEmpty()) return null
        return entries.firstOrNull { it.id == id }
    }

    @Synchronized
    fun setPendingSave(cred: PendingSaveCredential?) {
        pendingSave = cred
        pendingSaveCreatedAtMs = if (cred != null) SystemClock.elapsedRealtime() else 0L
    }

    @Synchronized
    fun getPendingSave(): PendingSaveCredential? {
        val current = pendingSave ?: return null
        val elapsed = SystemClock.elapsedRealtime() - pendingSaveCreatedAtMs
        if (elapsed < 0L || elapsed > PENDING_SAVE_TTL_MS) {
            pendingSave = null
            pendingSaveCreatedAtMs = 0L
            return null
        }
        return current
    }

    @Synchronized
    fun clearPendingSave() {
        pendingSave = null
        pendingSaveCreatedAtMs = 0L
    }

    private val ignoredPackageSegments = setOf(
        "com", "org", "net", "io", "cn", "gov", "edu",
        "app", "android", "mobile", "client",
        "pro", "plus", "lite", "free", "beta", "main",
        "login", "auth", "browser",
    )

    private val exactHostCloudParentSuffixes = setOf(
        "amazonaws.com",
        "amazonaws.com.cn",
    )

    private val equivalentDomainGroups = listOf(
        setOf("google.com", "gmail.com", "youtube.com", "google.com.hk", "google.cn", "google.co.jp", "google.co.uk"),
        setOf("apple.com", "icloud.com", "icloud.com.cn", "me.com", "mac.com"),
        setOf("microsoft.com", "microsoftonline.com", "live.com", "outlook.com", "office.com", "office365.com", "msn.com", "xbox.com"),
        setOf("taobao.com", "tmall.com", "alipay.com", "aliyun.com", "1688.com"),
        setOf("qq.com", "wechat.com", "tencent.com"),
        setOf("jd.com", "360buy.com"),
        setOf("douyin.com", "bytedance.com", "feishu.cn"),
        setOf("baidu.com"),
    )

    private val domainGroupIndex: Map<String, Int> = buildMap {
        equivalentDomainGroups.forEachIndexed { idx, group ->
            for (d in group) put(d, idx)
        }
    }

    private val publicMultiLevelSuffixes = setOf(
        "co.uk", "org.uk", "ac.uk", "gov.uk",
        "com.cn", "net.cn", "org.cn", "gov.cn", "edu.cn",
        "com.hk", "com.tw", "org.tw",
        "com.au", "net.au", "org.au",
        "co.jp", "ne.jp", "or.jp", "go.jp",
        "co.kr", "com.sg", "com.br", "com.mx",
        "co.in", "co.nz", "co.za",
        "github.io", "gitlab.io", "pages.dev",
        "vercel.app", "vercel.sh", "netlify.app", "netlify.com",
        "herokuapp.com", "appspot.com", "azurewebsites.net",
        "cloudfront.net", "workers.dev",
        "web.app", "firebaseapp.com", "fly.dev", "onrender.com",
        "railway.app", "ngrok-free.app", "ngrok.io", "ngrok.app",
        "trycloudflare.com", "hf.space", "deno.dev", "supabase.co",
        "surge.sh", "duckdns.org", "synology.me", "myqnapcloud.com",
        "pythonanywhere.com", "repl.co", "replit.app",
    )

    private val ipv4Regex = Regex("^\\d{1,3}(\\.\\d{1,3}){3}$")

    private fun normalizeHost(host: String): String {
        var clean = host.lowercase().trim()
        while (clean.endsWith('.')) {
            clean = clean.substring(0, clean.length - 1)
        }
        if (clean.startsWith('[') && clean.endsWith(']') && clean.length > 2) {
            clean = clean.substring(1, clean.length - 1)
        }
        return clean
    }

    private fun isIpLiteral(host: String): Boolean {
        if (host.isEmpty()) return false
        return ipv4Regex.matches(host) || host.contains(':')
    }

    private fun registrableBase(host: String): String? {
        val clean = normalizeHost(host)
        if (clean.isEmpty()) return null
        val parts = clean.split('.').filter { it.isNotEmpty() }
        if (parts.size < 2) return clean
        for (exactParent in exactHostCloudParentSuffixes) {
            if (clean == exactParent) return null
            if (clean.endsWith(".$exactParent")) return clean
        }
        val lastTwo = "${parts[parts.size - 2]}.${parts[parts.size - 1]}"
        if (publicMultiLevelSuffixes.contains(lastTwo)) {
            if (parts.size < 3) return null
            return "${parts[parts.size - 3]}.$lastTwo"
        }
        if (parts.size >= 3) {
            val lastThree = "${parts[parts.size - 3]}.${parts[parts.size - 2]}.${parts[parts.size - 1]}"
            if (publicMultiLevelSuffixes.contains(lastThree)) {
                if (parts.size < 4) return null
                return "${parts[parts.size - 4]}.$lastThree"
            }
        }
        return lastTwo
    }

    private fun isStrictDomainMatchWithPrecomputed(
        cleanReq: String,
        reqIsIp: Boolean,
        reqBase: String?,
        reqGroup: Int?,
        cleanEntry: String,
    ): Boolean {
        if (cleanReq.isEmpty() || cleanEntry.isEmpty()) return false
        if (cleanReq == cleanEntry) return true
        // IPv4/IPv6 literals never match across different addresses or suffix rules.
        if (reqIsIp || isIpLiteral(cleanEntry)) return false
        if (reqBase == null) return false
        val entryBase = registrableBase(cleanEntry) ?: return false
        if (reqBase == entryBase) return true
        return reqGroup != null && domainGroupIndex[entryBase] == reqGroup
    }

    fun findMatches(webDomain: String?, packageName: String?): List<AutofillMatch> {
        if (!unlocked) return emptyList()
        val domain = normalizeHost(webDomain ?: "")
        val pkg = (packageName ?: "").lowercase().trim()

        if (domain.isEmpty() && pkg.isEmpty()) {
            return emptyList()
        }

        val reqIsIp = domain.isNotEmpty() && isIpLiteral(domain)
        val reqBase = if (domain.isNotEmpty() && !reqIsIp) registrableBase(domain) else null
        val reqGroup = if (reqBase != null) domainGroupIndex[reqBase] else null
        val pkgParts = if (domain.isEmpty() && pkg.isNotEmpty()) {
            pkg.split('.').filter {
                it.length >= 4 && !ignoredPackageSegments.contains(it)
            }
        } else {
            emptyList()
        }

        val scored = entries.mapNotNull { entry ->
            val eDomains = entry.allDomains.map { normalizeHost(it) }.filter { it.isNotEmpty() }
            if (domain.isNotEmpty() && eDomains.isNotEmpty()) {
                var bestScore = 0
                for (eDomain in eDomains) {
                    if (isStrictDomainMatchWithPrecomputed(domain, reqIsIp, reqBase, reqGroup, eDomain)) {
                        val s = if (domain == eDomain) 12 else 10
                        if (s > bestScore) bestScore = s
                    }
                }
                if (bestScore > 0) Triple(bestScore, true, entry) else null
            } else if (pkgParts.isNotEmpty()) {
                val eTitle = entry.title.lowercase().trim()
                if (pkgParts.any { eTitle.contains(it) || eDomains.any { d -> d.contains(it) } }) {
                    Triple(4, false, entry)
                } else {
                    null
                }
            } else {
                null
            }
        }.sortedByDescending { it.first }

        return scored.map { (_, strongDomain, entry) ->
            AutofillMatch(entry = entry, isStrongDomainMatch = strongDomain)
        }
    }
}
