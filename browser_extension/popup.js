(function () {
  'use strict';

  const isFirefox = typeof browser !== 'undefined' && !!browser.runtime;
  const api = isFirefox ? browser : chrome;
  const EXPECTED_PROTOCOL_VERSION = 2;

  const siteHostEl = document.getElementById('siteHost');
  const statusBadgeEl = document.getElementById('statusBadge');
  const bannerEl = document.getElementById('banner');
  const pairSectionEl = document.getElementById('pairSection');
  const pairCodeInputEl = document.getElementById('pairCodeInput');
  const pairSubmitBtnEl = document.getElementById('pairSubmitBtn');
  const unlockSectionEl = document.getElementById('unlockSection');
  const unlockModeToggleBtnEl = document.getElementById('unlockModeToggleBtn');
  const unlockDescEl = document.getElementById('unlockDesc');
  const unlockVaultRowEl = document.getElementById('unlockVaultRow');
  const unlockVaultSelectEl = document.getElementById('unlockVaultSelect');
  const unlockFormEl = document.getElementById('unlockForm');
  const unlockPasswordInputEl = document.getElementById('unlockPasswordInput');
  const unlockTogglePwdBtnEl = document.getElementById('unlockTogglePwdBtn');
  const unlockEyeOpenIconEl = document.getElementById('unlockEyeOpenIcon');
  const unlockEyeClosedIconEl = document.getElementById('unlockEyeClosedIcon');
  const unlockSubmitBtnEl = document.getElementById('unlockSubmitBtn');
  const credentialsSectionEl = document.getElementById('credentialsSection');
  const credentialsListEl = document.getElementById('credentialsList');
  const generatorSectionEl = document.getElementById('generatorSection');
  const generateBtnEl = document.getElementById('generateBtn');
  const generatedPwdBoxEl = document.getElementById('generatedPwdBox');
  const generatedPwdTextEl = document.getElementById('generatedPwdText');
  const refreshBtnEl = document.getElementById('refreshBtn');
  const reconnectBtnEl = document.getElementById('reconnectBtn');
  const unpairBtnEl = document.getElementById('unpairBtn');

  let totpEntries = [];
  let totpTimerId = null;
  let isAutoRefreshingTotp = false;
  let lastAutoRefreshAt = 0;
  let renderGeneration = 0;
  let refreshRequestId = 0;
  let activeTabUrl = '';
  let activeTabPromise = null;
  let unlockVaults = [];
  let unlockMode = 'password';
  let isUnlocking = false;
  let unlockPasswordVisible = false;
  let cooldownTimerId = null;
  let cooldownUntilMs = 0;
  let topLevelUnlockCooldownUntilMs = 0;
  let isBackgroundStale = false;

  function clearCooldownTimer() {
    if (cooldownTimerId !== null) {
      clearInterval(cooldownTimerId);
      cooldownTimerId = null;
    }
    cooldownUntilMs = 0;
    if (!isUnlocking) {
      unlockSubmitBtnEl.disabled = false;
      unlockSubmitBtnEl.textContent = '解锁';
    }
  }

  function updateCooldownTick() {
    const remMs = cooldownUntilMs - Date.now();
    if (remMs <= 0) {
      clearCooldownTimer();
      const selected = getSelectedUnlockVault();
      if (selected) selected.cooldownUntilMs = 0;
      clearOrRestoreStaleBanner();
      return;
    }
    const sec = Math.ceil(remMs / 1000);
    unlockSubmitBtnEl.disabled = true;
    unlockSubmitBtnEl.textContent = `剩余 ${sec}s`;
    showBanner('warn', `密码错误次数过多，请 ${sec} 秒后再试`);
  }

  function startUnlockCooldown(seconds) {
    const sec = Math.ceil(Number(seconds) || 0);
    if (sec <= 0) {
      clearCooldownTimer();
      return;
    }
    clearCooldownTimer();
    cooldownUntilMs = Date.now() + sec * 1000;
    updateCooldownTick();
    cooldownTimerId = setInterval(updateCooldownTick, 1000);
  }

  function syncActiveVaultCooldownUi() {
    if (unlockMode === 'pin') {
      if (cooldownTimerId !== null) {
        clearCooldownTimer();
      }
      return;
    }
    const selected = getSelectedUnlockVault();
    const until = selected
      ? selected.cooldownUntilMs > Date.now()
        ? selected.cooldownUntilMs
        : 0
      : topLevelUnlockCooldownUntilMs > Date.now()
        ? topLevelUnlockCooldownUntilMs
        : 0;
    if (until > Date.now()) {
      startUnlockCooldown(Math.ceil((until - Date.now()) / 1000));
    } else if (cooldownTimerId !== null) {
      clearCooldownTimer();
    }
  }

  function setUnlockPasswordVisible(visible) {
    unlockPasswordVisible = !!visible;
    unlockPasswordInputEl.type = unlockPasswordVisible ? 'text' : 'password';
    unlockEyeOpenIconEl.classList.toggle('hidden', unlockPasswordVisible);
    unlockEyeClosedIconEl.classList.toggle('hidden', !unlockPasswordVisible);
    const label = unlockPasswordVisible ? '隐藏密码' : '显示密码';
    unlockTogglePwdBtnEl.title = label;
    unlockTogglePwdBtnEl.setAttribute('aria-label', label);
    unlockTogglePwdBtnEl.setAttribute(
      'aria-pressed',
      unlockPasswordVisible ? 'true' : 'false'
    );
  }

  function clearUnlockInput() {
    unlockPasswordInputEl.value = '';
    setUnlockPasswordVisible(false);
  }

  function getSelectedUnlockVault() {
    const selectedId = unlockVaultSelectEl.value;
    if (selectedId) {
      const found = unlockVaults.find((v) => v.id === selectedId);
      if (found) return found;
    }
    return unlockVaults.length > 0 ? unlockVaults[0] : null;
  }

  function updateUnlockFormUi() {
    const vault = getSelectedUnlockVault();
    const canPin = !!(vault && vault.canUsePin);
    if (!canPin && unlockMode === 'pin') {
      unlockMode = 'password';
    }
    unlockModeToggleBtnEl.classList.toggle('hidden', !canPin);
    if (unlockMode === 'pin') {
      unlockModeToggleBtnEl.textContent = '改用主密码';
      unlockDescEl.textContent =
        'VaultPass 桌面端当前已锁定，输入快捷 PIN 即可直接解锁：';
      unlockPasswordInputEl.placeholder = '请输入快捷 PIN';
      unlockPasswordInputEl.inputMode = 'numeric';
    } else {
      unlockModeToggleBtnEl.textContent = '改用快捷 PIN';
      unlockDescEl.textContent =
        'VaultPass 桌面端当前已锁定，输入主密码即可直接解锁：';
      unlockPasswordInputEl.placeholder = '请输入主密码';
      unlockPasswordInputEl.inputMode = 'text';
    }
  }

  function renderUnlockSection(vaultStatus) {
    const now = Date.now();
    unlockVaults = Array.isArray(vaultStatus && vaultStatus.vaults)
      ? vaultStatus.vaults.map((v) => ({
          id: v.id || '',
          name: v.name || '未命名保险库',
          unlocked: !!v.unlocked,
          canUsePin: !!v.canUsePin,
          cooldownUntilMs:
            typeof v.unlockCooldownSeconds === 'number' &&
            v.unlockCooldownSeconds > 0
              ? now + v.unlockCooldownSeconds * 1000
              : 0,
        }))
      : [];
    topLevelUnlockCooldownUntilMs =
      vaultStatus &&
      typeof vaultStatus.unlockCooldownSeconds === 'number' &&
      vaultStatus.unlockCooldownSeconds > 0
        ? now + vaultStatus.unlockCooldownSeconds * 1000
        : 0;
    unlockVaultSelectEl.innerHTML = '';
    for (const v of unlockVaults) {
      const opt = document.createElement('option');
      opt.value = v.id;
      opt.textContent = v.name;
      unlockVaultSelectEl.appendChild(opt);
    }
    const preferredId =
      vaultStatus && typeof vaultStatus.selectedVaultId === 'string'
        ? vaultStatus.selectedVaultId
        : '';
    if (preferredId && unlockVaults.some((v) => v.id === preferredId)) {
      unlockVaultSelectEl.value = preferredId;
    } else if (unlockVaults.length > 0) {
      unlockVaultSelectEl.value = unlockVaults[0].id;
    }
    unlockVaultRowEl.classList.toggle('hidden', unlockVaults.length <= 1);
    unlockMode = 'password';
    updateUnlockFormUi();
    unlockSectionEl.classList.remove('hidden');
    syncActiveVaultCooldownUi();
    unlockPasswordInputEl.focus();
  }

  function setUnlockBusy(busy) {
    isUnlocking = !!busy;
    unlockPasswordInputEl.disabled = isUnlocking;
    unlockVaultSelectEl.disabled = isUnlocking;
    unlockModeToggleBtnEl.disabled = isUnlocking;
    unlockTogglePwdBtnEl.disabled = isUnlocking;
    refreshBtnEl.disabled = isUnlocking;
    generateBtnEl.disabled = isUnlocking;
    reconnectBtnEl.disabled = isUnlocking;
    unpairBtnEl.disabled = isUnlocking;
    if (isUnlocking) {
      unlockSubmitBtnEl.disabled = true;
      unlockSubmitBtnEl.textContent = '解锁中…';
    } else if (cooldownUntilMs > Date.now()) {
      updateCooldownTick();
    } else {
      unlockSubmitBtnEl.disabled = false;
      unlockSubmitBtnEl.textContent = '解锁';
    }
  }

  function formatTotpCode(code) {
    const clean = String(code || '').trim();
    if (clean.length === 6) {
      return `${clean.slice(0, 3)} ${clean.slice(3)}`;
    }
    if (clean.length === 8) {
      return `${clean.slice(0, 4)} ${clean.slice(4)}`;
    }
    return clean;
  }

  function clearTotpTimer() {
    if (totpTimerId !== null) {
      clearInterval(totpTimerId);
      totpTimerId = null;
    }
    totpEntries = [];
  }

  function updateTotpCountdowns() {
    if (totpEntries.length === 0) {
      clearTotpTimer();
      return;
    }
    const now = Date.now();
    let needsRefresh = false;
    for (const entry of totpEntries) {
      const remMs = Math.max(0, entry.expiresAtMs - now);
      const leftSec = Math.ceil(remMs / 1000);
      const ratio =
        entry.periodMs > 0
          ? Math.min(1, Math.max(0, remMs / entry.periodMs))
          : 0;
      if (leftSec !== entry.lastLeftSec) {
        entry.lastLeftSec = leftSec;
        entry.timerEl.textContent = leftSec > 0 ? `${leftSec}s` : '刷新中';
        entry.boxEl.classList.toggle('is-urgent', leftSec <= 5);
      }
      entry.barEl.style.transform = `scaleX(${ratio.toFixed(4)})`;
      if (now >= entry.expiresAtMs + 150) {
        needsRefresh = true;
      }
    }
    if (
      needsRefresh &&
      !isAutoRefreshingTotp &&
      now - lastAutoRefreshAt >= 1000
    ) {
      void refreshCredentialsSilent();
    }
  }

  async function refreshCredentialsSilent() {
    if (isAutoRefreshingTotp) return;
    isAutoRefreshingTotp = true;
    lastAutoRefreshAt = Date.now();
    const expectedGen = renderGeneration;
    try {
      const url = await getCachedActiveTabUrl();
      const queryRes = await sendMessage(
        url ? { type: 'QUERY_CREDENTIALS', url } : { type: 'QUERY_CREDENTIALS' }
      );
      if (expectedGen !== renderGeneration) return;
      if (!queryRes || !queryRes.ok || !queryRes.data) {
        clearTotpTimer();
        return;
      }
      if (!queryRes.data.unlocked) {
        clearTotpTimer();
        await refreshAll({
          banner: { kind: 'warn', text: '保险库已锁定，请输入密码解锁' },
        });
        return;
      }
      renderCredentials(queryRes.data, Date.now());
    } catch (_) {
      clearTotpTimer();
    } finally {
      isAutoRefreshingTotp = false;
    }
  }

  function sendMessage(payload) {
    if (isFirefox) {
      return api.runtime
        .sendMessage(payload)
        .then((resp) => resp || { ok: false, error: '无响应' })
        .catch((err) => ({
          ok: false,
          error: (err && err.message) || String(err),
        }));
    }
    return new Promise((resolve) => {
      api.runtime.sendMessage(payload, (resp) => {
        if (api.runtime.lastError) {
          resolve({ ok: false, error: api.runtime.lastError.message });
        } else {
          resolve(resp || { ok: false, error: '无响应' });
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

  function showBanner(kind, text, options = null) {
    if (!text) {
      bannerEl.className = 'banner hidden';
      bannerEl.textContent = '';
      return;
    }
    bannerEl.textContent = '';
    if (
      options &&
      options.actionLabel &&
      typeof options.onAction === 'function'
    ) {
      bannerEl.className = `banner banner-${kind} banner-with-action`;
      const textEl = document.createElement('span');
      textEl.className = 'banner-text';
      textEl.textContent = text;
      const actionBtn = document.createElement('button');
      actionBtn.type = 'button';
      actionBtn.className = 'btn btn-secondary banner-action-btn';
      actionBtn.textContent = options.actionLabel;
      actionBtn.addEventListener('click', () => {
        actionBtn.disabled = true;
        options.onAction();
      });
      bannerEl.appendChild(textEl);
      bannerEl.appendChild(actionBtn);
      return;
    }
    bannerEl.className = `banner banner-${kind}`;
    bannerEl.textContent = text;
  }

  function isStaleBackgroundState(state) {
    return !!(
      state &&
      typeof state === 'object' &&
      typeof state.status === 'string' &&
      state.ok !== false &&
      (!Number.isInteger(state.protocolVersion) ||
        state.protocolVersion < EXPECTED_PROTOCOL_VERSION)
    );
  }

  function isUnknownUnlockActionError(res) {
    return !!(
      res &&
      !res.ok &&
      (res.code === 'UNKNOWN_ACTION' ||
        (typeof res.error === 'string' &&
          /未知操作[:：]\s*UNLOCK_VAULT/i.test(res.error)))
    );
  }

  function reloadExtension() {
    if (api.runtime && typeof api.runtime.reload === 'function') {
      try {
        api.runtime.reload();
        return;
      } catch (_) {
        // Fallback banner below.
      }
    }
    showBanner(
      'err',
      isFirefox
        ? '无法自动重载扩展，请在 about:debugging#/runtime/this-firefox 中手动重新载入扩展。'
        : '无法自动重载扩展，请在 chrome://extensions/ 或 edge://extensions/ 中手动点击刷新按钮。'
    );
  }

  function showStaleBackgroundBanner(
    kind = 'warn',
    message = '检测到扩展后台脚本仍为旧版缓存，请点击「重载扩展」或在浏览器扩展管理页刷新后再使用解锁等新功能。'
  ) {
    showBanner(kind, message, {
      actionLabel: '重载扩展',
      onAction: reloadExtension,
    });
  }

  function clearOrRestoreStaleBanner() {
    if (isBackgroundStale && cooldownUntilMs <= Date.now()) {
      showStaleBackgroundBanner();
    } else {
      showBanner(null, '');
    }
  }

  async function tryWriteClipboard(text) {
    try {
      await navigator.clipboard.writeText(text);
      return true;
    } catch (_) {
      return false;
    }
  }

  function setBadge(kind, text) {
    statusBadgeEl.className = `badge badge-${kind}`;
    statusBadgeEl.textContent = text;
  }

  function renderCredentials(data, receivedAtMs = Date.now()) {
    renderGeneration++;
    clearTotpTimer();
    credentialsListEl.innerHTML = '';
    if (!data || !data.unlocked) {
      const hint = document.createElement('div');
      hint.className = 'empty-hint';
      hint.textContent = 'VaultPass 桌面端当前已锁定，请先在桌面端解锁保险库。';
      credentialsListEl.appendChild(hint);
      return;
    }

    const items = data.items || [];
    if (items.length === 0) {
      const hint = document.createElement('div');
      hint.className = 'empty-hint';
      hint.textContent = '当前网站暂无匹配的登录凭据。';
      credentialsListEl.appendChild(hint);
      return;
    }

    const fragment = document.createDocumentFragment();
    for (const item of items) {
      const card = document.createElement('div');
      card.className = 'cred-item';

      const meta = document.createElement('div');
      meta.className = 'cred-meta';

      const title = document.createElement('div');
      title.className = 'cred-title';
      title.textContent = item.title || '未命名凭据';

      const user = document.createElement('div');
      user.className = 'cred-user';
      user.textContent = item.username || '(无用户名)';

      meta.appendChild(title);
      meta.appendChild(user);
      card.appendChild(meta);

      if (item.hasTotp && item.totp) {
        const rawPeriod = Number(item.totpPeriod);
        const periodSec =
          Number.isFinite(rawPeriod) && rawPeriod > 0 ? rawPeriod : 30;
        const periodMs = periodSec * 1000;
        let remainingMs;
        if (
          typeof item.totpRemainingMs === 'number' &&
          Number.isFinite(item.totpRemainingMs)
        ) {
          remainingMs = item.totpRemainingMs;
        } else if (
          typeof item.totpRemaining === 'number' &&
          Number.isFinite(item.totpRemaining)
        ) {
          remainingMs = item.totpRemaining * 1000;
        } else {
          remainingMs = periodMs;
        }
        remainingMs = Math.min(periodMs, Math.max(0, remainingMs));
        const expiresAtMs = receivedAtMs + remainingMs;

        const totpBox = document.createElement('div');
        totpBox.className = 'cred-totp';
        totpBox.setAttribute('role', 'button');
        totpBox.tabIndex = 0;
        totpBox.title = '点击复制一次性代码';

        const totpRow = document.createElement('div');
        totpRow.className = 'cred-totp-row';

        const totpMeta = document.createElement('div');
        totpMeta.className = 'cred-totp-meta';

        const totpLabel = document.createElement('span');
        totpLabel.className = 'cred-totp-label';
        totpLabel.textContent = '一次性代码';

        const totpCodeEl = document.createElement('span');
        totpCodeEl.className = 'cred-totp-code';
        totpCodeEl.textContent = formatTotpCode(item.totp);

        totpMeta.appendChild(totpLabel);
        totpMeta.appendChild(totpCodeEl);

        const totpTimerEl = document.createElement('span');
        totpTimerEl.className = 'cred-totp-timer';
        totpTimerEl.textContent = `${Math.max(1, Math.ceil(remainingMs / 1000))}s`;

        totpRow.appendChild(totpMeta);
        totpRow.appendChild(totpTimerEl);

        const totpTrack = document.createElement('div');
        totpTrack.className = 'cred-totp-track';
        const totpBar = document.createElement('div');
        totpBar.className = 'cred-totp-bar';
        totpTrack.appendChild(totpBar);

        totpBox.appendChild(totpRow);
        totpBox.appendChild(totpTrack);

        const totpEntry = {
          itemId: item.id,
          code: String(item.totp),
          periodMs,
          expiresAtMs,
          lastLeftSec: null,
          boxEl: totpBox,
          codeEl: totpCodeEl,
          timerEl: totpTimerEl,
          barEl: totpBar,
        };
        totpEntries.push(totpEntry);

        const copyTotpFromBox = async () => {
          let codeToCopy = totpEntry.code;
          if (totpEntry.expiresAtMs - Date.now() <= 1000 || !codeToCopy) {
            const res = await sendMessage({
              type: 'GET_CREDENTIAL',
              itemId: item.id,
            });
            if (!res.ok || !res.data || !res.data.totp) {
              if (res.code === 'VAULT_LOCKED') {
                await refreshAll({
                  banner: { kind: 'warn', text: '保险库已锁定，请输入密码解锁' },
                });
                return;
              }
              showBanner('err', res.error || '当前条目的一次性代码不可用');
              return;
            }
            codeToCopy = String(res.data.totp);
            totpEntry.code = codeToCopy;
            totpEntry.codeEl.textContent = formatTotpCode(codeToCopy);
            if (
              typeof res.data.totpRemainingMs === 'number' &&
              Number.isFinite(res.data.totpRemainingMs)
            ) {
              totpEntry.expiresAtMs =
                Date.now() +
                Math.min(
                  totpEntry.periodMs,
                  Math.max(0, res.data.totpRemainingMs)
                );
              updateTotpCountdowns();
            }
          }
          const copied = await tryWriteClipboard(codeToCopy);
          if (!copied) {
            showBanner('err', '复制一次性代码失败，请检查浏览器剪贴板权限');
            return;
          }
          showBanner('ok', `已复制一次性代码：${codeToCopy}`);
        };

        totpBox.addEventListener('click', copyTotpFromBox);
        totpBox.addEventListener('keydown', (e) => {
          if (e.key === 'Enter' || e.key === ' ') {
            e.preventDefault();
            void copyTotpFromBox();
          }
        });

        card.appendChild(totpBox);
      }

      const actions = document.createElement('div');
      actions.className = 'cred-actions';

      const hasPassword = item.hasPassword !== false;
      const canFill = hasPassword || Boolean(item.username);

      if (canFill) {
        const fillBtn = document.createElement('button');
        fillBtn.className = 'btn btn-primary';
        fillBtn.textContent = '一键填充';
        fillBtn.addEventListener('click', async () => {
          const res = await sendMessage({
            type: 'FILL_ACTIVE_TAB',
            itemId: item.id,
          });
          if (!res.ok) {
            if (res.code === 'VAULT_LOCKED') {
              await refreshAll({
                banner: { kind: 'warn', text: '保险库已锁定，请输入密码解锁' },
              });
              return;
            }
            showBanner('err', res.error || '填充失败');
            return;
          }
          if (res.totp) {
            const copied = await tryWriteClipboard(res.totp);
            if (copied) {
              showBanner(
                'ok',
                res.hadPasswordField
                  ? '已填充凭据，并同步复制 2FA 验证码'
                  : '已填充账号/邮箱/手机号，并复制 2FA（下一步再点填充密码）'
              );
            } else {
              showBanner(
                'err',
                '已填充凭据，但 2FA 验证码复制到剪贴板失败（请检查剪贴板权限）'
              );
            }
          } else {
            showBanner(
              'ok',
              res.hadPasswordField
                ? '已自动填充到当前网页'
                : '已填充账号/邮箱/手机号（输入下一步出现密码框后可再点一次填充）'
            );
          }
        });
        actions.appendChild(fillBtn);
      }

      if (hasPassword) {
        const copyPwdBtn = document.createElement('button');
        copyPwdBtn.className = 'btn btn-secondary';
        copyPwdBtn.textContent = '复制密码';
        copyPwdBtn.addEventListener('click', async () => {
          const res = await sendMessage({
            type: 'GET_CREDENTIAL',
            itemId: item.id,
          });
          if (!res.ok || !res.data) {
            if (res.code === 'VAULT_LOCKED') {
              await refreshAll({
                banner: { kind: 'warn', text: '保险库已锁定，请输入密码解锁' },
              });
              return;
            }
            showBanner('err', res.error || '读取密码失败');
            return;
          }
          const copied = await tryWriteClipboard(res.data.password || '');
          if (!copied) {
            showBanner('err', '复制密码失败，请检查浏览器剪贴板权限');
            return;
          }
          showBanner('ok', '已复制密码到剪贴板');
        });
        actions.appendChild(copyPwdBtn);
      }

      if (item.hasTotp) {
        const copyTotpBtn = document.createElement('button');
        copyTotpBtn.className = 'btn btn-secondary';
        copyTotpBtn.textContent = '复制 2FA';
        copyTotpBtn.addEventListener('click', async () => {
          const res = await sendMessage({
            type: 'GET_CREDENTIAL',
            itemId: item.id,
          });
          if (!res.ok || !res.data || !res.data.totp) {
            if (res.code === 'VAULT_LOCKED') {
              await refreshAll({
                banner: { kind: 'warn', text: '保险库已锁定，请输入密码解锁' },
              });
              return;
            }
            showBanner('err', res.error || '当前条目的 2FA 不可用');
            return;
          }
          const freshCode = String(res.data.totp);
          const matchingEntry = totpEntries.find((e) => e.itemId === item.id);
          if (matchingEntry) {
            matchingEntry.code = freshCode;
            matchingEntry.codeEl.textContent = formatTotpCode(freshCode);
            if (
              typeof res.data.totpRemainingMs === 'number' &&
              Number.isFinite(res.data.totpRemainingMs)
            ) {
              matchingEntry.expiresAtMs =
                Date.now() +
                Math.min(
                  matchingEntry.periodMs,
                  Math.max(0, res.data.totpRemainingMs)
                );
              updateTotpCountdowns();
            }
          }
          const copied = await tryWriteClipboard(freshCode);
          if (!copied) {
            showBanner('err', '复制 2FA 验证码失败，请检查浏览器剪贴板权限');
            return;
          }
          showBanner('ok', `已复制 2FA：${freshCode}`);
        });
        actions.appendChild(copyTotpBtn);
      }

      if (actions.childElementCount > 0) {
        card.appendChild(actions);
      }
      fragment.appendChild(card);
    }
    credentialsListEl.appendChild(fragment);

    if (totpEntries.length > 0) {
      updateTotpCountdowns();
      totpTimerId = setInterval(updateTotpCountdowns, 250);
    }
  }

  async function getCachedActiveTabUrl() {
    if (activeTabPromise) {
      try {
        await activeTabPromise;
      } catch (_) {}
    }
    return activeTabUrl;
  }

  async function loadActiveSiteHost() {
    let tabs = [];
    try {
      tabs = await tabsQuery({ active: true, currentWindow: true });
    } catch (_) {
      activeTabUrl = '';
      siteHostEl.textContent = '无法获取当前页面';
      return '';
    }
    const url = (tabs[0] && tabs[0].url) || '';
    activeTabUrl = url;
    try {
      siteHostEl.textContent = url ? new URL(url).host || url : '未知页面';
    } catch (_) {
      siteHostEl.textContent = url || '未知页面';
    }
    return url;
  }

  async function refreshAll(options = {}) {
    const reqId = ++refreshRequestId;
    const presetBanner = options && options.banner ? options.banner : null;
    const preloadedState =
      options && options.preloadedState ? options.preloadedState : null;
    const preloadedCredentials =
      options && options.preloadedCredentials
        ? options.preloadedCredentials
        : null;
    const allowLockFallback =
      !options || options.allowLockFallback !== false;

    if (presetBanner) {
      showBanner(presetBanner.kind, presetBanner.text);
    } else {
      showBanner(null, '');
    }
    clearTotpTimer();
    clearCooldownTimer();
    const state = preloadedState || (await sendMessage({ type: 'GET_STATUS' }));
    if (reqId !== refreshRequestId) return;
    const staleBg = isStaleBackgroundState(state);
    isBackgroundStale = staleBg;

    unpairBtnEl.classList.toggle('hidden', !state.paired);
    pairSectionEl.classList.add('hidden');
    unlockSectionEl.classList.add('hidden');
    credentialsSectionEl.classList.add('hidden');
    generatorSectionEl.classList.add('hidden');

    if (state.status === 'pairing_required' || state.status === 'verifying_pair') {
      setBadge('warn', '等待配对');
      pairSectionEl.classList.remove('hidden');
      if (staleBg && !presetBanner) {
        showStaleBackgroundBanner();
      }
      pairCodeInputEl.focus();
      return;
    }

    if (state.status === 'connected') {
      if (state.ok === false) {
        setBadge('err', '状态异常');
        showBanner('err', state.error || '查询桌面端状态失败');
        return;
      }
      const vaultStatus = state.vault || {};
      const unlocked = !!vaultStatus.unlocked;
      setBadge(unlocked ? 'ok' : 'warn', unlocked ? '已连接' : '桌面端已锁定');
      generatorSectionEl.classList.remove('hidden');
      if (!unlocked) {
        if (vaultStatus.canUnlock) {
          renderUnlockSection(vaultStatus);
          if (staleBg && cooldownUntilMs <= Date.now()) {
            showStaleBackgroundBanner();
          }
          return;
        }
        renderGeneration++;
        credentialsListEl.innerHTML = '';
        const hint = document.createElement('div');
        hint.className = 'empty-hint';
        if (vaultStatus.phase === 'onboarding') {
          hint.textContent =
            'VaultPass 桌面端尚未创建保险库，请先在桌面端完成初始化。';
        } else if (vaultStatus.phase === 'loading') {
          hint.textContent = 'VaultPass 桌面端正在初始化，请稍候点击刷新。';
        } else {
          hint.textContent =
            'VaultPass 桌面端当前已锁定，请先在桌面端解锁保险库。';
        }
        credentialsListEl.appendChild(hint);
        credentialsSectionEl.classList.remove('hidden');
        if (staleBg && !presetBanner) {
          showStaleBackgroundBanner();
        }
        return;
      }
      credentialsSectionEl.classList.remove('hidden');
      let queryRes;
      if (preloadedCredentials) {
        queryRes = { ok: true, data: preloadedCredentials };
      } else {
        const tabUrl = await getCachedActiveTabUrl();
        if (reqId !== refreshRequestId) return;
        queryRes = await sendMessage(
          tabUrl
            ? { type: 'QUERY_CREDENTIALS', url: tabUrl }
            : { type: 'QUERY_CREDENTIALS' }
        );
        if (reqId !== refreshRequestId) return;
      }
      if (queryRes.ok) {
        if (queryRes.data && !queryRes.data.unlocked && allowLockFallback) {
          await refreshAll({
            banner: { kind: 'warn', text: '保险库已锁定，请输入密码解锁' },
            allowLockFallback: false,
          });
          return;
        }
        renderCredentials(queryRes.data, Date.now());
        if (staleBg && !presetBanner) {
          showStaleBackgroundBanner();
        }
      } else {
        showBanner('err', queryRes.error || '查询凭据失败');
      }
      return;
    }

    setBadge('err', '未连接');
    showBanner(
      'err',
      state.lastError ||
        '无法连接到 VaultPass 桌面端，请确认桌面端已启动并完成浏览器扩展 Host 注册。'
    );
  }

  pairSubmitBtnEl.addEventListener('click', async () => {
    if (pairSubmitBtnEl.disabled) return;
    const code = pairCodeInputEl.value.trim();
    pairSubmitBtnEl.disabled = true;
    try {
      const res = await sendMessage({ type: 'CONFIRM_PAIRING', code });
      if (!res.ok) {
        showBanner('err', res.error || '配对校验失败');
        return;
      }
      pairCodeInputEl.value = '';
      await refreshAll({ preloadedState: res });
    } finally {
      pairSubmitBtnEl.disabled = false;
    }
  });

  pairCodeInputEl.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      pairSubmitBtnEl.click();
    }
  });

  unlockTogglePwdBtnEl.addEventListener('click', () => {
    setUnlockPasswordVisible(!unlockPasswordVisible);
    unlockPasswordInputEl.focus();
  });

  unlockModeToggleBtnEl.addEventListener('click', () => {
    unlockMode = unlockMode === 'pin' ? 'password' : 'pin';
    clearUnlockInput();
    updateUnlockFormUi();
    syncActiveVaultCooldownUi();
    if (cooldownUntilMs <= Date.now()) {
      clearOrRestoreStaleBanner();
    }
    unlockPasswordInputEl.focus();
  });

  unlockVaultSelectEl.addEventListener('change', () => {
    clearUnlockInput();
    updateUnlockFormUi();
    syncActiveVaultCooldownUi();
    if (cooldownUntilMs <= Date.now()) {
      clearOrRestoreStaleBanner();
    }
    unlockPasswordInputEl.focus();
  });

  unlockFormEl.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (isUnlocking || cooldownUntilMs > Date.now()) return;
    const password = unlockPasswordInputEl.value;
    if (!password) {
      showBanner('err', unlockMode === 'pin' ? '请输入 PIN 码' : '请输入主密码');
      unlockPasswordInputEl.focus();
      return;
    }
    const vaultId = unlockVaultSelectEl.value || undefined;
    setUnlockBusy(true);
    showBanner(null, '');
    let res;
    try {
      const tabUrl = await getCachedActiveTabUrl();
      res = await sendMessage({
        type: 'UNLOCK_VAULT',
        vaultId,
        password,
        mode: unlockMode,
        ...(tabUrl ? { url: tabUrl } : {}),
      });
    } finally {
      setUnlockBusy(false);
    }
    if (!res || !res.ok) {
      if (isUnknownUnlockActionError(res)) {
        isBackgroundStale = true;
        clearUnlockInput();
        showStaleBackgroundBanner(
          'err',
          '扩展后台脚本仍为旧版缓存，无法执行解锁操作。请点击「重载扩展」或在扩展管理页点击刷新后重试。'
        );
        return;
      }
      const selected = getSelectedUnlockVault();
      if (
        res &&
        (res.code === 'PIN_DISABLED' ||
          res.code === 'PIN_UNAVAILABLE' ||
          (res.data && res.data.canUsePin === false))
      ) {
        if (selected) {
          selected.canUsePin = false;
        }
        unlockMode = 'password';
        clearUnlockInput();
        updateUnlockFormUi();
        syncActiveVaultCooldownUi();
      }
      if (
        res &&
        res.code === 'UNLOCK_RATE_LIMITED' &&
        res.data &&
        typeof res.data.retryAfterSeconds === 'number' &&
        res.data.retryAfterSeconds > 0
      ) {
        const until = Date.now() + res.data.retryAfterSeconds * 1000;
        if (selected) {
          selected.cooldownUntilMs = until;
        } else {
          topLevelUnlockCooldownUntilMs = until;
        }
        startUnlockCooldown(res.data.retryAfterSeconds);
        return;
      }
      showBanner('err', (res && res.error) || '解锁失败，请检查密码');
      unlockPasswordInputEl.focus();
      if (typeof unlockPasswordInputEl.select === 'function') {
        unlockPasswordInputEl.select();
      }
      return;
    }
    clearCooldownTimer();
    clearUnlockInput();
    await refreshAll({
      preloadedState: res,
      preloadedCredentials: res.credentials || null,
      banner: { kind: 'ok', text: '保险库已解锁' },
    });
  });

  refreshBtnEl.addEventListener('click', () => refreshAll());

  reconnectBtnEl.addEventListener('click', async () => {
    if (reconnectBtnEl.disabled) return;
    reconnectBtnEl.disabled = true;
    try {
      const res = await sendMessage({ type: 'RECONNECT' });
      await refreshAll(res && res.ok ? { preloadedState: res } : undefined);
    } finally {
      reconnectBtnEl.disabled = isUnlocking;
    }
  });

  unpairBtnEl.addEventListener('click', async () => {
    if (unpairBtnEl.disabled) return;
    unpairBtnEl.disabled = true;
    try {
      await sendMessage({ type: 'UNPAIR' });
      await refreshAll();
    } finally {
      unpairBtnEl.disabled = isUnlocking;
    }
  });

  generateBtnEl.addEventListener('click', async () => {
    const res = await sendMessage({
      type: 'GENERATE_PASSWORD',
      length: 20,
      includeSymbols: true,
    });
    if (!res.ok || !res.data || !res.data.password) {
      showBanner('err', res.error || '生成密码失败');
      return;
    }
    const pwd = res.data.password;
    generatedPwdTextEl.textContent = pwd;
    generatedPwdBoxEl.classList.remove('hidden');
    const copied = await tryWriteClipboard(pwd);
    if (copied) {
      showBanner('ok', '已生成 20 位强密码并复制到剪贴板');
    } else {
      showBanner('err', '已生成 20 位密码，但复制到剪贴板失败，请手动复制上方密码');
    }
  });

  if (typeof window !== 'undefined' && typeof window.addEventListener === 'function') {
    const cleanupPopupState = () => {
      clearTotpTimer();
      clearCooldownTimer();
      clearUnlockInput();
    };
    window.addEventListener('pagehide', cleanupPopupState);
    if (typeof document !== 'undefined' && typeof document.addEventListener === 'function') {
      document.addEventListener('visibilitychange', () => {
        if (document.visibilityState === 'hidden') {
          cleanupPopupState();
        }
      });
    }
  }

  activeTabPromise = loadActiveSiteHost();
  void activeTabPromise;
  void refreshAll();
})();
