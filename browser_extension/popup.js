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

  function renderCredentials(data) {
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

      const actions = document.createElement('div');
      actions.className = 'cred-actions';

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
          const copied = await tryWriteClipboard(res.data.totp);
          if (!copied) {
            showBanner('err', '复制 2FA 验证码失败，请检查浏览器剪贴板权限');
            return;
          }
          showBanner('ok', `已复制 2FA：${res.data.totp}`);
        });
        actions.appendChild(copyTotpBtn);
      }

      card.appendChild(actions);
      credentialsListEl.appendChild(card);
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
        renderCredentials(queryRes.data);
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

  loadActiveSiteHost().then(refreshAll);
})();
