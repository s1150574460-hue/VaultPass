package com.vaultpass.app.autofill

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
    val totpUri: String = "",
)

data class PendingSaveCredential(
    val username: String,
    val password: String,
    val webDomain: String,
    val packageName: String,
)

object AutofillSessionStore {
    @Volatile
    private var entries: List<AutofillEntry> = emptyList()

    @Volatile
    private var unlocked: Boolean = false

    @Volatile
    private var pendingSave: PendingSaveCredential? = null

    @Synchronized
    fun update(newEntries: List<AutofillEntry>) {
        entries = newEntries
        unlocked = true
    }

    @Synchronized
    fun clear() {
        entries = emptyList()
        unlocked = false
    }

    fun isUnlocked(): Boolean = unlocked

    fun findById(id: String): AutofillEntry? {
        if (!unlocked || id.isEmpty()) return null
        return entries.firstOrNull { it.id == id }
    }

    @Synchronized
    fun setPendingSave(cred: PendingSaveCredential?) {
        pendingSave = cred
    }

    fun getPendingSave(): PendingSaveCredential? = pendingSave

    @Synchronized
    fun clearPendingSave() {
        pendingSave = null
    }

    private val ignoredPackageSegments = setOf(
        "com", "org", "net", "io", "cn", "gov", "edu",
        "app", "android", "mobile", "client",
    )

    private val publicMultiLevelSuffixes = setOf(
        "com.cn", "net.cn", "org.cn", "gov.cn", "edu.cn",
        "co.uk", "org.uk", "ac.uk",
        "co.jp", "ne.jp",
        "com.hk", "com.tw", "com.au", "com.br", "co.kr", "co.in",
    )

    private fun isStrictDomainMatch(requestDomain: String, entryDomain: String): Boolean {
        if (requestDomain == entryDomain) return true
        if (requestDomain.endsWith(".$entryDomain") &&
            entryDomain.contains('.') &&
            entryDomain.length >= 4 &&
            !publicMultiLevelSuffixes.contains(entryDomain)
        ) {
            return true
        }
        if (entryDomain.endsWith(".$requestDomain") &&
            requestDomain.contains('.') &&
            requestDomain.length >= 4 &&
            !publicMultiLevelSuffixes.contains(requestDomain)
        ) {
            return true
        }
        return false
    }

    fun findMatches(webDomain: String?, packageName: String?): List<AutofillEntry> {
        if (!unlocked) return emptyList()
        val domain = (webDomain ?: "").lowercase().trim()
        val pkg = (packageName ?: "").lowercase().trim()

        if (domain.isEmpty() && pkg.isEmpty()) {
            return emptyList()
        }

        val scored = entries.mapNotNull { entry ->
            val eDomain = entry.domain.lowercase().trim()
            val eTitle = entry.title.lowercase().trim()
            var score = 0
            if (domain.isNotEmpty() && eDomain.isNotEmpty()) {
                if (isStrictDomainMatch(domain, eDomain)) {
                    score += if (domain == eDomain) 12 else 10
                }
            } else if (domain.isEmpty() && pkg.isNotEmpty()) {
                val pkgParts = pkg.split('.').filter {
                    it.length >= 3 && !ignoredPackageSegments.contains(it)
                }
                if (pkgParts.any { eTitle.contains(it) || eDomain.contains(it) }) {
                    score += 4
                }
            }
            if (score > 0) Pair(score, entry) else null
        }.sortedByDescending { it.first }

        return scored.map { it.second }
    }
}
