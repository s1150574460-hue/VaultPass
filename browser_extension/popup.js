(function () {
  'use strict';

  const isFirefox = typeof browser !== 'undefined' && !!browser.runtime;
  const api = isFirefox ? browser : chrome;

  const siteHostEl = document.getElementById('siteHost');
  const statusBadgeEl = document.getElementById('statusBadge');
  const bannerEl = document.getElementById('banner');
  const pairSectionEl = document.getElementById('pairSection');
  const pairCodeInputEl = document.getElementById('pairCodeInput');
  const pairSubmitBtnEl = document.getElementById('pairSubmitBtn');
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
      const queryRes = await sendMessage({ type: 'QUERY_CREDENTIALS' });
      if (expectedGen !== renderGeneration) return;
      if (!queryRes || !queryRes.ok || !queryRes.data) {
        clearTotpTimer();
        return;
      }
      if (!queryRes.data.unlocked) {
        setBadge('warn', '桌面端已锁定');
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
      return api.runtime.sendMessage(payload);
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

  function showBanner(kind, text) {
    if (!text) {
      bannerEl.className = 'banner hidden';
      bannerEl.textContent = '';
      return;
    }
    bannerEl.className = `banner banner-${kind}`;
    bannerEl.textContent = text;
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

  async function loadActiveSiteHost() {
    let tabs = [];
    try {
      tabs = await tabsQuery({ active: true, currentWindow: true });
    } catch (_) {
      siteHostEl.textContent = '无法获取当前页面';
      return;
    }
    const url = tabs[0] && tabs[0].url;
    try {
      siteHostEl.textContent = url ? new URL(url).host || url : '未知页面';
    } catch (_) {
      siteHostEl.textContent = url || '未知页面';
    }
  }

  async function refreshAll() {
    showBanner(null, '');
    clearTotpTimer();
    const state = await sendMessage({ type: 'GET_STATUS' });

    unpairBtnEl.classList.toggle('hidden', !state.paired);
    pairSectionEl.classList.add('hidden');
    credentialsSectionEl.classList.add('hidden');
    generatorSectionEl.classList.add('hidden');

    if (state.status === 'pairing_required' || state.status === 'verifying_pair') {
      setBadge('warn', '等待配对');
      pairSectionEl.classList.remove('hidden');
      pairCodeInputEl.focus();
      return;
    }

    if (state.status === 'connected') {
      if (state.ok === false) {
        setBadge('err', '状态异常');
        showBanner('err', state.error || '查询桌面端状态失败');
        return;
      }
      const unlocked = state.vault && state.vault.unlocked;
      setBadge(unlocked ? 'ok' : 'warn', unlocked ? '已连接' : '桌面端已锁定');
      credentialsSectionEl.classList.remove('hidden');
      generatorSectionEl.classList.remove('hidden');
      const queryRes = await sendMessage({ type: 'QUERY_CREDENTIALS' });
      if (queryRes.ok) {
        renderCredentials(queryRes.data, Date.now());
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
    const code = pairCodeInputEl.value.trim();
    const res = await sendMessage({ type: 'CONFIRM_PAIRING', code });
    if (!res.ok) {
      showBanner('err', res.error || '配对校验失败');
      return;
    }
    pairCodeInputEl.value = '';
    await refreshAll();
  });

  pairCodeInputEl.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') {
      pairSubmitBtnEl.click();
    }
  });

  refreshBtnEl.addEventListener('click', refreshAll);

  reconnectBtnEl.addEventListener('click', async () => {
    await sendMessage({ type: 'RECONNECT' });
    await refreshAll();
  });

  unpairBtnEl.addEventListener('click', async () => {
    await sendMessage({ type: 'UNPAIR' });
    await refreshAll();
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
    window.addEventListener('unload', clearTotpTimer);
    window.addEventListener('pagehide', clearTotpTimer);
  }

  loadActiveSiteHost().then(refreshAll);
})();
