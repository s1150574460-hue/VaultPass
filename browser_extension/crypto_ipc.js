(function (root) {
  'use strict';

  const subtle =
    (root.crypto && root.crypto.subtle) ||
    (typeof globalThis !== 'undefined' &&
      globalThis.crypto &&
      globalThis.crypto.subtle) ||
    (typeof require === 'function' ? require('crypto').webcrypto.subtle : null);

  const getRandomValues = (arr) => {
    const cryptoObj =
      (root.crypto && typeof root.crypto.getRandomValues === 'function'
        ? root.crypto
        : null) ||
      (typeof globalThis !== 'undefined' &&
      globalThis.crypto &&
      typeof globalThis.crypto.getRandomValues === 'function'
        ? globalThis.crypto
        : null) ||
      (typeof require === 'function' ? require('crypto').webcrypto : null);
    if (!cryptoObj) {
      throw new Error('Web Crypto getRandomValues 不可用');
    }
    return cryptoObj.getRandomValues(arr);
  };

  const encoder = new TextEncoder();
  const decoder = new TextDecoder();

  // Curve25519 prime p = 2^255 - 19 and Montgomery constant (A - 2) / 4 = 121665
  const P = (1n << 255n) - 19n;
  const A24 = 121665n;

  function modP(n) {
    const r = n % P;
    return r >= 0n ? r : r + P;
  }

  function modPow(base, exp, mod) {
    let result = 1n;
    let b = base % mod;
    if (b < 0n) b += mod;
    let e = exp;
    while (e > 0n) {
      if ((e & 1n) === 1n) {
        result = (result * b) % mod;
      }
      e >>= 1n;
      b = (b * b) % mod;
    }
    return result;
  }

  function decodeLittleEndian(bytes) {
    let sum = 0n;
    for (let i = 0; i < 32; i++) {
      sum += BigInt(bytes[i]) << BigInt(8 * i);
    }
    return sum;
  }

  function decodeScalar25519(bytes) {
    if (bytes.length !== 32) {
      throw new Error('X25519 私钥长度必须为 32 字节');
    }
    const clamped = new Uint8Array(bytes);
    clamped[0] &= 248;
    clamped[31] &= 127;
    clamped[31] |= 64;
    return decodeLittleEndian(clamped);
  }

  function decodeUCoordinate(bytes) {
    if (bytes.length !== 32) {
      throw new Error('X25519 公钥长度必须为 32 字节');
    }
    const copy = new Uint8Array(bytes);
    copy[31] &= 127;
    return decodeLittleEndian(copy);
  }

  function encodeUCoordinate(u) {
    const normalized = modP(u);
    const out = new Uint8Array(32);
    for (let i = 0; i < 32; i++) {
      out[i] = Number((normalized >> BigInt(8 * i)) & 0xffn);
    }
    return out;
  }

  function x25519(scalarBytes, uBytes) {
    const k = decodeScalar25519(scalarBytes);
    const x1 = decodeUCoordinate(uBytes);

    let x2 = 1n;
    let z2 = 0n;
    let x3 = x1;
    let z3 = 1n;
    let swap = 0n;

    for (let t = 254; t >= 0; t--) {
      const kt = (k >> BigInt(t)) & 1n;
      swap ^= kt;
      if (swap !== 0n) {
        [x2, x3] = [x3, x2];
        [z2, z3] = [z3, z2];
      }
      swap = kt;

      const A = modP(x2 + z2);
      const AA = modP(A * A);
      const B = modP(x2 - z2);
      const BB = modP(B * B);
      const E = modP(AA - BB);
      const C = modP(x3 + z3);
      const D = modP(x3 - z3);
      const DA = modP(D * A);
      const CB = modP(C * B);
      const sum = modP(DA + CB);
      const diff = modP(DA - CB);

      x3 = modP(sum * sum);
      z3 = modP(x1 * modP(diff * diff));
      x2 = modP(AA * BB);
      z2 = modP(E * modP(AA + modP(A24 * E)));
    }

    if (swap !== 0n) {
      [x2, x3] = [x3, x2];
      [z2, z3] = [z3, z2];
    }

    const res = modP(x2 * modPow(z2, P - 2n, P));
    return encodeUCoordinate(res);
  }

  function x25519BasePoint() {
    const u = new Uint8Array(32);
    u[0] = 9;
    return u;
  }

  function generateX25519KeyPair() {
    const privateKey = randomBytes(32);
    const publicKey = x25519(privateKey, x25519BasePoint());
    return { privateKey, publicKey };
  }

  function x25519SharedSecret(privateKey, peerPublicKey) {
    const shared = x25519(privateKey, peerPublicKey);
    let zeroAcc = 0;
    for (let i = 0; i < shared.length; i++) {
      zeroAcc |= shared[i];
    }
    if (zeroAcc === 0) {
      throw new Error('非法的 X25519 对端公钥（全零共享密钥）');
    }
    return shared;
  }

  function randomBytes(length) {
    const buf = new Uint8Array(length);
    getRandomValues(buf);
    return buf;
  }

  function toBase64(bytes) {
    if (typeof Buffer !== 'undefined') {
      return Buffer.from(bytes).toString('base64');
    }
    const chunkSize = 0x8000;
    if (bytes.length <= chunkSize) {
      return btoa(String.fromCharCode.apply(null, bytes));
    }
    const chunks = [];
    for (let i = 0; i < bytes.length; i += chunkSize) {
      chunks.push(
        String.fromCharCode.apply(null, bytes.subarray(i, i + chunkSize))
      );
    }
    return btoa(chunks.join(''));
  }

  function fromBase64(str) {
    if (typeof Buffer !== 'undefined') {
      return new Uint8Array(Buffer.from(str, 'base64'));
    }
    const binary = atob(str);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return bytes;
  }

  function concatBytes(a, b) {
    const out = new Uint8Array(a.length + b.length);
    out.set(a, 0);
    out.set(b, a.length);
    return out;
  }

  function constantTimeEquals(a, b) {
    if (!a || !b || a.length !== b.length) return false;
    let diff = 0;
    for (let i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff === 0;
  }

  async function hkdfSha256(ikmBytes, saltBytes, infoStr, length = 32) {
    if (!subtle) throw new Error('Web Crypto subtle 不可用');
    const keyMaterial = await subtle.importKey(
      'raw',
      ikmBytes,
      'HKDF',
      false,
      ['deriveBits']
    );
    const bits = await subtle.deriveBits(
      {
        name: 'HKDF',
        hash: 'SHA-256',
        salt: saltBytes,
        info: encoder.encode(infoStr),
      },
      keyMaterial,
      length * 8
    );
    return new Uint8Array(bits);
  }

  const hmacKeyCache = new WeakMap();
  const aesEncryptKeyCache = new WeakMap();
  const aesDecryptKeyCache = new WeakMap();

  function getCachedCryptoKey(cache, rawKeyBytes, factory) {
    if (rawKeyBytes && typeof rawKeyBytes === 'object') {
      let promise = cache.get(rawKeyBytes);
      if (!promise) {
        promise = factory().catch((err) => {
          cache.delete(rawKeyBytes);
          throw err;
        });
        cache.set(rawKeyBytes, promise);
      }
      return promise;
    }
    return factory();
  }

  async function hmacSha256(keyBytes, messageStr) {
    if (!subtle) throw new Error('Web Crypto subtle 不可用');
    const cryptoKey = await getCachedCryptoKey(hmacKeyCache, keyBytes, () =>
      subtle.importKey(
        'raw',
        keyBytes,
        { name: 'HMAC', hash: 'SHA-256' },
        false,
        ['sign']
      )
    );
    const sig = await subtle.sign('HMAC', cryptoKey, encoder.encode(messageStr));
    return new Uint8Array(sig);
  }

  async function encryptAesGcm({ sessionKey, clientId, direction, seq, payload }) {
    if (!subtle) throw new Error('Web Crypto subtle 不可用');
    const nonce = randomBytes(12);
    const aad = encoder.encode(`vp-ipc:1|${clientId}|${direction}|${seq}`);
    const plaintext = encoder.encode(JSON.stringify(payload));
    const cryptoKey = await getCachedCryptoKey(
      aesEncryptKeyCache,
      sessionKey,
      () =>
        subtle.importKey(
          'raw',
          sessionKey,
          { name: 'AES-GCM' },
          false,
          ['encrypt']
        )
    );
    let encrypted;
    try {
      encrypted = new Uint8Array(
        await subtle.encrypt(
          {
            name: 'AES-GCM',
            iv: nonce,
            additionalData: aad,
            tagLength: 128,
          },
          cryptoKey,
          plaintext
        )
      );
    } finally {
      plaintext.fill(0);
    }
    // Web Crypto returns ciphertext || 16-byte auth tag; BrowserIpcServer expects split fields
    const splitAt = encrypted.length - 16;
    const ct = encrypted.subarray(0, splitAt);
    const tag = encrypted.subarray(splitAt);
    return {
      type: 'enc',
      seq,
      nonce: toBase64(nonce),
      ct: toBase64(ct),
      tag: toBase64(tag),
    };
  }

  async function decryptAesGcm({ sessionKey, clientId, direction, expectedSeq, envelope }) {
    if (!subtle) throw new Error('Web Crypto subtle 不可用');
    if (envelope.seq !== expectedSeq) {
      throw new Error(`序号异常: 期望 ${expectedSeq}，收到 ${envelope.seq}`);
    }
    const nonce = fromBase64(envelope.nonce);
    const ct = fromBase64(envelope.ct);
    const tag = fromBase64(envelope.tag);
    if (nonce.length !== 12 || tag.length !== 16) {
      throw new Error('AES-GCM 信封参数长度无效');
    }
    const aad = encoder.encode(`vp-ipc:1|${clientId}|${direction}|${expectedSeq}`);
    const combined = concatBytes(ct, tag);
    const cryptoKey = await getCachedCryptoKey(
      aesDecryptKeyCache,
      sessionKey,
      () =>
        subtle.importKey(
          'raw',
          sessionKey,
          { name: 'AES-GCM' },
          false,
          ['decrypt']
        )
    );
    const decrypted = await subtle.decrypt(
      {
        name: 'AES-GCM',
        iv: nonce,
        additionalData: aad,
        tagLength: 128,
      },
      cryptoKey,
      combined
    );
    const decryptedBytes = new Uint8Array(decrypted);
    try {
      return JSON.parse(decoder.decode(decryptedBytes));
    } finally {
      decryptedBytes.fill(0);
    }
  }

  async function buildPairConfirmProof({ sharedSecret, serverNonce, clientId, code }) {
    const pairKey = await hkdfSha256(
      sharedSecret,
      serverNonce,
      'vaultpass-pair-v1',
      32
    );
    return hmacSha256(pairKey, `pair|${clientId}|${code}`);
  }

  async function derivePairingSecrets({ sharedSecret, serverNonce, clientId, code }) {
    const pairingSecret = await hkdfSha256(
      sharedSecret,
      serverNonce,
      `vaultpass-pairing-secret-v1|${code}`,
      32
    );
    const sessionKey = await hkdfSha256(
      sharedSecret,
      serverNonce,
      `vaultpass-session-v1|${clientId}`,
      32
    );
    return { pairingSecret, sessionKey };
  }

  async function verifyPairOkProof({ pairingSecret, clientId, serverNonceB64, serverProofB64 }) {
    const expected = await hmacSha256(
      pairingSecret,
      `pair_ok|${clientId}|${serverNonceB64}`
    );
    return constantTimeEquals(expected, fromBase64(serverProofB64));
  }

  async function buildReconnectAuthProof({
    pairingSecret,
    clientId,
    clientPubKeyB64,
    clientNonceB64,
  }) {
    return hmacSha256(
      pairingSecret,
      `hello|${clientId}|${clientPubKeyB64}|${clientNonceB64}`
    );
  }

  async function verifyHelloOkAndDeriveSession({
    pairingSecret,
    sharedSecret,
    clientId,
    clientNonce,
    serverPubKeyB64,
    serverNonceB64,
    serverProofB64,
  }) {
    const expected = await hmacSha256(
      pairingSecret,
      `hello_ok|${clientId}|${serverPubKeyB64}|${serverNonceB64}`
    );
    if (!constantTimeEquals(expected, fromBase64(serverProofB64))) {
      throw new Error('桌面端握手签名验证失败');
    }
    const serverNonce = fromBase64(serverNonceB64);
    const salt = concatBytes(clientNonce, serverNonce);
    return hkdfSha256(
      sharedSecret,
      salt,
      `vaultpass-session-v2|${clientId}`,
      32
    );
  }

  const exported = {
    x25519,
    generateX25519KeyPair,
    x25519SharedSecret,
    randomBytes,
    toBase64,
    fromBase64,
    concatBytes,
    constantTimeEquals,
    hkdfSha256,
    hmacSha256,
    encryptAesGcm,
    decryptAesGcm,
    buildPairConfirmProof,
    derivePairingSecrets,
    verifyPairOkProof,
    buildReconnectAuthProof,
    verifyHelloOkAndDeriveSession,
  };

  root.VaultPassIpcCrypto = exported;
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = exported;
  }
})(typeof globalThis !== 'undefined' ? globalThis : self);
