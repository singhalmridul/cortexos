/* ==========================================================================
   CortexMemory — a tiny Cortex that runs on this page, for this visitor only.

   What it does: notes the moments of a visit (what was read, clicked, asked,
   copied), filters them through the same privacy patterns Cortex uses on the
   Mac, and keeps a short summary in localStorage so it can welcome you back.

   What it never does: send anything over the network, store what you type,
   store your email, or set cookies.
   ========================================================================== */
(function () {
  'use strict';

  var STORE_KEY = 'cortex.site.memory.v1';
  var store = {
    get: function () { try { var v = localStorage.getItem(STORE_KEY); return v ? JSON.parse(v) : null; } catch (e) { return null; } },
    set: function (o) { try { localStorage.setItem(STORE_KEY, JSON.stringify(o)); } catch (e) { /* storage blocked: memory lives for this tab only */ } },
    clear: function () { try { localStorage.removeItem(STORE_KEY); } catch (e) {} }
  };

  /* ------------------------------------------------------------------------
     Privacy filter — ported 1:1 from Sources/CortexCore/Privacy/PrivacyFilter.swift
     Same patterns, same order, same replacement tags.
     ------------------------------------------------------------------------ */
  var PATTERNS = [
    { kind: 'card',   label: 'card number',  re: /\b(?:\d{4}[ -]?){3}\d{4}\b/g, tag: '[REDACTED_CREDIT_CARD]' },
    { kind: 'ssn',    label: 'SSN',          re: /\b\d{3}[ -]?\d{2}[ -]?\d{4}\b/g, tag: '[REDACTED_SSN]' },
    { kind: 'api',    label: 'API key',      re: /(sk-[a-zA-Z0-9_-]{20,}|ghp_[a-zA-Z0-9]{36}|AKIA[0-9A-Z]{16}|xox[baprs]-[a-zA-Z0-9-]+)/g, tag: '[REDACTED_API_KEY]' },
    { kind: 'bearer', label: 'bearer token', re: /Bearer\s+([a-zA-Z0-9_\-\.]+)/gi, tag: 'Bearer [REDACTED_TOKEN]' }
  ];
  var BLOCKED_APPS = ['1password', 'bitwarden', 'keepassxc', 'keychain access', 'dashlane', 'nordpass'];

  /** Returns { text, count, kinds: {card: n…}, parts: [{t, redacted, kind}] } */
  function sanitize(input) {
    var tokens = [];
    var text = String(input == null ? '' : input);
    PATTERNS.forEach(function (p) {
      p.re.lastIndex = 0;
      text = text.replace(p.re, function () {
        var idx = tokens.length;
        tokens.push({ kind: p.kind, tag: p.tag, label: p.label });
        return '\u0001' + String.fromCharCode(65 + (idx % 26)) + idx.toString(36) + '\u0002';
      });
    });
    var parts = [], kinds = {}, out = '';
    var re = /\u0001[A-Z]([0-9a-z]+)\u0002/g, last = 0, m;
    while ((m = re.exec(text))) {
      if (m.index > last) { parts.push({ t: text.slice(last, m.index), redacted: false }); }
      var tok = tokens[parseInt(m[1], 36)];
      parts.push({ t: tok.tag, redacted: true, kind: tok.kind, label: tok.label });
      kinds[tok.kind] = (kinds[tok.kind] || 0) + 1;
      last = re.lastIndex;
    }
    if (last < text.length) parts.push({ t: text.slice(last), redacted: false });
    parts.forEach(function (p) { out += p.t; });
    return { text: out, count: tokens.length, kinds: kinds, parts: parts };
  }
  function isBlockedApp(name) {
    var n = String(name || '').toLowerCase();
    return BLOCKED_APPS.some(function (b) { return n.indexOf(b) !== -1; });
  }

  /* ------------------------------------------------------------------------
     Helpers
     ------------------------------------------------------------------------ */
  function now() { return Date.now(); }
  function clockTime(d, withSeconds) {
    var o = { hour: 'numeric', minute: '2-digit' };
    if (withSeconds) o.second = '2-digit';
    try { return new Date(d).toLocaleTimeString([], o); } catch (e) { return new Date(d).toTimeString().slice(0, 5); }
  }
  function hhmm(d) { var x = new Date(d); return pad(x.getHours()) + ':' + pad(x.getMinutes()); }
  function hhmmss(d) { var x = new Date(d); return hhmm(x) + ':' + pad(x.getSeconds()); }
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function duration(sec) {
    sec = Math.max(0, Math.round(sec));
    if (sec < 60) return sec + ' s';
    var m = Math.floor(sec / 60), s = sec % 60;
    if (m < 60) return m + ' min' + (s && m < 10 ? ' ' + s + ' s' : '');
    var h = Math.floor(m / 60); return h + ' h ' + (m % 60) + ' min';
  }
  function relDay(ts) {
    var d = new Date(ts), t = new Date();
    var start = new Date(t.getFullYear(), t.getMonth(), t.getDate()).getTime();
    if (ts >= start) return 'earlier today';
    if (ts >= start - 864e5) return 'yesterday';
    if (ts >= start - 6 * 864e5) { try { return 'on ' + d.toLocaleDateString([], { weekday: 'long' }); } catch (e) {} }
    try { return 'on ' + d.toLocaleDateString([], { day: 'numeric', month: 'long' }); } catch (e) { return 'a while ago'; }
  }
  function short(s, n) { s = String(s || '').replace(/\s+/g, ' ').trim(); return s.length > n ? s.slice(0, n - 1) + '…' : s; }
  function device() {
    var ua = navigator.userAgent || '';
    var os = /iPhone/.test(ua) ? 'an iPhone' : /iPad/.test(ua) ? 'an iPad' : /Macintosh|Mac OS X/.test(ua) ? (navigator.maxTouchPoints > 1 ? 'an iPad' : 'a Mac') :
      /Android/.test(ua) ? 'Android' : /Windows/.test(ua) ? 'Windows' : /Linux/.test(ua) ? 'Linux' : 'this device';
    var br = /Edg\//.test(ua) ? 'Edge' : /Firefox\//.test(ua) ? 'Firefox' : /Chrome\//.test(ua) ? 'Chrome' : /Safari\//.test(ua) ? 'Safari' : 'your browser';
    return { os: os, browser: br, isMac: os === 'a Mac' };
  }

  /* ------------------------------------------------------------------------
     State
     ------------------------------------------------------------------------ */
  var prev = store.get();
  var M = {
    t0: now(),
    moments: [],
    paused: false,
    redacted: 0,
    asked: 0,
    clicks: [],
    lastInput: now(),
    lastType: 0,
    lastAsk: 0,
    hiddenAt: 0,
    idleLogged: false,
    section: null,
    stint: 0,
    dwell: {},
    titles: {},
    order: [],
    started: {},
    screens: [],
    roles: [],
    faqs: [],
    joined: !!(prev && prev.joined),
    depth: 0,
    depthLogged: {},
    listeners: [],
    prev: prev,
    visits: (prev && prev.visits ? prev.visits : 0) + 1,
    state: 'Arriving',
    vel: 0
  };
  var seq = 0;

  function emit(type, data) { M.listeners.forEach(function (fn) { try { fn(type, data); } catch (e) { console.error(e); } }); }

  /**
   * Record a moment.
   * opts: { tag, raw, secrets, secure, blocked, force, quiet }
   */
  function log(kind, text, opts) {
    opts = opts || {};
    if (M.paused && !opts.force) return null;
    var m = {
      id: ++seq, t: now(), kind: kind, text: text,
      tag: opts.tag || '', raw: opts.raw || kind, secrets: opts.secrets || 0,
      secure: !!opts.secure, blocked: !!opts.blocked, section: M.section
    };
    if (m.secrets) M.redacted += m.secrets;
    M.moments.push(m);
    if (M.moments.length > 400) M.moments.shift();
    persist();
    emit('moment', m);
    return m;
  }

  function summary() {
    var read = M.order.filter(function (id) { return (M.dwell[id] || 0) >= 4; });
    var top = null, topV = 0;
    Object.keys(M.dwell).forEach(function (k) { if (M.dwell[k] > topV) { topV = M.dwell[k]; top = k; } });
    return {
      seconds: (now() - M.t0) / 1000,
      moments: M.moments.length,
      redacted: M.redacted,
      asked: M.asked,
      read: read,
      top: top, topTitle: top ? M.titles[top] : null, topSeconds: topV,
      section: M.section, sectionTitle: M.section ? M.titles[M.section] : null,
      screens: M.screens.slice(), roles: M.roles.slice(), faqs: M.faqs.slice(),
      joined: M.joined, depth: M.depth, visits: M.visits, prev: prev
    };
  }

  var persistTimer = 0;
  function persist() {
    clearTimeout(persistTimer);
    persistTimer = setTimeout(persistNow, 400);
  }
  function persistNow() {
    if (M.forgotten) return;
    var s = summary();
    var last = M.section || (prev && prev.lastSection) || null;
    store.set({
      v: 1,
      visits: M.visits,
      first: (prev && prev.first) || M.t0,
      last: now(),
      lastSection: last,
      lastSectionTitle: last ? (M.titles[last] || (prev && prev.lastSectionTitle) || null) : null,
      read: unique(((prev && prev.read) || []).concat(s.read)),
      screens: unique(((prev && prev.screens) || []).concat(M.screens)),
      roles: unique(((prev && prev.roles) || []).concat(M.roles)),
      redacted: ((prev && prev.redacted) || 0) + M.redacted,
      asked: ((prev && prev.asked) || 0) + M.asked,
      joined: M.joined,
      lastDuration: Math.round(s.seconds)
    });
  }
  function unique(a) { return a.filter(function (v, i) { return v && a.indexOf(v) === i; }); }

  /* ------------------------------------------------------------------------
     Observers
     ------------------------------------------------------------------------ */
  var PHRASE = {
    hero: 'Looked over the product.',
    ask: 'Reached the Command HUD.',
    how: 'Read how it works.',
    privacy: 'Reached the privacy playground.',
    cases: 'Started reading the use cases.',
    get: 'Looked at the download.',
    faq: 'Started on the FAQ.',
    finale: 'Found where you left off.'
  };

  function sections() { return Array.prototype.slice.call(document.querySelectorAll('[data-memory]')); }

  function currentSection() {
    var line = window.innerHeight * 0.42, found = null;
    sections().forEach(function (el) {
      var r = el.getBoundingClientRect();
      if (r.top <= line && r.bottom > line) found = el;
    });
    if (!found && window.scrollY + window.innerHeight >= document.documentElement.scrollHeight - 4) {
      var all = sections(); found = all[all.length - 1];
    }
    return found;
  }

  function tick() {
    var t = now();
    var visible = document.visibilityState === 'visible';
    var idle = (t - M.lastInput) / 1000;

    // current section + dwell
    var el = currentSection();
    var id = el ? el.getAttribute('data-memory') : null;
    if (el) M.titles[id] = el.getAttribute('data-memory-title') || id;
    if (id !== M.section) {
      if (M.section && M.stint >= 15 && !M.paused) {
        log('read', 'Spent ' + duration(M.stint) + ' in ' + M.titles[M.section] + '.', { raw: 'dwell · ' + Math.round(M.stint) + ' s' });
      }
      M.section = id; M.stint = 0;
      if (id && M.order.indexOf(id) === -1) M.order.push(id);
      emit('section', id);
    }
    if (visible && idle < 30 && id && !M.paused) {
      M.dwell[id] = (M.dwell[id] || 0) + 1;
      M.stint += 1;
      if (M.dwell[id] >= 5 && !M.started[id]) {
        M.started[id] = true;
        log('read', PHRASE[id] || ('Read ' + M.titles[id] + '.'), { raw: 'view · ' + id });
      }
    }

    // idle
    if (visible && idle > 40 && !M.idleLogged) { M.idleLogged = true; log('idle', 'Went quiet for a bit. I kept your place.', { raw: 'idle · 40 s' }); }

    // velocity decay
    M.vel *= 0.6;

    // mind state
    var st;
    if (!visible) st = 'Away';
    else if (M.paused) st = 'Paused';
    else if (idle > 25) st = 'Resting';
    else if (t - M.lastType < 4000) st = 'Testing the filter';
    else if (t - M.lastAsk < 6000) st = 'Asking';
    else if (M.vel > 1600) st = 'Skimming';
    else if (M.clicks.filter(function (c) { return t - c < 9000; }).length >= 2) st = 'Exploring';
    else if (M.stint > 8 && M.vel < 260) st = 'Deep read';
    else st = 'Browsing';
    if (st !== M.state) { M.state = st; emit('state', st); }
    emit('tick', null);
  }

  var lastY = window.scrollY, lastYT = now();
  function onScroll() {
    var t = now(), y = window.scrollY;
    var dt = Math.max(16, t - lastYT);
    var v = Math.abs(y - lastY) / dt * 1000;
    M.vel = Math.max(M.vel * 0.7, v);
    lastY = y; lastYT = t;
    M.lastInput = t; M.idleLogged = false;
    var h = document.documentElement.scrollHeight - window.innerHeight;
    var d = h > 0 ? Math.min(1, y / h) : 0;
    M.depth = Math.max(M.depth, d);
    if (d >= 0.5 && !M.depthLogged.half) { M.depthLogged.half = true; log('scroll', 'Scrolled halfway down the page.', { raw: 'scroll · 50%' }); }
    if (d >= 0.985 && !M.depthLogged.end) { M.depthLogged.end = true; log('scroll', 'Reached the bottom of the page.', { raw: 'scroll · 100%' }); }
  }

  function onInput() { M.lastInput = now(); M.idleLogged = false; }
  function onClick() { M.clicks.push(now()); if (M.clicks.length > 20) M.clicks.shift(); onInput(); }

  function onVisibility() {
    if (document.visibilityState === 'hidden') {
      M.hiddenAt = now();
      persistNow();
    } else if (M.hiddenAt) {
      var away = (now() - M.hiddenAt) / 1000;
      M.hiddenAt = 0; M.lastInput = now();
      if (away >= 8) {
        log('away', 'Stepped away for ' + duration(away) + '. Picked up where you were.', { raw: 'presence · back' });
        emit('return', { seconds: away, section: M.section, title: M.section ? M.titles[M.section] : null });
      }
    }
  }

  function onCopy(e) {
    if (M.paused) return;
    var txt = '';
    var a = document.activeElement;
    if (a && (a.tagName === 'TEXTAREA' || (a.tagName === 'INPUT' && a.type === 'text'))) {
      try { txt = a.value.substring(a.selectionStart, a.selectionEnd); } catch (err) {}
    }
    if (!txt) { try { txt = String(window.getSelection()); } catch (err) {} }
    if (!txt || (a && a.type === 'password')) return;
    var s = sanitize(txt);
    log('copy', s.count ? 'Copied something with a secret in it. I masked it before noting it.' : 'Copied a bit of text.', { tag: '“' + short(s.text, 70) + '”', raw: 'clipboard · ' + txt.length + ' chars', secrets: s.count });
  }

  /* ------------------------------------------------------------------------
     Episode export (Cortex vault format)
     ------------------------------------------------------------------------ */
  function episodeMarkdown() {
    var s = summary();
    var d = new Date(M.t0);
    var dateStr = d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());
    var lines = [];
    lines.push('# Visit · ' + dateStr + ' · ' + hhmm(M.t0) + '–' + hhmm(now()));
    lines.push('device: browser   source: cortex-os website   visit: #' + M.visits);
    lines.push('moments: ' + s.moments + '   masked: ' + s.redacted + '   sent anywhere: 0');
    if (s.read.length) lines.push('read: ' + s.read.map(function (id) { return '[[' + M.titles[id] + ']]'; }).join(' '));
    lines.push('');
    lines.push('## Moments');
    M.moments.slice(-60).forEach(function (m) {
      var t = m.text.replace(/\s+/g, ' ');
      lines.push('- ' + hhmmss(m.t) + ' ' + t + (m.tag ? ' `' + m.tag.replace(/`/g, "'") + '`' : ''));
    });
    if (!M.moments.length) lines.push('- (nothing yet)');
    return { path: 'episodes/' + dateStr + '/ep_browser_' + hhmm(M.t0).replace(':', '-') + '.md', text: lines.join('\n') };
  }

  /* ------------------------------------------------------------------------
     Public API
     ------------------------------------------------------------------------ */
  var api = {
    sanitize: sanitize,
    isBlockedApp: isBlockedApp,
    log: log,
    on: function (fn) { M.listeners.push(fn); },
    summary: summary,
    get moments() { return M.moments; },
    get state() { return M.state; },
    get paused() { return M.paused; },
    get prev() { return prev; },
    get titles() { return M.titles; },
    get dwell() { return M.dwell; },
    get order() { return M.order; },
    get startedAt() { return M.t0; },
    device: device,
    duration: duration,
    clockTime: clockTime,
    hhmm: hhmm,
    relDay: relDay,
    short: short,
    episodeMarkdown: episodeMarkdown,
    setPaused: function (p) {
      if (p) { log('pause', 'You paused me. Nothing is noted until you resume.', { raw: 'observer · paused', force: true }); M.paused = true; }
      else { M.paused = false; log('pause', 'Observing again.', { raw: 'observer · resumed' }); }
      emit('paused', M.paused);
    },
    typed: function () { M.lastType = now(); onInput(); },
    asked: function (q, src) {
      M.lastAsk = now(); M.asked += 1;
      var s = sanitize(q);
      return log('ask', 'Asked me something.', { tag: '“' + short(s.text, 80) + '”', raw: 'hud · ask', secrets: s.count });
    },
    screen: function (id, title) {
      if (M.screens.indexOf(id) === -1) M.screens.push(id);
      return log('tour', 'Opened ' + title + ' in the tour.', { raw: 'click · ' + id });
    },
    role: function (id, title) {
      if (M.roles.indexOf(id) === -1) M.roles.push(id);
      return log('case', 'Read the ' + title + ' story.', { raw: 'click · ' + id });
    },
    faq: function (q) {
      if (M.faqs.indexOf(q) === -1) M.faqs.push(q);
      return log('faq', 'Opened a question.', { tag: q, raw: 'click · faq' });
    },
    joined: function () { M.joined = true; return log('waitlist', 'Joined the waitlist. I kept the fact, not the email.', { raw: 'form · waitlist', tag: 'email → not stored' }); },
    forget: function () {
      M.forgotten = true;
      store.clear();
      prev = null; M.prev = null;
      M.moments = []; M.redacted = 0; M.asked = 0; M.dwell = {}; M.order = []; M.started = {};
      M.screens = []; M.roles = []; M.faqs = []; M.joined = false; M.depthLogged = {}; M.visits = 1; M.t0 = now();
      emit('forget', null);
      setTimeout(function () { M.forgotten = false; }, 50);
    },
    persistNow: persistNow
  };
  window.CortexMemory = api;

  /* ------------------------------------------------------------------------
     Boot
     ------------------------------------------------------------------------ */
  function boot() {
    var dev = device();
    log('arrive', 'Arrived at ' + clockTime(M.t0) + '.', { raw: 'session · start' });
    if (prev && prev.last) {
      log('arrive', 'Came back. This is visit #' + M.visits + ', and the last one was ' + relDay(prev.last) + '.', { raw: 'presence · returning' });
    }
    try {
      if (document.referrer) {
        var host = new URL(document.referrer).hostname.replace(/^www\./, '');
        if (host && host !== location.hostname) log('arrive', 'Came here from ' + host + '.', { raw: 'referrer · ' + host });
      }
    } catch (e) {}
    log('arrive', 'Reading on ' + dev.os + ', in ' + dev.browser + '.', { raw: 'device · ' + dev.browser.toLowerCase() });

    window.addEventListener('scroll', onScroll, { passive: true });
    ['pointerdown', 'keydown', 'wheel', 'touchstart'].forEach(function (ev) { window.addEventListener(ev, onInput, { passive: true }); });
    window.addEventListener('click', onClick, { passive: true });
    document.addEventListener('visibilitychange', onVisibility);
    document.addEventListener('copy', onCopy);
    window.addEventListener('pagehide', persistNow);
    setInterval(tick, 1000);
    tick();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot); else boot();
})();
