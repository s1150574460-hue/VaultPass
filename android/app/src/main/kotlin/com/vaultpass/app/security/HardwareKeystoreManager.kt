package com.vaultpass.app.security

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyInfo
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.security.keystore.StrongBoxUnavailableException
import android.util.Log
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import java.security.KeyStore
import java.security.ProviderException
import java.util.concurrent.atomic.AtomicBoolean
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec

data class HardwareSealResult(
    val wrappedBytes: ByteArray,
    val ivBytes: ByteArray,
    val backing: String,
)

/**
 * Hardware-backed AndroidKeyStore AES-256-GCM key binding using `BiometricPrompt.CryptoObject`.
 * Keys require `AUTH_BIOMETRIC_STRONG` per cryptographic operation and are automatically
 * invalidated if biometric enrollments change.
 */
object HardwareKeystoreManager {
    private const val TAG = "VaultPassHWKeystore"
    private const val ANDROID_KEYSTORE = "AndroidKeyStore"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val KEY_ALIAS_PREFIX = "vaultpass_hw_dek_"
    private const val GCM_TAG_BITS = 128
    private val SAFE_ALIAS_REGEX = Regex("^[a-zA-Z0-9_-]+$")

    private fun safeAlias(vaultId: String): String {
        require(SAFE_ALIAS_REGEX.matches(vaultId)) {
            "Invalid vaultId"
        }
        return "$KEY_ALIAS_PREFIX$vaultId"
    }

    fun getCapability(context: Context): Pair<Boolean, String> {
        val bioManager = BiometricManager.from(context)
        val status = bioManager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        if (status != BiometricManager.BIOMETRIC_SUCCESS) {
            return Pair(false, "none")
        }
        val hasStrongBox = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            context.packageManager.hasSystemFeature(PackageManager.FEATURE_STRONGBOX_KEYSTORE)
        return Pair(true, if (hasStrongBox) "strongbox" else "tee")
    }

    private fun generateHardwareKey(
        context: Context,
        alias: String,
    ): Pair<SecretKey, String> {
        val tryStrongBox = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            context.packageManager.hasSystemFeature(PackageManager.FEATURE_STRONGBOX_KEYSTORE)

        fun buildAndGenerate(strongBox: Boolean): SecretKey {
            val keyGenerator = KeyGenerator.getInstance(
                KeyProperties.KEY_ALGORITHM_AES,
                ANDROID_KEYSTORE,
            )
            val builder = KeyGenParameterSpec.Builder(
                alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setUserAuthenticationRequired(true)
                .setRandomizedEncryptionRequired(true)
                .setInvalidatedByBiometricEnrollment(true)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                builder.setUserAuthenticationParameters(
                    0,
                    KeyProperties.AUTH_BIOMETRIC_STRONG,
                )
            } else {
                @Suppress("DEPRECATION")
                builder.setUserAuthenticationValidityDurationSeconds(-1)
            }

            if (strongBox && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                builder.setIsStrongBoxBacked(true)
            }

            keyGenerator.init(builder.build())
            return keyGenerator.generateKey()
        }

        if (tryStrongBox) {
            try {
                return Pair(buildAndGenerate(true), "strongbox")
            } catch (e: StrongBoxUnavailableException) {
                Log.w(TAG, "StrongBox unavailable; falling back to hardware TEE", e)
            } catch (e: ProviderException) {
                val isStrongBoxUnavailable =
                    e is StrongBoxUnavailableException ||
                        e.cause is StrongBoxUnavailableException ||
                        (e.message?.contains("StrongBox", ignoreCase = true) == true)
                if (!isStrongBoxUnavailable) {
                    throw e
                }
                Log.w(TAG, "StrongBox HAL provider unavailable; falling back to hardware TEE", e)
            }
        }
        return Pair(buildAndGenerate(false), "tee")
    }

    private fun resolveKeyBacking(context: Context, key: SecretKey): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                val factory = SecretKeyFactory.getInstance(key.algorithm, ANDROID_KEYSTORE)
                val info = factory.getKeySpec(key, KeyInfo::class.java) as? KeyInfo
                if (info != null) {
                    return when (info.securityLevel) {
                        KeyProperties.SECURITY_LEVEL_STRONGBOX -> "strongbox"
                        KeyProperties.SECURITY_LEVEL_TRUSTED_ENVIRONMENT -> "tee"
                        else -> "tee"
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Unable to query KeyInfo securityLevel", e)
            }
        }
        return getCapability(context).second.takeIf { it != "none" } ?: "tee"
    }

    private fun loadKey(alias: String): SecretKey? {
        val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        if (!ks.containsAlias(alias)) return null
        return ks.getKey(alias, null) as? SecretKey
    }

    fun deleteKey(vaultId: String) {
        try {
            val alias = safeAlias(vaultId)
            val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
            if (ks.containsAlias(alias)) {
                ks.deleteEntry(alias)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed to delete Android Keystore alias for $vaultId", e)
        }
    }

    fun sealDek(
        activity: FragmentActivity,
        vaultId: String,
        dek: ByteArray,
        reason: String,
        onSuccess: (HardwareSealResult) -> Unit,
        onError: (code: String, message: String) -> Unit,
    ) {
        if (activity.isFinishing || activity.isDestroyed) {
            dek.fill(0)
            onError("ACTIVITY_UNAVAILABLE", "页面正在关闭，请稍后重试")
            return
        }
        val (capable, _) = getCapability(activity)
        if (!capable) {
            dek.fill(0)
            onError("UNSUPPORTED", "当前设备未启用强生物识别或不支持硬件密钥库")
            return
        }

        val alias = try {
            safeAlias(vaultId)
        } catch (e: Exception) {
            dek.fill(0)
            onError("INVALID_ARG", e.message ?: "无效的保险库 ID")
            return
        }

        val cipher: Cipher
        var backing: String
        var createdFreshKey = false
        try {
            val existing = loadKey(alias)
            if (existing != null) {
                cipher = Cipher.getInstance(TRANSFORMATION)
                try {
                    cipher.init(Cipher.ENCRYPT_MODE, existing)
                    backing = resolveKeyBacking(activity, existing)
                } catch (_: KeyPermanentlyInvalidatedException) {
                    val generated = generateHardwareKey(activity, alias)
                    backing = generated.second
                    createdFreshKey = true
                    cipher.init(Cipher.ENCRYPT_MODE, generated.first)
                }
            } else {
                val generated = generateHardwareKey(activity, alias)
                backing = generated.second
                createdFreshKey = true
                cipher = Cipher.getInstance(TRANSFORMATION)
                cipher.init(Cipher.ENCRYPT_MODE, generated.first)
            }
        } catch (e: Exception) {
            dek.fill(0)
            onError("CRYPTO_ERROR", "初始化硬件加密密钥失败: ${e.message}")
            return
        }

        val finished = AtomicBoolean(false)
        val executor = ContextCompat.getMainExecutor(activity)
        val prompt = BiometricPrompt(
            activity,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (!finished.compareAndSet(false, true)) return
                    dek.fill(0)
                    if (createdFreshKey) {
                        deleteKey(vaultId)
                    }
                    val isCancel = errorCode == BiometricPrompt.ERROR_USER_CANCELED ||
                        errorCode == BiometricPrompt.ERROR_NEGATIVE_BUTTON ||
                        errorCode == BiometricPrompt.ERROR_CANCELED
                    onError(
                        if (isCancel) "AUTH_CANCELLED" else "AUTH_FAILED",
                        errString.toString(),
                    )
                }

                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    if (!finished.compareAndSet(false, true)) return
                    try {
                        val authCipher = result.cryptoObject?.cipher
                        if (authCipher == null) {
                            if (createdFreshKey) deleteKey(vaultId)
                            onError("CRYPTO_ERROR", "生物识别未返回已授权的硬件加密对象")
                            return
                        }
                        val sealed = authCipher.doFinal(dek)
                        val iv = authCipher.iv ?: ByteArray(0)
                        onSuccess(HardwareSealResult(sealed, iv, backing))
                    } catch (e: Exception) {
                        if (createdFreshKey) deleteKey(vaultId)
                        onError("CRYPTO_ERROR", "硬件封装密钥失败: ${e.message}")
                    } finally {
                        dek.fill(0)
                    }
                }
            },
        )

        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle("VaultPass 硬件密钥绑定")
            .setSubtitle(reason)
            .setNegativeButtonText("取消")
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
            .build()

        try {
            prompt.authenticate(promptInfo, BiometricPrompt.CryptoObject(cipher))
        } catch (e: Exception) {
            if (finished.compareAndSet(false, true)) {
                dek.fill(0)
                if (createdFreshKey) deleteKey(vaultId)
                onError("AUTH_FAILED", "拉起生物识别弹窗失败: ${e.message}")
            }
        }
    }

    fun unsealDek(
        activity: FragmentActivity,
        vaultId: String,
        wrapped: ByteArray,
        iv: ByteArray,
        reason: String,
        onSuccess: (ByteArray) -> Unit,
        onError: (code: String, message: String) -> Unit,
    ) {
        val alias = try {
            safeAlias(vaultId)
        } catch (e: Exception) {
            onError("INVALID_ARG", e.message ?: "无效的保险库 ID")
            return
        }

        val key = try {
            loadKey(alias)
        } catch (e: Exception) {
            onError("CRYPTO_ERROR", "读取硬件密钥失败: ${e.message}")
            return
        }
        if (key == null) {
            onError("KEY_MISSING", "硬件密钥不存在，请使用主密码解锁后重新开启生物识别")
            return
        }

        val cipher: Cipher
        try {
            cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(GCM_TAG_BITS, iv))
        } catch (_: KeyPermanentlyInvalidatedException) {
            deleteKey(vaultId)
            onError(
                "KEY_INVALIDATED",
                "检测到系统生物识别信息已变更，原硬件密钥已失效，请使用主密码解锁后重新绑定",
            )
            return
        } catch (e: Exception) {
            onError("CRYPTO_ERROR", "初始化硬件解密失败: ${e.message}")
            return
        }

        val finished = AtomicBoolean(false)
        val executor = ContextCompat.getMainExecutor(activity)
        val prompt = BiometricPrompt(
            activity,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (!finished.compareAndSet(false, true)) return
                    val isCancel = errorCode == BiometricPrompt.ERROR_USER_CANCELED ||
                        errorCode == BiometricPrompt.ERROR_NEGATIVE_BUTTON ||
                        errorCode == BiometricPrompt.ERROR_CANCELED
                    onError(
                        if (isCancel) "AUTH_CANCELLED" else "AUTH_FAILED",
                        errString.toString(),
                    )
                }

                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    if (!finished.compareAndSet(false, true)) return
                    var plainDek: ByteArray? = null
                    try {
                        val authCipher = result.cryptoObject?.cipher
                        if (authCipher == null) {
                            onError("CRYPTO_ERROR", "生物识别未返回已授权的硬件解密对象")
                            return
                        }
                        plainDek = authCipher.doFinal(wrapped)
                        onSuccess(plainDek)
                    } catch (e: Exception) {
                        onError("CRYPTO_ERROR", "硬件解封密钥失败: ${e.message}")
                    } finally {
                        plainDek?.fill(0)
                    }
                }
            },
        )

        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle("VaultPass 硬件生物识别解锁")
            .setSubtitle(reason)
            .setNegativeButtonText("使用主密码")
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
            .build()

        if (activity.isFinishing || activity.isDestroyed) {
            onError("ACTIVITY_UNAVAILABLE", "页面正在关闭，请稍后重试")
            return
        }
        try {
            prompt.authenticate(promptInfo, BiometricPrompt.CryptoObject(cipher))
        } catch (e: Exception) {
            if (finished.compareAndSet(false, true)) {
                onError("AUTH_FAILED", "拉起生物识别弹窗失败: ${e.message}")
            }
        }
    }
}
