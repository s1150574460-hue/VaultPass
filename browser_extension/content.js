(function () {
  'use strict';

  if (globalThis.__vaultPassContentLoaded) {
    return;
  }
  globalThis.__vaultPassContentLoaded = true;

  const isFirefox = typeof browser !== 'undefined' && !!browser.runtime;
  const api = isFirefox ? browser : chrome;

  let lastAutofillTimestamp = 0;

  function isElementVisible(el) {
    if (!el || el.disabled || el.readOnly) return false;
    const style = window.getComputedStyle(el);
    if (style.display === 'none' || style.visibility === 'hidden') {
      return false;
    }
    const rect = el.getBoundingClientRect();
    return rect.width > 4 && rect.height > 4;
  }

  function collectInputs(root, results = [], visited = new Set()) {
    if (!root || visited.has(root)) return results;
    visited.add(root);

    const elements = root.querySelectorAll('*');
    for (const el of elements) {
      if (el.tagName === 'INPUT') {
        results.push(el);
      }
      if (el.shadowRoot) {
        collectInputs(el.shadowRoot, results, visited);
      }
    }
    return results;
  }

  function setNativeInputValue(input, value) {
    const proto = window.HTMLInputElement.prototype;
    const descriptor = Object.getOwnPropertyDescriptor(proto, 'value');
    if (descriptor && typeof descriptor.set === 'function') {
      descriptor.set.call(input, value);
    } else {
      input.value = value;
    }
    try {
      input.dispatchEvent(
        new InputEvent('input', {
          bubbles: true,
          composed: true,
          inputType: 'insertText',
          data: value,
        })
      );
    } catch (_) {
      input.dispatchEvent(new Event('input', { bubbles: true, composed: true }));
    }
    input.dispatchEvent(new Event('change', { bubbles: true, composed: true }));
    input.dispatchEvent(new KeyboardEvent('keyup', { bubbles: true }));
  }

  function getFieldMetadata(input) {
    return [
      input.type || '',
      input.autocomplete || '',
      input.name || '',
      input.id || '',
      input.placeholder || '',
      input.getAttribute('aria-label') || '',
      input.getAttribute('can-field') || '',
      input.getAttribute('data-testid') || '',
    ]
      .join(' ')
      .toLowerCase();
  }

  function classifyAccountInput(input) {
    const t = (input.type || 'text').toLowerCase();
    if (
      t === 'hidden' ||
      t === 'password' ||
      t === 'submit' ||
      t === 'button' ||
      t === 'checkbox' ||
      t === 'radio' ||
      t === 'file' ||
      t === 'search' ||
      t === 'date' ||
      t === 'number'
    ) {
      return null;
    }

    const ac = (input.autocomplete || '').toLowerCase();
    const meta = getFieldMetadata(input);

    // Exclude search boxes, captchas, and one-time verification code fields
    if (
      ac === 'one-time-code' ||
      /(captcha|verify|vcode|sms[-_]?code|totp|otp|pin[-_]?code|search|query|keyword|搜索|验证码)/.test(
        meta
      )
    ) {
      return null;
    }

    if (ac === 'username' || ac === 'webauthn') {
      return { kind: 'generic', score: 100 };
    }
    if (ac === 'email' || t === 'email') {
      return { kind: 'email', score: 95 };
    }
    if (ac === 'tel' || ac === 'tel-national' || t === 'tel') {
      return { kind: 'phone', score: 90 };
    }

    // Apple / Google / Chinese combined or account inputs
    if (
      /(apple|account[-_]?name|identifier|account|username|login|userid|acct|member|sign[-_]?in|账号|帐号|用户名|登录)/.test(
        meta
      )
    ) {
      const hasEmail = /(email|mail|邮箱)/.test(meta);
      const hasPhone = /(phone|mobile|tel|手机|电话)/.test(meta);
      if (hasPhone && !hasEmail) {
        return { kind: 'phone', score: 88 };
      }
      return { kind: 'generic', score: 85 };
    }

    if (/(email|mail|邮箱)/.test(meta)) {
      return { kind: 'email', score: 80 };
    }

    if (/(phone|mobile|tel|手机|电话)/.test(meta)) {
      return { kind: 'phone', score: 78 };
    }

    if (t === 'text' || !input.getAttribute('type')) {
      return { kind: 'text', score: 20 };
    }

    return null;
  }

  function findLoginInputs(root = document) {
    const allInputs = collectInputs(root).filter(isElementVisible);
    const passwords = allInputs.filter(
      (el) => (el.type || '').toLowerCase() === 'password'
    );
    const passwordInput = passwords[0] || null;

    const searchScope =
      (passwordInput && passwordInput.form) ||
      (passwordInput &&
        passwordInput.closest('section, main, div[role="main"], form, div')) ||
      root;

    const scopeInputs =
      searchScope === root
        ? allInputs
        : collectInputs(searchScope).filter(isElementVisible);

    function pickBestAccount(candidates) {
      let best = null;
      for (const el of candidates) {
        if (el === passwordInput) continue;
        const cls = classifyAccountInput(el);
        if (!cls) continue;
        if (!best || cls.score > best.score) {
          best = { element: el, ...cls };
        }
      }
      return best;
    }

    let accountMatch = pickBestAccount(scopeInputs);
    if (!accountMatch && searchScope !== root) {
      accountMatch = pickBestAccount(allInputs);
    }

    // In 2-step flows (no password field visible yet), avoid blindly filling
    // random low-confidence generic text boxes on unrelated pages.
    if (!passwordInput && accountMatch && accountMatch.score < 50) {
      const active = document.activeElement;
      if (active !== accountMatch.element) {
        accountMatch = null;
      }
    }

    return {
      usernameInput: accountMatch ? accountMatch.element : null,
      accountKind: accountMatch ? accountMatch.kind : 'generic',
      passwordInput,
    };
  }

  function pickAccountValue(accountKind, creds) {
    const email = (creds.email || '').trim();
    const phone = (creds.phone || '').trim();
    const username = (creds.username || '').trim();
    const accountName = (creds.accountName || '').trim();
    if (accountKind === 'phone') {
      return phone || email || username || accountName;
    }
    return email || phone || username || accountName;
  }

  function fillCredentials(creds) {
    const { usernameInput, accountKind, passwordInput } = findLoginInputs();
    let filledCount = 0;
    const accountValue = pickAccountValue(accountKind, creds);

    if (usernameInput && accountValue) {
      usernameInput.focus();
      setNativeInputValue(usernameInput, accountValue);
      filledCount++;
    }
    if (passwordInput && creds.password) {
      passwordInput.focus();
      setNativeInputValue(passwordInput, creds.password);
      filledCount++;
    }

    if (filledCount > 0) {
      lastAutofillTimestamp = Date.now();
    }

    return {
      ok: filledCount > 0,
      filled: filledCount,
      hadPasswordField: !!passwordInput,
      error:
        filledCount > 0
          ? null
          : '未在当前页面找到可见的账号、邮箱、手机号或密码输入框',
    };
  }

  function maybeCaptureSubmit(form) {
    if (Date.now() - lastAutofillTimestamp < 5000) {
      return;
    }
    const { usernameInput, passwordInput } = findLoginInputs(form || document);
    if (!passwordInput) return;

    const password = (passwordInput.value || '').trim();
    const username = usernameInput ? (usernameInput.value || '').trim() : '';
    if (!password || (!username && password.length < 4)) return;

    const payload = {
      type: 'SAVE_CREDENTIAL',
      url: window.location.href,
      title: document.title || window.location.hostname,
      username,
      password,
    };

    try {
      if (isFirefox) {
        api.runtime.sendMessage(payload).catch(() => {});
      } else {
        // Best-effort T3/T4 credential capture: read lastError to avoid Chrome
        // "Unchecked runtime.lastError" noise without blocking page form submit.
        api.runtime.sendMessage(payload, () => {
          void api.runtime.lastError;
        });
      }
    } catch (_) {}
  }

  globalThis.__vaultPassFillCredentials = fillCredentials;

  document.addEventListener(
    'submit',
    (event) => {
      const target = event.target instanceof HTMLFormElement ? event.target : null;
      maybeCaptureSubmit(target);
    },
    true
  );

  api.runtime.onMessage.addListener((message, _sender, sendResponse) => {
    if (!message || message.type !== 'VAULTPASS_FILL_CREDENTIALS') {
      return false;
    }
    const result = fillCredentials(message);

    if (result.ok) {
      if (isFirefox) return Promise.resolve(result);
      sendResponse(result);
      return false;
    }

    const isTop = window === window.top;
    if (!isTop) {
      // Let the frame that actually hosts the login inputs win the response.
      return false;
    }

    const hasIframes = document.querySelectorAll('iframe').length > 0;
    if (!hasIframes) {
      if (isFirefox) return Promise.resolve(result);
      sendResponse(result);
      return false;
    }

    // Give embedded cross-origin iframes (e.g. idmsa.apple.com) a brief window to reply first.
    if (isFirefox) {
      return new Promise((resolve) => setTimeout(() => resolve(result), 200));
    }
    setTimeout(() => sendResponse(result), 200);
    return true;
  });
})();
