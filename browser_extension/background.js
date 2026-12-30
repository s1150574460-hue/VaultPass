(function () {
  'use strict';

  if (typeof importScripts === 'function' && !globalThis.VaultPassIpcCrypto) {
    importScripts('crypto_ipc.js');
  }

  const Crypto = globalThis.VaultPassIpcCrypto;
  const isFirefox = typeof browser !== 'undefined' && !!browser.runtime;
  const api = isFirefox ? browser : chrome;

  const HOST_NAME = 'com.vaultpass.app';
  const STORAGE_KEY = 'vaultpass_ipc_client_v1';
  const HANDSHAKE_TIMEOUT_MS = 15000;
  const PROTOCOL_VERSION = 2;

  let clientConfig = null;
  let port = null;
  let status = 'disconnected';
  let lastError = null;
  let ephemeral = null;
  let clientNonce = null;
  let pairingContext = null;
  let pendingSecrets = null;
  let sessionKey = null;
  let txSeq = 0;
  let rxSeq = 0;
  let connectionEpoch = 0;
  let txQueue = Promise.resolve();
  let rxQueue = Promise.resolve();
  let allowFreshPairForCurrentConnect = true;

  let connectWaiters = [];
  let pairConfirmWaiters = [];
  const pendingRpc = new Map();

  function detectBrowserName() {
    const ua = (typeof navigator !== 'undefined' && navigator.userAgent) || '';
    if (ua.includes('Firefox')) return 'Firefox';
    if (ua.includes('Edg/')) return 'Edge';
    return 'Chrome';
  }

  function storageGet(key) {
    if (isFirefox) {
      return api.storage.local.get(key).then((res) => res || {});
    }
    return new Promise((resolve, reject) => {
      api.storage.local.get(key, (res) => {
        if (api.runtime.lastError) {
          reject(new Error(api.runtime.lastError.message));
        } else {
          resolve(res || {});
        }
      });
    });
  }

  function storageSet(obj) {
    if (isFirefox) {
      return api.storage.local.set(obj);
    }
    return new Promise((resolve, reject) => {
      api.storage.local.set(obj, () => {
        if (api.runtime.lastError) {
          reject(new Error(api.runtime.lastError.message));
        } else {
          resolve();
        }
      });
    });
  }

  function tabsQuery(queryInfo) {
    if (isFirefox) {
      return api.tabs.query(queryInfo);
    }
    return new Promise((resolve, reject) => {
      api.tabs.query(queryInfo, (tabs) => {
        if (api.runtime.lastError) {
          reject(new Error(api.runtime.lastError.message));
        } else {
          resolve(tabs || []);
        }
      });
    });
  }

  function tabsSendMessage(tabId, message, options) {
    if (isFirefox) {
      return options
        ? api.tabs.sendMessage(tabId, message, options)
        : api.tabs.sendMessage(tabId, message);
    }
    return new Promise((resolve, reject) => {
      const cb = (resp) => {
        if (api.runtime.lastError) {
          reject(new Error(api.runtime.lastError.message));
        } else {
          resolve(resp);
        }
      };
      if (options) {
        api.tabs.sendMessage(tabId, message, options, cb);
      } else {
        api.tabs.sendMessage(tabId, message, cb);
      }
    });
  }

  function isSameOrigin(urlA, urlB) {
    try {
      return new URL(urlA).origin === new URL(urlB).origin;
    } catch (_) {
      return false;
    }
  }

  function executeScript(details) {
    if (!api.scripting || typeof api.scripting.executeScript !== 'function') {
      return Promise.reject(new Error('scripting API 不可用'));
    }
    if (isFirefox) {
      return api.scripting.executeScript(details);
    }
    return new Promise((resolve, reject) => {
      api.scripting.executeScript(details, (results) => {
        if (api.runtime.lastError) {
          reject(new Error(api.runtime.lastError.message));
        } else {
          resolve(results || []);
        }
      });
    });
  }

  async function ensureClientConfig() {
    if (clientConfig) return clientConfig;
    const stored = await storageGet(STORAGE_KEY);
    let cfg = stored[STORAGE_KEY];
    if (!cfg || !cfg.clientId) {
      const bytes = Crypto.randomBytes(8);
      const hex = Array.from(bytes)
        .map((b) => b.toString(16).padStart(2, '0'))
        .join('');
      cfg = {
        clientId: `ext-${hex}`,
        pairingSecretB64: null,
      };
      await storageSet({ [STORAGE_KEY]: cfg });
    }
    clientConfig = cfg;
    return cfg;
  }

  async function savePairingSecret(secretBytes) {
    const cfg = await ensureClientConfig();
    cfg.pairingSecretB64 = secretBytes ? Crypto.toBase64(secretBytes) : null;
    clientConfig = cfg;
    await storageSet({ [STORAGE_KEY]: cfg });
  }

  function resolveConnectWaiters(value) {
    const waiters = connectWaiters.splice(0);
    for (const w of waiters) {
      if (w.timer) clearTimeout(w.timer);
      w.resolve(value);
    }
  }

  function rejectConnectWaiters(err) {
    const waiters = connectWaiters.splice(0);
    for (const w of waiters) {
      if (w.timer) clearTimeout(w.timer);
      w.reject(err);
    }
  }

  function resolvePairWaiters(value) {
    const waiters = pairConfirmWaiters.splice(0);
    for (const w of waiters) {
      if (w.timer) clearTimeout(w.timer);
      w.resolve(value);
    }
  }

  function rejectPairWaiters(err) {
    const waiters = pairConfirmWaiters.splice(0);
    for (const w of waiters) {
      if (w.timer) clearTimeout(w.timer);
      w.reject(err);
    }
  }

  function zeroizeBytes(buf) {
    if (buf && typeof buf.fill === 'function') {
      buf.fill(0);
    }
  }

  function addConnectWaiter() {
    const expectedEpoch = connectionEpoch;
    return new Promise((resolve, reject) => {
      const waiter = {
        resolve,
        reject,
        timer: null,
        epoch: expectedEpoch,
      };
      waiter.timer = setTimeout(() => {
        const idx = connectWaiters.indexOf(waiter);
        if (idx >= 0) {
          connectWaiters.splice(idx, 1);
        }
        const msg = '连接 VaultPass 桌面端超时';
        if (connectionEpoch === expectedEpoch && status === 'connecting') {
          resetConnectionState('error', msg);
          rejectConnectWaiters(new Error(msg));
        }
        reject(new Error(msg));
      }, HANDSHAKE_TIMEOUT_MS);
      connectWaiters.push(waiter);
    });
  }

  function addPairWaiter() {
    const expectedEpoch = connectionEpoch;
    return new Promise((resolve, reject) => {
      const waiter = {
        resolve,
        reject,
        timer: null,
        epoch: expectedEpoch,
      };
      waiter.timer = setTimeout(() => {
        const idx = pairConfirmWaiters.indexOf(waiter);
        if (idx >= 0) {
          pairConfirmWaiters.splice(idx, 1);
        }
        const msg = '配对确认超时';
        if (connectionEpoch === expectedEpoch && status === 'verifying_pair') {
          if (pendingSecrets) {
            zeroizeBytes(pendingSecrets.pairingSecret);
            zeroizeBytes(pendingSecrets.sessionKey);
          }
          pendingSecrets = null;
          status = pairingContext ? 'pairing_required' : 'error';
          lastError = msg;
        }
        reject(new Error(msg));
      }, HANDSHAKE_TIMEOUT_MS);
      pairConfirmWaiters.push(waiter);
    });
  }

  function rejectAllRpc(message) {
    for (const [, entry] of pendingRpc.entries()) {
      clearTimeout(entry.timer);
      entry.reject(new Error(message));
    }
    pendingRpc.clear();
  }

  function resetConnectionState(nextStatus = 'disconnected', errMsg = null) {
    connectionEpoch++;
    if (port) {
      const oldPort = port;
      port = null;
      try {
        oldPort.disconnect();
      } catch (_) {}
    }
    if (ephemeral && ephemeral.privateKey) zeroizeBytes(ephemeral.privateKey);
    if (clientNonce) zeroizeBytes(clientNonce);
    if (pairingContext && pairingContext.sharedSecret) {
      zeroizeBytes(pairingContext.sharedSecret);
    }
    if (pendingSecrets) {
      zeroizeBytes(pendingSecrets.pairingSecret);
      zeroizeBytes(pendingSecrets.sessionKey);
    }
    if (sessionKey) zeroizeBytes(sessionKey);
    status = nextStatus;
    lastError = errMsg;
    ephemeral = null;
    clientNonce = null;
    pairingContext = null;
    pendingSecrets = null;
    sessionKey = null;
    txSeq = 0;
    rxSeq = 0;
    txQueue = Promise.resolve();
    rxQueue = Promise.resolve();
    rejectAllRpc(errMsg || '与桌面端连接已断开');
    if (nextStatus === 'disconnected' || nextStatus === 'error') {
      rejectConnectWaiters(new Error(errMsg || '与桌面端连接已断开'));
      rejectPairWaiters(new Error(errMsg || '与桌面端连接已断开'));
    }
  }

  async function sendHello({ forceFreshPair = false } = {}) {
    const epoch = connectionEpoch;
    const currentPort = port;
    const cfg = await ensureClientConfig();
    if (!currentPort || port !== currentPort || connectionEpoch !== epoch) {
      return;
    }
    ephemeral = Crypto.generateX25519KeyPair();
    const pubB64 = Crypto.toBase64(ephemeral.publicKey);
    const origin = api.runtime.getURL('').replace(/\/$/, '');
    const clientName = `VaultPass ${detectBrowserName()} 扩展`;

    const hello = {
      type: 'hello',
      clientId: cfg.clientId,
      clientName,
      origin,
      clientPubKey: pubB64,
    };

    if (!forceFreshPair && cfg.pairingSecretB64) {
      clientNonce = Crypto.randomBytes(16);
      const clientNonceB64 = Crypto.toBase64(clientNonce);
      const secretBytes = Crypto.fromBase64(cfg.pairingSecretB64);
      let authProof;
      try {
        authProof = await Crypto.buildReconnectAuthProof({
          pairingSecret: secretBytes,
          clientId: cfg.clientId,
          clientPubKeyB64: pubB64,
          clientNonceB64,
        });
      } finally {
        zeroizeBytes(secretBytes);
      }
      if (port !== currentPort || connectionEpoch !== epoch) {
        return;
      }
      hello.clientNonce = clientNonceB64;
      hello.authProof = Crypto.toBase64(authProof);
    } else {
      clientNonce = null;
    }

    currentPort.postMessage(hello);
  }

  async function ensureConnected({ allowFreshPair = true } = {}) {
    if (status === 'connected' && port && sessionKey) {
      return getPublicStatus();
    }
    if (status === 'pairing_required' && port && pairingContext) {
      return getPublicStatus();
    }
    if (status === 'verifying_pair' && port && pairingContext) {
      return getPublicStatus();
    }
    if (!allowFreshPair) {
      const cfg = await ensureClientConfig();
      if (!cfg.pairingSecretB64) {
        throw new Error('扩展尚未配对，已跳过后台连接');
      }
    }
    allowFreshPairForCurrentConnect = allowFreshPair;

    const connectPromise = addConnectWaiter();

    if (!port || status === 'disconnected' || status === 'error') {
      resetConnectionState('connecting', null);
      let currentPort = null;
      try {
        currentPort = api.runtime.connectNative(HOST_NAME);
        port = currentPort;
      } catch (err) {
        const msg =
          (err && err.message) ||
          '无法连接 VaultPass Native Messaging Host，请先在桌面端注册扩展';
        resetConnectionState('error', msg);
        rejectConnectWaiters(new Error(msg));
        return connectPromise;
      }

      currentPort.onMessage.addListener((msg) => {
        rxQueue = rxQueue
          .then(() => {
            if (port !== currentPort) return;
            return handleNativeMessage(msg);
          })
          .catch((err) => {
            if (port !== currentPort) return;
            const errMsg = (err && err.message) || String(err);
            resetConnectionState('error', errMsg);
            rejectConnectWaiters(new Error(errMsg));
            rejectPairWaiters(new Error(errMsg));
          });
      });

      currentPort.onDisconnect.addListener(() => {
        if (port !== currentPort) return;
        const runtimeErr =
          (currentPort.error && currentPort.error.message) ||
          (api.runtime.lastError && api.runtime.lastError.message) ||
          'VaultPass 桌面端尚未运行或连接已关闭';
        const prevStatus = status;
        connectionEpoch++;
        if (ephemeral && ephemeral.privateKey) zeroizeBytes(ephemeral.privateKey);
        if (clientNonce) zeroizeBytes(clientNonce);
        if (pairingContext && pairingContext.sharedSecret) {
          zeroizeBytes(pairingContext.sharedSecret);
        }
        if (pendingSecrets) {
          zeroizeBytes(pendingSecrets.pairingSecret);
          zeroizeBytes(pendingSecrets.sessionKey);
        }
        if (sessionKey) zeroizeBytes(sessionKey);
        port = null;
        ephemeral = null;
        clientNonce = null;
        sessionKey = null;
        pairingContext = null;
        pendingSecrets = null;
        status = prevStatus === 'error' ? 'error' : 'disconnected';
        if (!lastError) {
          lastError = runtimeErr;
        }
        rejectAllRpc(lastError);
        rejectConnectWaiters(new Error(lastError));
        rejectPairWaiters(new Error(lastError));
      });

      sendHello().catch((err) => {
        if (port !== currentPort) return;
        const msg = err.message || String(err);
        resetConnectionState('error', msg);
        rejectConnectWaiters(new Error(msg));
      });
    }

    return connectPromise;
  }

  async function handleNativeMessage(msg) {
    if (!msg || typeof msg !== 'object') return;
    const cfg = await ensureClientConfig();

    switch (msg.type) {
      case 'pair_required': {
        if (!ephemeral) {
          throw new Error('缺少本地临时密钥对');
        }
        const serverPub = Crypto.fromBase64(msg.serverPubKey);
        const serverNonce = Crypto.fromBase64(msg.serverNonce);
        const sharedSecret = Crypto.x25519SharedSecret(
          ephemeral.privateKey,
          serverPub
        );
        pairingContext = {
          serverPubKeyB64: msg.serverPubKey,
          serverNonceB64: msg.serverNonce,
          serverNonce,
          sharedSecret,
        };
        status = 'pairing_required';
        lastError = null;
        resolveConnectWaiters(getPublicStatus());
        return;
      }

      case 'pair_ok': {
        if (!pendingSecrets || !pairingContext) {
          throw new Error('未找到待确认的配对状态');
        }
        const ok = await Crypto.verifyPairOkProof({
          pairingSecret: pendingSecrets.pairingSecret,
          clientId: cfg.clientId,
          serverNonceB64: pairingContext.serverNonceB64,
          serverProofB64: msg.serverProof,
        });
        if (!ok) {
          throw new Error('桌面端配对响应校验失败');
        }
        await savePairingSecret(pendingSecrets.pairingSecret);
        sessionKey = pendingSecrets.sessionKey;
        pendingSecrets = null;
        pairingContext = null;
        ephemeral = null;
        txSeq = 0;
        rxSeq = 0;
        status = 'connected';
        lastError = null;
        resolvePairWaiters(getPublicStatus());
        resolveConnectWaiters(getPublicStatus());
        return;
      }

      case 'hello_ok': {
        if (!ephemeral || !clientNonce || !cfg.pairingSecretB64) {
          throw new Error('重连握手状态缺失');
        }
        const serverPub = Crypto.fromBase64(msg.serverPubKey);
        const sharedSecret = Crypto.x25519SharedSecret(
          ephemeral.privateKey,
          serverPub
        );
        sessionKey = await Crypto.verifyHelloOkAndDeriveSession({
          pairingSecret: Crypto.fromBase64(cfg.pairingSecretB64),
          sharedSecret,
          clientId: cfg.clientId,
          clientNonce,
          serverPubKeyB64: msg.serverPubKey,
          serverNonceB64: msg.serverNonce,
          serverProofB64: msg.serverProof,
        });
        ephemeral = null;
        clientNonce = null;
        txSeq = 0;
        rxSeq = 0;
        status = 'connected';
        lastError = null;
        resolveConnectWaiters(getPublicStatus());
        return;
      }

      case 'enc': {
        if (!sessionKey) {
          throw new Error('收到加密响应但会话密钥未建立');
        }
        const nextSeq = rxSeq + 1;
        const reply = await Crypto.decryptAesGcm({
          sessionKey,
          clientId: cfg.clientId,
          direction: 's2c',
          expectedSeq: nextSeq,
          envelope: msg,
        });
        rxSeq = nextSeq;
        const waiter = pendingRpc.get(reply.id);
        if (waiter) {
          pendingRpc.delete(reply.id);
          clearTimeout(waiter.timer);
          if (reply.ok) {
            waiter.resolve(reply.data || {});
          } else {
            const err = new Error(reply.error || '桌面端请求失败');
            err.code = reply.code || 'RPC_ERROR';
            if (reply.data && typeof reply.data === 'object') {
              err.data = reply.data;
            }
            waiter.reject(err);
          }
        }
        return;
      }

      case 'error': {
        const code = msg.code || 'IPC_ERROR';
        const message = msg.message || '桌面端返回错误';
        lastError = message;

        if (code === 'NOT_PAIRED') {
          await savePairingSecret(null);
          if (port && allowFreshPairForCurrentConnect) {
            status = 'connecting';
            await sendHello({ forceFreshPair: true });
          } else {
            resetConnectionState('error', message);
            rejectConnectWaiters(new Error(message));
          }
          return;
        }

        if (code === 'PAIR_BAD_CODE' || code === 'PAIR_CODE_INVALID') {
          pendingSecrets = null;
          status = 'pairing_required';
          rejectPairWaiters(new Error(message));
          return;
        }

        if (
          code === 'PAIR_LOCKED' ||
          code === 'PAIR_MAX_ATTEMPTS' ||
          code === 'PAIR_EXPIRED' ||
          code === 'PAIR_REJECTED'
        ) {
          resetConnectionState('error', message);
          rejectPairWaiters(new Error(message));
          rejectConnectWaiters(new Error(message));
          return;
        }

        resetConnectionState('error', message);
        rejectPairWaiters(new Error(message));
        rejectConnectWaiters(new Error(message));
        return;
      }

      default:
        return;
    }
  }

  async function confirmPairingCode(code) {
    if (status === 'verifying_pair') {
      throw new Error('正在校验配对码，请勿重复提交');
    }
    const clean = String(code || '').trim();
    if (!/^\d{6}$/.test(clean)) {
      throw new Error('请输入 6 位数字配对码');
    }
    if (!port || !pairingContext) {
      throw new Error('当前没有待确认的配对请求，请先点击连接');
    }
    const epoch = connectionEpoch;
    const currentPort = port;
    const ctx = pairingContext;
    status = 'verifying_pair';
    lastError = null;
    const cfg = await ensureClientConfig();
    if (port !== currentPort || connectionEpoch !== epoch || pairingContext !== ctx) {
      throw new Error('配对会话已变更，请重试');
    }
    const proof = await Crypto.buildPairConfirmProof({
      sharedSecret: ctx.sharedSecret,
      serverNonce: ctx.serverNonce,
      clientId: cfg.clientId,
      code: clean,
    });
    const secrets = await Crypto.derivePairingSecrets({
      sharedSecret: ctx.sharedSecret,
      serverNonce: ctx.serverNonce,
      clientId: cfg.clientId,
      code: clean,
    });
    if (port !== currentPort || connectionEpoch !== epoch || pairingContext !== ctx) {
      zeroizeBytes(secrets.pairingSecret);
      zeroizeBytes(secrets.sessionKey);
      throw new Error('配对会话已变更，请重试');
    }
    pendingSecrets = secrets;

    const waitPromise = addPairWaiter();

    try {
      currentPort.postMessage({
        type: 'pair_confirm',
        clientId: cfg.clientId,
        proof: Crypto.toBase64(proof),
      });
    } catch (err) {
      const errObj = err instanceof Error ? err : new Error(String(err));
      if (pendingSecrets) {
        zeroizeBytes(pendingSecrets.pairingSecret);
        zeroizeBytes(pendingSecrets.sessionKey);
      }
      pendingSecrets = null;
      status = pairingContext ? 'pairing_required' : 'error';
      lastError = errObj.message;
      rejectPairWaiters(errObj);
    }

    return waitPromise;
  }

  async function sendRpc(
    cmd,
    params = {},
    { timeoutMs = 15000, allowFreshPair = true } = {}
  ) {
    await ensureConnected({ allowFreshPair });
    if (status !== 'connected' || !sessionKey || !port) {
      throw new Error(
        status === 'pairing_required'
          ? '请先完成 6 位配对码验证'
          : lastError || '尚未连接到 VaultPass 桌面端'
      );
    }

    const epoch = connectionEpoch;
    const currentPort = port;
    const activeKey = sessionKey;
    const cfg = await ensureClientConfig();
    if (port !== currentPort || connectionEpoch !== epoch || sessionKey !== activeKey) {
      throw new Error('会话已断开');
    }
    const idBytes = Crypto.randomBytes(6);
    const id = Array.from(idBytes)
      .map((b) => b.toString(16).padStart(2, '0'))
      .join('');

    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        pendingRpc.delete(id);
        reject(new Error('桌面端响应超时'));
      }, timeoutMs);

      pendingRpc.set(id, { resolve, reject, timer });

      txQueue = txQueue
        .then(async () => {
          if (
            !sessionKey ||
            !port ||
            port !== currentPort ||
            connectionEpoch !== epoch ||
            sessionKey !== activeKey
          ) {
            throw new Error('会话已断开');
          }
          const nextSeq = txSeq + 1;
          let envelope;
          try {
            envelope = await Crypto.encryptAesGcm({
              sessionKey: activeKey,
              clientId: cfg.clientId,
              direction: 'c2s',
              seq: nextSeq,
              payload: { id, cmd, params },
            });
          } finally {
            if (params && typeof params.password === 'string') {
              params.password = '';
            }
          }
          if (
            port !== currentPort ||
            connectionEpoch !== epoch ||
            sessionKey !== activeKey
          ) {
            throw new Error('会话已断开');
          }
          txSeq = nextSeq;
          currentPort.postMessage(envelope);
        })
        .catch((err) => {
          const waiter = pendingRpc.get(id);
          if (waiter) {
            pendingRpc.delete(id);
            clearTimeout(waiter.timer);
            waiter.reject(err);
          }
        });
    });
  }

  function getPublicStatus() {
    return {
      status,
      lastError,
      paired: !!(clientConfig && clientConfig.pairingSecretB64),
      clientId: clientConfig ? clientConfig.clientId : null,
      protocolVersion: PROTOCOL_VERSION,
    };
  }

  let pendingActiveTabPromise = null;

  async function getActiveTab() {
    if (!pendingActiveTabPromise) {
      pendingActiveTabPromise = tabsQuery({ active: true, currentWindow: true })
        .then((tabs) => (tabs && tabs.length > 0 ? tabs[0] : null))
        .finally(() => {
          pendingActiveTabPromise = null;
        });
    }
    return pendingActiveTabPromise;
  }

  async function handleExtensionMessage(message) {
    if (!message || typeof message !== 'object') {
      return { ok: false, error: '无效请求' };
    }

    switch (message.type) {
      case 'GET_STATUS': {
        await ensureClientConfig();
        try {
          await ensureConnected();
        } catch (_) {
          // Offline / handshake errors are recorded in status & lastError.
        }
        if (status === 'connected') {
          try {
            const rpcStatus = await sendRpc('status', {});
            return { ok: true, ...getPublicStatus(), vault: rpcStatus };
          } catch (err) {
            return {
              ok: false,
              error: (err && err.message) || '查询桌面端状态失败',
              ...getPublicStatus(),
            };
          }
        }
        return { ok: true, ...getPublicStatus() };
      }

      case 'RECONNECT': {
        resetConnectionState('disconnected', null);
        await ensureConnected();
        if (status === 'connected') {
          const rpcStatus = await sendRpc('status', {});
          return { ok: true, ...getPublicStatus(), vault: rpcStatus };
        }
        return { ok: true, ...getPublicStatus() };
      }

      case 'CONFIRM_PAIRING': {
        await confirmPairingCode(message.code);
        const rpcStatus = await sendRpc('status', {});
        return { ok: true, ...getPublicStatus(), vault: rpcStatus };
      }

      case 'UNPAIR': {
        await savePairingSecret(null);
        resetConnectionState('disconnected', null);
        return { ok: true, ...getPublicStatus() };
      }

      case 'UNLOCK_VAULT': {
        const mode = message.mode === 'pin' ? 'pin' : 'password';
        const password =
          typeof message.password === 'string' ? message.password : '';
        const params = { password, mode };
        if (typeof message.vaultId === 'string' && message.vaultId.trim()) {
          params.vaultId = message.vaultId.trim();
        }
        let targetUrl =
          typeof message.url === 'string' && /^https?:\/\//i.test(message.url)
            ? message.url
            : '';
        let data;
        try {
          data = await sendRpc('unlock_vault', params, {
            timeoutMs: 30000,
          });
        } finally {
          params.password = '';
        }
        const rpcStatus = await sendRpc('status', {});
        let credentials = null;
        if (rpcStatus && rpcStatus.unlocked) {
          if (!targetUrl) {
            try {
              const tab = await getActiveTab();
              targetUrl = tab && typeof tab.url === 'string' ? tab.url : '';
            } catch (_) {
              targetUrl = '';
            }
          }
          if (targetUrl) {
            try {
              credentials = await sendRpc('query_credentials', {
                url: targetUrl,
              });
            } catch (_) {
              credentials = null;
            }
          }
        }
        return {
          ok: true,
          ...getPublicStatus(),
          vault: rpcStatus,
          data,
          ...(credentials ? { credentials, url: targetUrl } : {}),
        };
      }

      case 'QUERY_CREDENTIALS': {
        let url = message.url;
        if (!url) {
          const tab = await getActiveTab();
          url = tab ? tab.url : '';
        }
        if (!/^https?:\/\//i.test(url || '')) {
          return { ok: true, url: url || '', data: { unlocked: true, items: [] } };
        }
        const data = await sendRpc('query_credentials', { url });
        return { ok: true, url, data };
      }

      case 'GET_CREDENTIAL': {
        let targetUrl = message.url;
        if (!targetUrl) {
          const tab = await getActiveTab();
          targetUrl = tab ? tab.url : '';
        }
        if (!/^https?:\/\//i.test(targetUrl || '')) {
          throw new Error('当前页面不支持读取凭据（仅支持 http/https 网页）');
        }
        const data = await sendRpc('get_credential', {
          itemId: message.itemId,
          url: targetUrl,
        });
        return { ok: true, data };
      }

      case 'FILL_ACTIVE_TAB': {
        const tab = await getActiveTab();
        if (!tab || !tab.id) {
          throw new Error('未找到可填充的活动标签页');
        }
        const tabUrl = tab.url || '';
        if (!/^https?:\/\//i.test(tabUrl)) {
          throw new Error('当前页面不支持自动填充（仅支持 http/https 网页）');
        }

        let cachedTabCred = null;
        const getTabCred = async () => {
          if (!cachedTabCred) {
            cachedTabCred = await sendRpc('get_credential', {
              itemId: message.itemId,
              url: tabUrl,
            });
          }
          return cachedTabCred;
        };
        const buildFillPayload = (cred, expectedOrigin) => ({
          type: 'VAULTPASS_FILL_CREDENTIALS',
          expectedOrigin: expectedOrigin || '',
          username: cred.username || '',
          email: cred.email || '',
          phone: cred.phone || '',
          accountName: cred.accountName || '',
          password: cred.password || '',
        });

        let injectError = null;
        let execError = null;
        if (api.scripting && typeof api.scripting.executeScript === 'function') {
          let allFrames = true;
          const runProbe = async () => {
            try {
              return await executeScript({
                target: { tabId: tab.id, allFrames },
                func: () =>
                  typeof globalThis.__vaultPassProbeLoginInputs === 'function'
                    ? globalThis.__vaultPassProbeLoginInputs()
                    : { ok: false, missing: true, url: window.location.href },
              });
            } catch (err) {
              if (allFrames) {
                allFrames = false;
                try {
                  return await executeScript({
                    target: { tabId: tab.id, allFrames: false },
                    func: () =>
                      typeof globalThis.__vaultPassProbeLoginInputs ===
                      'function'
                        ? globalThis.__vaultPassProbeLoginInputs()
                        : { ok: false, missing: true, url: window.location.href },
                  });
                } catch (topErr) {
                  execError = (topErr && topErr.message) || String(topErr);
                  return [];
                }
              }
              execError = (err && err.message) || String(err);
              return [];
            }
          };

          let probeResults = await runProbe();
          const needsInject =
            !probeResults ||
            probeResults.length === 0 ||
            probeResults.some(
              (item) => !item || !item.result || item.result.missing === true
            );

          if (needsInject) {
            try {
              await executeScript({
                target: { tabId: tab.id, allFrames },
                files: ['content.js'],
              });
            } catch (_) {
              allFrames = false;
              try {
                await executeScript({
                  target: { tabId: tab.id, allFrames: false },
                  files: ['content.js'],
                });
              } catch (topErr) {
                injectError = (topErr && topErr.message) || String(topErr);
              }
            }
            if (!injectError) {
              probeResults = await runProbe();
            }
          }

          const candidates = (probeResults || [])
            .filter(
              (item) =>
                item &&
                typeof item.frameId === 'number' &&
                item.result &&
                item.result.ok
            )
            .sort((a, b) => {
              const score = (r) =>
                r.hasPassword && r.hasAccount ? 3 : r.hasPassword ? 2 : 1;
              const diff = score(b.result) - score(a.result);
              if (diff !== 0) return diff;
              const aSame =
                a.frameId === 0 || isSameOrigin(a.result.url, tabUrl);
              const bSame =
                b.frameId === 0 || isSameOrigin(b.result.url, tabUrl);
              if (aSame !== bSame) return aSame ? -1 : 1;
              return a.frameId - b.frameId;
            });

          let unauthorizedOnly = false;
          let frameError = null;
          for (const candidate of candidates) {
            const frameId = candidate.frameId;
            const frameUrl = (candidate.result && candidate.result.url) || '';
            let frameCred = null;
            let expectedOrigin = '';
            if (/^https?:\/\//i.test(frameUrl)) {
              try {
                expectedOrigin = new URL(frameUrl).origin;
              } catch (_) {
                expectedOrigin = '';
              }
            }
            if (frameUrl && /^https?:\/\//i.test(frameUrl) && isSameOrigin(frameUrl, tabUrl)) {
              frameCred = await getTabCred();
            } else if (/^https?:\/\//i.test(frameUrl)) {
              try {
                frameCred = await sendRpc('get_credential', {
                  itemId: message.itemId,
                  url: frameUrl,
                });
              } catch (err) {
                const code = (err && err.code) || '';
                if (code === 'DOMAIN_MISMATCH' || code === 'MISSING_URL') {
                  unauthorizedOnly = true;
                  frameCred = null;
                } else {
                  throw err;
                }
              }
            } else {
              unauthorizedOnly = true;
            }
            if (!frameCred || !expectedOrigin) continue;

            let fillResults;
            try {
              fillResults = await executeScript({
                target: { tabId: tab.id, frameIds: [frameId] },
                func: (creds) =>
                  typeof globalThis.__vaultPassFillCredentials === 'function'
                    ? globalThis.__vaultPassFillCredentials(creds)
                    : { ok: false, missing: true, filled: 0 },
                args: [buildFillPayload(frameCred, expectedOrigin)],
              });
            } catch (err) {
              frameError = (err && err.message) || String(err);
              continue;
            }
            const res =
              fillResults && fillResults[0] && fillResults[0].result;
            if (res && res.ok && (res.filled || 0) > 0) {
              return {
                ok: true,
                filled: res.filled || 0,
                hadPasswordField: !!res.hadPasswordField,
                totp: frameCred.totp || '',
              };
            }
            if (!frameError && res && res.error) {
              frameError = res.error;
            }
          }

          if (probeResults && probeResults.length > 0) {
            if (unauthorizedOnly) {
              throw new Error(
                '当前页面输入框所属域名未获得该凭据授权，已阻止跨源填充'
              );
            }
            throw new Error(
              frameError || '未在当前页面找到可见的账号、邮箱、手机号或密码输入框'
            );
          }
        }

        const cred = await getTabCred();
        let tabOrigin = '';
        try {
          tabOrigin = new URL(tabUrl).origin;
        } catch (_) {
          tabOrigin = '';
        }
        const fillPayload = buildFillPayload(cred, tabOrigin);
        let fillResp;
        try {
          fillResp = await tabsSendMessage(tab.id, fillPayload, { frameId: 0 });
        } catch (err) {
          const rawMsg = (err && err.message) || '';
          if (rawMsg.includes('Receiving end does not exist')) {
            if (execError || injectError) {
              throw new Error(
                `页面脚本注入或执行失败：${execError || injectError}`
              );
            }
            throw new Error(
              '页面脚本未就绪，请先刷新一次当前网页标签页后再点击填充'
            );
          }
          throw err;
        }
        if (!fillResp || !fillResp.ok) {
          throw new Error(
            (fillResp && fillResp.error) || '当前页面未检测到登录输入框'
          );
        }
        return {
          ok: true,
          filled: fillResp.filled,
          hadPasswordField: !!fillResp.hadPasswordField,
          totp: cred.totp || '',
        };
      }

      case 'GENERATE_PASSWORD': {
        const data = await sendRpc('generate_password', {
          length: message.length || 20,
          includeSymbols: message.includeSymbols !== false,
        });
        return { ok: true, data };
      }

      case 'SAVE_CREDENTIAL': {
        const cfg = await ensureClientConfig();
        if (!cfg.pairingSecretB64) {
          return { ok: false, skipped: true };
        }
        const data = await sendRpc(
          'save_credential',
          {
            url: message.url || '',
            title: message.title || '',
            username: message.username || '',
            password: message.password || '',
          },
          { allowFreshPair: false }
        );
        return { ok: true, data };
      }

      default: {
        const actionType =
          typeof message.type === 'string' && message.type.trim()
            ? message.type.trim().slice(0, 64)
            : 'unknown';
        return {
          ok: false,
          code: 'UNKNOWN_ACTION',
          error: `未知操作: ${actionType}`,
          ...getPublicStatus(),
        };
      }
    }
  }

  api.runtime.onMessage.addListener((message, sender, sendResponse) => {
    if (api.runtime.id && (!sender || sender.id !== api.runtime.id)) {
      const rejected = Promise.resolve({
        ok: false,
        code: 'UNAUTHORIZED_SENDER',
        error: '未授权的扩展调用来源',
      });
      if (isFirefox) return rejected;
      rejected.then((res) => sendResponse(res));
      return true;
    }

    if (sender && sender.tab) {
      if (!message || message.type !== 'SAVE_CREDENTIAL') {
        const rejected = Promise.resolve({
          ok: false,
          code: 'UNAUTHORIZED_SENDER',
          error: '未授权的调用来源',
        });
        if (isFirefox) return rejected;
        rejected.then((res) => sendResponse(res));
        return true;
      }
      const frameUrl = sender.url || sender.tab.url || '';
      if (!/^https?:\/\//i.test(frameUrl)) {
        const rejected = Promise.resolve({
          ok: false,
          code: 'INVALID_URL',
          error: '仅支持保存 http/https 网页凭据',
        });
        if (isFirefox) return rejected;
        rejected.then((res) => sendResponse(res));
        return true;
      }
      message = {
        ...message,
        url: frameUrl,
      };
    }

    const promise = handleExtensionMessage(message).catch((err) => ({
      ok: false,
      code: err.code || 'ERROR',
      error: err.message || String(err),
      ...(err.data && typeof err.data === 'object' ? { data: err.data } : {}),
      ...getPublicStatus(),
    }));
    if (isFirefox) {
      return promise;
    }
    promise.then((res) => sendResponse(res));
    return true;
  });
})();
