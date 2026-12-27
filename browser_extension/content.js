(function () {
  'use strict';

  if (globalThis.__vaultPassContentLoaded) {
    return;
  }
  globalThis.__vaultPassContentLoaded = true;

  const isFirefox = typeof browser !== 'undefined' && !!browser.runtime;
  const api = isFirefox ? browser : chrome;

  let lastAutofillTimestamp = 0;

  const _nativeInputValueSetter = (() => {
    const desc = Object.getOwnPropertyDescriptor(
      window.HTMLInputElement.prototype,
      'value'
    );
    return desc && typeof desc.set === 'function' ? desc.set : null;
  })();

  const _excludeMetaRegex =
    /(?:\b(?:captcha|verify|vcode|sms[-_]?code|totp|otp|pin[-_]?code|search|query|keyword)\b|搜索|验证码)/;
  const _accountMetaRegex =
    /(?:\b(?:account[-_]?name|identifier|account|username|login|userid|acct|member|sign[-_]?in)\b|账号|帐号|用户名|登录)/;
  const _emailMetaRegex = /(?:\b(?:email|mail)\b|邮箱)/;
  const _phoneMetaRegex = /(?:\b(?:phone|mobile|tel|telephone)\b|手机|电话)/;

  function isElementVisible(el) {
    if (!el || el.disabled || el.readOnly) return false;
    if ((el.type || '').toLowerCase() === 'hidden') return false;
    if (typeof el.checkVisibility === 'function') {
      try {
        if (!el.checkVisibility({ checkOpacity: true, checkVisibilityCSS: true })) {
          return false;
        }
      } catch (_) {}
    }
    const rect = el.getBoundingClientRect();
    if (rect.width <= 4 || rect.height <= 4) return false;
    // Reject off-screen negative coordinate honeypots while keeping below-the-fold scrollable fields.
    if (rect.right <= 0 || rect.left < -1000 || rect.top < -1000) {
      return false;
    }
    let cur = el;
    while (cur && cur.nodeType === 1) {
      const style = window.getComputedStyle(cur);
      const opacity = parseFloat(style.opacity);
      if (
        style.display === 'none' ||
        style.visibility === 'hidden' ||
        (!Number.isNaN(opacity) && opacity <= 0)
      ) {
        return false;
      }
      if (cur !== el) {
        const ovX = style.overflowX || style.overflow;
        const ovY = style.overflowY || style.overflow;
        if (
          (ovX === 'hidden' || ovX === 'clip') &&
          (ovY === 'hidden' || ovY === 'clip')
        ) {
          const cRect = cur.getBoundingClientRect();
          if (cRect.width <= 1 || cRect.height <= 1) {
            return false;
          }
        }
      }
      cur = cur.parentElement;
    }
    return true;
  }

  function collectInputs(root, results = [], visited = new Set()) {
    if (!root || visited.has(root)) return results;
    visited.add(root);

    if (typeof document.createTreeWalker === 'function') {
      const walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT);
      let node = walker.currentNode;
      while (node) {
        if (node.tagName === 'INPUT') {
          results.push(node);
        }
        if (node.shadowRoot) {
          collectInputs(node.shadowRoot, results, visited);
        }
        node = walker.nextNode();
      }
      return results;
    }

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

  function isWithinScope(el, scope, root) {
    if (scope === root) return true;
    let cur = el;
    while (cur) {
      if (cur === scope) return true;
      cur = cur.parentNode || cur.host || null;
    }
    return false;
  }

  function setNativeInputValue(input, value) {
    if (_nativeInputValueSetter) {
      _nativeInputValueSetter.call(input, value);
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
    input.dispatchEvent(
      new KeyboardEvent('keyup', { bubbles: true, composed: true })
    );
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
    const acTokens = new Set(ac.trim() ? ac.trim().split(/\s+/) : []);
    const meta = getFieldMetadata(input);

    // Exclude search boxes, captchas, and one-time verification code fields
    if (acTokens.has('one-time-code') || _excludeMetaRegex.test(meta)) {
      return null;
    }

    if (acTokens.has('username') || acTokens.has('webauthn')) {
      return { kind: 'generic', score: 100 };
    }
    if (acTokens.has('email') || t === 'email') {
      return { kind: 'email', score: 95 };
    }
    if (
      acTokens.has('tel') ||
      acTokens.has('tel-national') ||
      t === 'tel'
    ) {
      return { kind: 'phone', score: 90 };
    }

    // Apple / Google / Chinese combined or account inputs
    if (_accountMetaRegex.test(meta)) {
      const hasEmail = _emailMetaRegex.test(meta);
      const hasPhone = _phoneMetaRegex.test(meta);
      if (hasPhone && !hasEmail) {
        return { kind: 'phone', score: 88 };
      }
      return { kind: 'generic', score: 85 };
    }

    if (_emailMetaRegex.test(meta)) {
      return { kind: 'email', score: 80 };
    }

    if (_phoneMetaRegex.test(meta)) {
      return { kind: 'phone', score: 78 };
    }

    if (t === 'text' || !input.getAttribute('type')) {
      return { kind: 'text', score: 20 };
    }

    return null;
  }

  function findLoginInputs(root = document, { requirePassword = false } = {}) {
    const rawInputs = collectInputs(root);
    if (requirePassword) {
      let hasAnyPassword = false;
      for (const el of rawInputs) {
        if ((el.type || '').toLowerCase() === 'password') {
          hasAnyPassword = true;
          break;
        }
      }
      if (!hasAnyPassword) {
        return {
          usernameInput: null,
          accountKind: 'generic',
          passwordInput: null,
        };
      }
    }

    const allInputs = rawInputs.filter(isElementVisible);
    let passwordInput = null;
    for (const el of allInputs) {
      if ((el.type || '').toLowerCase() === 'password') {
        passwordInput = el;
        break;
      }
    }
    if (requirePassword && !passwordInput) {
      return {
        usernameInput: null,
        accountKind: 'generic',
        passwordInput: null,
      };
    }

    function findAccountScope(pwEl) {
      if (pwEl.form) return pwEl.form;
      const stopTags = new Set(['SECTION', 'MAIN', 'ARTICLE', 'DIALOG', 'BODY', 'HTML']);
      let cur = pwEl.parentElement;
      let fallbackContainer = null;
      while (cur && cur !== root) {
        const role = (cur.getAttribute && cur.getAttribute('role')) || '';
        const isBoundary =
          cur.tagName === 'FORM' ||
          role === 'dialog' ||
          role === 'main' ||
          stopTags.has(cur.tagName);
        const candidates = allInputs.filter(
          (el) => el !== pwEl && isWithinScope(el, cur, root)
        );
        if (candidates.some((el) => classifyAccountInput(el) !== null)) {
          return cur;
        }
        if (isBoundary) {
          fallbackContainer = cur;
          break;
        }
        cur = cur.parentElement;
      }
      return fallbackContainer || root;
    }

    const searchScope = passwordInput ? findAccountScope(passwordInput) : root;

    const scopeInputs =
      searchScope === root
        ? allInputs
        : allInputs.filter((el) => isWithinScope(el, searchScope, root));

    function getDeepActiveElement() {
      let active = document.activeElement;
      while (active && active.shadowRoot && active.shadowRoot.activeElement) {
        active = active.shadowRoot.activeElement;
      }
      return active;
    }

    const deepActive = getDeepActiveElement();

    function pickBestAccount(candidates) {
      let best = null;
      for (const el of candidates) {
        if (el === passwordInput) continue;
        const cls = classifyAccountInput(el);
        if (!cls) continue;
        if (
          !best ||
          cls.score > best.score ||
          (cls.score === best.score && el === deepActive)
        ) {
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
      if (deepActive !== accountMatch.element) {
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
    if (creds && creds.expectedOrigin) {
      if (window.location.origin !== creds.expectedOrigin) {
        return {
          ok: false,
          filled: 0,
          originMismatch: true,
          error: '页面源已变更，已阻止跨源自动填充',
        };
      }
    }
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
    const { usernameInput, passwordInput } = findLoginInputs(
      form || document,
      { requirePassword: true }
    );
    if (!passwordInput) return;

    const password = passwordInput.value || '';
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
  globalThis.__vaultPassProbeLoginInputs = () => {
    const { usernameInput, passwordInput } = findLoginInputs();
    return {
      ok: !!(usernameInput || passwordInput),
      hasPassword: !!passwordInput,
      hasAccount: !!usernameInput,
      url: window.location.href,
    };
  };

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
