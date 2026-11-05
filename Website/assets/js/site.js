/* ==========================================================================
   Cortex OS website — interface
   ========================================================================== */
(function () {
  'use strict';

  var mem = window.CortexMemory;
  var cfg = window.CORTEX_SITE || {};
  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  var reduce = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var isMac = /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent || '');
  var TOTAL_SCREENS = 11;

  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
  function icon(name, cls) { return '<svg class="i' + (cls ? ' ' + cls : '') + '" aria-hidden="true"><use href="#i-' + name + '"/></svg>'; }
  function plural(n, one, many) { return n + ' ' + (n === 1 ? one : (many || one + 's')); }
  /* Instrument Serif's "1" reads like an "l", so Cortex's serif voice spells small counts out */
  var WORDS = ['no', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve'];
  function num(n) { return n <= 12 ? WORDS[n] : String(n); }
  function say(n, one, many) { return num(n) + ' ' + (n === 1 ? one : (many || one + 's')); }
  function cap(s) { s = String(s || ''); return s.charAt(0).toUpperCase() + s.slice(1); }
  function listJoin(a) { if (a.length <= 1) return a.join(''); return a.slice(0, -1).join(', ') + ' and ' + a[a.length - 1]; }
  function scrollToEl(el) { if (!el) return; el.scrollIntoView({ behavior: reduce ? 'auto' : 'smooth', block: 'start' }); }
  function inView(el, frac) {
    if (!el) return false;
    var r = el.getBoundingClientRect(), h = window.innerHeight;
    var vis = Math.min(r.bottom, h) - Math.max(r.top, 0);
    return vis > Math.min(r.height, h) * (frac || 0.3);
  }
  function copyText(t) {
    if (navigator.clipboard && navigator.clipboard.writeText) return navigator.clipboard.writeText(t).catch(function () { return fallbackCopy(t); });
    return Promise.resolve(fallbackCopy(t));
  }
  function fallbackCopy(t) {
    var ta = document.createElement('textarea'); ta.value = t; ta.setAttribute('readonly', ''); ta.style.position = 'fixed'; ta.style.opacity = '0';
    document.body.appendChild(ta); ta.select(); try { document.execCommand('copy'); } catch (e) {} document.body.removeChild(ta);
  }

  /* ======================================================================
     Small live bits
     ====================================================================== */
  $$('[data-modkey]').forEach(function (el) { el.textContent = isMac ? '⌘' : 'Ctrl'; });
  $$('[data-modkey-k]').forEach(function (el) { el.textContent = isMac ? '⌘ K' : 'Ctrl K'; });
  $$('[data-year]').forEach(function (el) { el.textContent = new Date().getFullYear(); });
  var TODAY_ISO = (function (d) { return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); })(new Date());
  (function () {
    var d = new Date();
    $$('[data-today]').forEach(function (el) { el.textContent = TODAY_ISO; });
    $$('[data-today-long]').forEach(function (el) { try { el.textContent = d.toLocaleDateString([], { weekday: 'long', day: 'numeric', month: 'long' }); } catch (e) { el.textContent = 'today'; } });
  })();
  function tickClock() {
    var d = new Date(), s;
    try {
      s = d.toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short' }) + '  ' + d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
    } catch (e) { s = d.toTimeString().slice(0, 5); }
    $$('[data-live-clock]').forEach(function (el) { el.textContent = s.replace(',', ''); });
  }
  tickClock(); setInterval(tickClock, 15000);

  /* nav */
  var nav = $('#nav');
  window.addEventListener('scroll', function () { nav.classList.toggle('is-scrolled', window.scrollY > 8); }, { passive: true });
  var NAVMAP = { hero: '#tour', how: '#how', privacy: '#privacy', cases: '#use-cases', faq: '#faq' };

  /* ======================================================================
     Toasts
     ====================================================================== */
  var toasts = $('#toasts');
  function toast(o) {
    var el = document.createElement('div');
    el.className = 'toast'; el.setAttribute('role', 'status');
    var h = '<header>' + '<svg class="mk" aria-hidden="true"><use href="#mark"/></svg>' +
      '<div><b>' + esc(o.title) + '</b>' + (o.sub ? '<small>' + esc(o.sub) + '</small>' : '') + '</div>' +
      '<button class="x" type="button" aria-label="Dismiss">' + icon('x') + '</button></header>';
    if (o.msg) h += '<p class="msg">' + esc(o.msg) + '</p>';
    if (o.items && o.items.length) {
      h += '<ul>' + o.items.map(function (it) { return '<li><span class="sq">' + icon(it.icon) + '</span><span>' + esc(it.text) + '</span></li>'; }).join('') + '</ul>';
    }
    if (o.actions && o.actions.length) {
      h += '<div class="acts">' + o.actions.map(function (a, i) { return '<button type="button" class="btn ' + (i === 0 ? 'btn-ink' : 'btn-quiet') + '" data-i="' + i + '">' + esc(a.label) + (a.arrow ? ' ' + icon('arrow') : '') + '</button>'; }).join('') + '</div>';
    }
    el.innerHTML = h;
    function close() { el.classList.add('out'); setTimeout(function () { el.remove(); }, 300); }
    el.querySelector('.x').addEventListener('click', close);
    $$('.acts button', el).forEach(function (b) {
      b.addEventListener('click', function () { var a = o.actions[+b.getAttribute('data-i')]; if (a.fn) a.fn(); close(); });
    });
    toasts.appendChild(el);
    if (o.timeout) setTimeout(close, o.timeout);
    return { close: close };
  }

  /* ======================================================================
     Memory rail
     ====================================================================== */
  var rail = $('#rail'), scrim = $('.rail-scrim'), railList = $('#railList');
  function openRail() {
    rail.classList.add('is-open'); scrim.classList.add('is-open'); rail.setAttribute('aria-hidden', 'false');
    $$('[data-open-rail]').forEach(function (b) { b.setAttribute('aria-expanded', 'true'); });
    hideNoted();
    if (!railOpenedOnce) { railOpenedOnce = true; mem.log('rail', 'Opened my notes on your visit.', { raw: 'click · menu bar' }); }
  }
  function closeRail() {
    rail.classList.remove('is-open'); scrim.classList.remove('is-open'); rail.setAttribute('aria-hidden', 'true');
    $$('[data-open-rail]').forEach(function (b) { b.setAttribute('aria-expanded', 'false'); });
  }
  var railOpenedOnce = false;
  function toggleRail(e) { if (e) e.stopPropagation(); rail.classList.contains('is-open') ? closeRail() : openRail(); }
  $$('[data-open-rail]').forEach(function (b) { b.addEventListener('click', toggleRail); });
  $$('[data-jump-finale]').forEach(function (b) { b.addEventListener('click', function () { closeRail(); scrollToEl($('#left-off')); }); });

  /* "Noted" ticker beside the status item */
  var noted = $('#noted'), notedText = $('#notedText'), statusItem = $('#statusItem'), notedTimer = 0;
  function hideNoted() { noted.classList.remove('show'); }
  function showNoted(m) {
    statusItem.classList.remove('fire'); void statusItem.offsetWidth; statusItem.classList.add('fire');
    if (rail.classList.contains('is-open')) return;
    notedText.innerHTML = '<b>Noted</b> ' + esc(m.text.replace(/\.$/, ''));
    noted.classList.add('show');
    clearTimeout(notedTimer); notedTimer = setTimeout(hideNoted, 2800);
  }
  $$('[data-close-rail]').forEach(function (b) { b.addEventListener('click', closeRail); });
  document.addEventListener('click', function (e) { if (rail.classList.contains('is-open') && !rail.contains(e.target) && !e.target.closest('[data-open-rail]')) closeRail(); });

  function momentLi(m, fresh) {
    var li = document.createElement('li');
    li.className = 'm' + (m.secrets || m.secure || m.blocked ? ' secret' : '') + (fresh ? ' is-new' : '');
    li.innerHTML = '<time>' + mem.hhmm(m.t) + '</time><span class="node"></span><div><p>' + esc(m.text) + '</p>' + (m.tag ? '<span class="tag">' + esc(m.tag) + '</span>' : '') + '</div>';
    return li;
  }
  function renderRailAll() {
    railList.innerHTML = '';
    var ms = mem.moments.slice(-80);
    if (!ms.length) { railList.innerHTML = '<li class="rail-empty">Nothing noted yet.</li>'; return; }
    for (var i = ms.length - 1; i >= 0; i--) railList.appendChild(momentLi(ms[i], false));
  }
  function addRail(m) {
    var empty = railList.querySelector('.rail-empty'); if (empty) empty.remove();
    railList.insertBefore(momentLi(m, true), railList.firstChild);
    while (railList.children.length > 80) railList.removeChild(railList.lastChild);
    $('#railLog').scrollTop = 0;
  }
  function renderCounts() {
    var s = mem.summary();
    $$('[data-count="moments"]').forEach(function (el) { el.textContent = s.moments; });
    $$('[data-count="redacted"]').forEach(function (el) { el.textContent = s.redacted; });
    var since = $('#railSince'); if (since) since.textContent = mem.duration(s.seconds);
    var fl = $('#footLedger');
    if (fl) fl.textContent = 'This page made no third-party requests, and kept ' + plural(s.moments, 'moment') + ' about your visit in your browser. None of them left it.';
  }
  function renderMindbar() {
    var bar = $('#mindbar'), d = mem.dwell, ord = mem.order;
    var segs = ord.filter(function (id) { return d[id] > 0; });
    if (bar.children.length !== segs.length) bar.innerHTML = segs.map(function () { return '<i></i>'; }).join('');
    segs.forEach(function (id, i) { var el = bar.children[i]; el.style.flexGrow = d[id]; el.title = (mem.titles[id] || id) + ' · ' + mem.duration(d[id]); });
  }
  var pauseBtn = $('#pauseBtn');
  pauseBtn.addEventListener('click', function () { mem.setPaused(!mem.paused); });
  function renderState() {
    $('#railState').textContent = mem.paused ? 'Paused' : mem.state;
    var paused = mem.paused;
    document.body.classList.toggle('is-paused', paused);
    $('#railSub').textContent = paused ? 'Paused · nothing is being noted' : mem.duration((Date.now() - mem.startedAt) / 1000) + ' · this tab · nothing sent';
    pauseBtn.setAttribute('aria-checked', paused ? 'false' : 'true');
    var s = mem.summary(), rp = $('#railResume');
    if (rp) {
      if (s.moments < 5 || !s.sectionTitle) rp.textContent = 'You just arrived. I\'ll keep your place as you read.';
      else rp.textContent = 'You\'re in ' + s.sectionTitle + (s.redacted ? ', and ' + say(s.redacted, 'secret') + (s.redacted > 1 ? ' were' : ' was') + ' masked along the way.' : '.') + (s.joined ? '' : ' Next: join the waitlist.');
    }
  }

  function pulseMark() {}
  var caption = null;

  /* ======================================================================
     Privacy pipeline — every moment runs through it
     ====================================================================== */
  var pipe = $('#pipe'), stages = $$('.stage', pipe), spark = $('#pipeSpark');
  var pipeTimer = [];
  function runPipeline(m) {
    pipeTimer.forEach(clearTimeout); pipeTimer = [];
    var texts = [
      m.raw,
      m.secure ? 'secure field · keys dropped' : 'not a secure field',
      m.blocked ? 'blocked app · observer paused' : 'app allowed',
      m.secrets ? plural(m.secrets, 'secret') + ' masked' : 'nothing to mask',
      m.secure ? '[Secure Input Focused]' : m.blocked ? 'nothing written' : '“' + mem.short(m.text, 46) + '”'
    ];
    var stopAt = m.secure ? 1 : m.blocked ? 2 : 4;
    var hitAt = m.secure ? 1 : m.blocked ? 2 : (m.secrets ? 3 : -1);
    stages.forEach(function (s) { s.classList.remove('lit', 'hit'); $('[data-now]', s).textContent = '—'; });
    var animate = !reduce && inView(pipe, 0.2);
    var step = animate ? 300 : 0;
    var line = $('.pipe-line', pipe).getBoundingClientRect();
    var vertical = window.innerWidth <= 880;
    for (var i = 0; i <= stopAt; i++) {
      (function (i) {
        pipeTimer.push(setTimeout(function () {
          var s = stages[i];
          s.classList.add(i === hitAt ? 'hit' : 'lit');
          $('[data-now]', s).textContent = texts[i];
          if (animate) {
            var d = $('.dot', s).getBoundingClientRect();
            var x = d.left + d.width / 2 - line.left - 5, y = d.top + d.height / 2 - line.top - 5 + 4;
            spark.style.transition = 'transform .28s cubic-bezier(.3,.7,.3,1), opacity .2s ease';
            spark.style.opacity = '1';
            spark.style.transform = vertical ? 'translate(-4px,' + y + 'px)' : 'translate(' + x + 'px,0)';
          }
        }, i * step));
      })(i);
    }
    for (var j = stopAt + 1; j < stages.length; j++) $('[data-now]', stages[j]).textContent = 'not reached';
    if (animate) pipeTimer.push(setTimeout(function () { spark.style.opacity = '0'; }, (stopAt + 1) * step + 500));
  }

  /* ======================================================================
     Command HUD
     ====================================================================== */
  var SRC = { visit: ['Your visit', 'visit'], demo: ["Alex's Mac · demo", ''], docs: ['Cortex docs', 'docs'] };

  var KB = [
    /* ----- Alex's demo day ----- */
    { id: 'tracking', src: 'demo', icon: 'search', title: 'Where did I put the tracking link from 3 PM?', sub: "From Alex's demo day",
      k: ['tracking', 'tracking link', 'link from', '3 pm', '3pm', 'ups', 'package', 'shipment', 'where did i put'],
      a: 'You pasted it into Slack #ops at 3:14 PM, during the design review with Priya. It came from the UPS email in Gmail.',
      n: 3, chip: 'ups.com/track?tracknum=1Z999AA10123456784', acts: [{ label: 'Copy', copy: 'https://www.ups.com/track?tracknum=1Z999AA10123456784' }, { label: 'See it in Recall', tour: 'recall' }] },
    { id: 'promises', src: 'demo', icon: 'mic', title: 'What did I promise in meetings this week?', sub: "From Alex's demo day",
      k: ['promise', 'promised', 'commitment', 'committed', 'meetings this week', 'owe', 'action item', 'follow up', 'follow-up'],
      a: 'Seven commitments across four meetings. Due first: send the revised onboarding deck to Priya by Thursday. You said it at 23:18 into the design review.',
      n: 7, acts: [{ label: 'Open Meetings', tour: 'meetings' }] },
    { id: 'invoice', src: 'demo', icon: 'sparkles', title: 'Turn "invoice rows" into an agent', sub: 'Repeated 14× today · saves ~38 min',
      k: ['invoice', 'agent', 'automate', 'automation', 'xero', 'sheets', 'repeat', 'repetitive'],
      a: "You've moved invoice rows from Sheets into Xero 14 times today. The agent has matched you on 41 of 50 runs in shadow mode. At 98% agreement it can start drafting for your one-click approval.",
      n: 126, acts: [{ label: 'Open Agents', tour: 'agents' }] },
    { id: 'pr142', src: 'demo', icon: 'branch', title: 'Everything about PR #142', sub: 'Code, review comments, the failing test',
      k: ['pr', '142', 'pull request', 'failing test', 'unit test', 'executesearch', 'review comments'],
      a: 'PR #142 had one failing test, testEmptyQueryClears. The guard in executeSearch() returns before clearing results. Clear searchResults before the early return and it passes.',
      n: 9, acts: [{ label: 'Open Now', tour: 'now' }] },
    { id: 'friday', src: 'demo', icon: 'history', title: "Resume Friday's workspace", sub: '6 tabs, 2 windows and the terminal',
      k: ['friday', 'workspace', 'restore', 'tabs'],
      a: 'Friday ended in Xcode with 6 tabs, 2 windows and a terminal open on the cortex repo. Two draft emails to Acme Corp are still waiting for review.',
      n: 14, acts: [{ label: 'Open Timeline', tour: 'timeline' }] },
    { id: 'whisper', src: 'demo', icon: 'route', title: 'What broke WhisperKit on Tuesday?', sub: 'A debug chain from the Journal',
      k: ['whisperkit', 'whisper', 'crash', 'crashed', 'bug', 'broke', '48 khz', 'debug'],
      a: 'It crashed on 48 kHz audio fed into a converter built for 16 kHz. You read two docs pages, rebuilt the converter from the buffer\'s real format, and all 19 tests passed 18 minutes later.',
      n: 8, acts: [{ label: 'Open Journal', tour: 'journal' }] },
    { id: 'week', src: 'demo', icon: 'chart', title: 'Where did my week go?', sub: "From Alex's demo week",
      k: ['week go', 'my week', 'hours', 'deep work', 'productive', 'productivity', 'insight'],
      a: '35.4 hours: 18.4 of deep work, 11 of communication and 6 of friction. Your deep work happens before lunch, and meetings after 2 PM cost about 40 minutes of ramp-up each.',
      n: 1912, acts: [{ label: 'Open Insights', tour: 'insights' }] },

    /* ----- this visit ----- */
    { id: 'v-leftoff', src: 'visit', icon: 'history', title: 'Where did I leave off?', sub: 'Built from your visit',
      k: ['where did i leave', 'left off', 'where was i', 'where i was', 'resume', 'pick up', 'last time'], dyn: ansLeftOff },
    { id: 'v-read', src: 'visit', icon: 'eye', title: 'What have I read so far?', sub: 'Built from your visit',
      k: ['what have i read', 'what did i read', 'read so far', 'have i seen', 'what did i see', 'history', 'what have i done', 'what did i do'], dyn: ansRead },
    { id: 'v-time', src: 'visit', icon: 'hourglass', title: 'How long have I been here?', sub: 'Built from your visit',
      k: ['how long', 'time spent', 'been here', 'minutes'], dyn: ansTime },
    { id: 'v-redact', src: 'visit', icon: 'shield', title: 'What have you masked?', sub: 'Built from your visit',
      k: ['masked', 'redact', 'redacted', 'secrets', 'leak', 'leaked'], dyn: ansRedact },
    { id: 'v-know', src: 'visit', icon: 'user', title: 'What do you know about me?', sub: 'Everything this page noted',
      k: ['about me', 'know about', 'tracking me', 'watching me', 'spying', 'creepy', 'my data', 'cookies', 'analytics'], dyn: ansKnow },
    { id: 'v-forget', src: 'visit', icon: 'trash', title: 'Forget my visit', sub: 'Clears this page\'s memory of you',
      k: ['forget', 'delete my', 'erase', 'clear my', 'wipe'], dyn: function () { return { a: 'I can forget everything about this visit, here and in this browser\'s storage. Want me to?', n: mem.summary().moments, acts: [{ label: 'Forget my visit', forget: true }] }; } },

    /* ----- docs ----- */
    { id: 'd-what', src: 'docs', icon: 'sparkles', title: 'What is Cortex OS?', sub: 'In one breath',
      k: ['what is cortex', 'what is this', 'what does it do', 'what does cortex', 'explain', 'second brain'],
      a: 'A second brain for your Mac. It remembers what you saw, said, copied and decided, filters every secret before anything is written, and turns your day into searchable memory, caught commitments, debug chains and agents for the loops you repeat.', n: 6, acts: [{ label: 'Take the tour', href: '#tour' }] },
    { id: 'd-never', src: 'docs', icon: 'shield', title: 'What will Cortex never record?', sub: 'From the docs',
      k: ['never record', 'never see', 'password', 'passwords', 'secure field', '1password', 'bitwarden', 'banking', 'bank', 'blocked', 'exclude', 'blacklist', 'private'],
      a: 'Anything typed into password or secure fields, and anything in 1Password, Bitwarden, KeePassXC, Keychain Access, Dashlane or NordPass, plus any app or site you add. Card numbers, SSNs, API keys and bearer tokens are masked before they\'re written.', n: 3, acts: [{ label: 'Try it in the playground', href: '#privacy' }] },
    { id: 'd-local', src: 'docs', icon: 'lock', title: 'Does anything leave my Mac?', sub: 'From the docs',
      k: ['leave my mac', 'cloud', 'server', 'upload', 'sent to', 'send my', 'on-device', 'on device', 'local', 'third party', 'third-party'],
      a: 'Nothing raw. Capture, filtering, transcription, indexing and search all run on your Mac. Only your cleaned memory syncs, as Markdown, to a private GitHub repository you own.', n: 2, acts: [{ label: 'Read the FAQ', faq: 'Does anything leave my Mac?' }] },
    { id: 'd-perm', src: 'docs', icon: 'cmd', title: 'Why does it need these permissions?', sub: 'From the docs',
      k: ['permission', 'permissions', 'accessibility', 'screen recording', 'input monitoring', 'microphone', 'tcc'],
      a: 'Accessibility reads labels and on-screen text. Input Monitoring notices clicks, typing rhythm and scrolling, never secure fields. Screen Recording grabs small crops only when an app can\'t be read any other way. The microphone is for meetings.', n: 4, acts: [{ label: 'Read the FAQ', faq: 'Why does it need Accessibility, Input Monitoring and Screen Recording?' }] },
    { id: 'd-store', src: 'docs', icon: 'db', title: 'Where is my memory stored?', sub: 'From the docs',
      k: ['stored', 'storage', 'store', 'markdown', 'github', 'vault', 'obsidian', 'export', 'files', 'own my data'],
      a: 'In plain Markdown, in a vault you own: episodes, playbooks, daily digests and analytics, with Obsidian-style links. It syncs to a private GitHub repo, append-only, so several Macs can share it without conflicts.', n: 4, acts: [{ label: 'See the Vault', tour: 'vault' }] },
    { id: 'd-get', src: 'docs', icon: 'download', title: 'How do I get it?', sub: 'Download & waitlist',
      k: ['download', 'dmg', 'get it', 'install', 'waitlist', 'wait list', 'beta', 'release', 'launch', 'when', 'available', 'price', 'pricing', 'cost', 'buy'],
      dyn: function () {
        if (cfg.downloadUrl) return { a: 'Cortex OS ' + (cfg.version || '') + ' is ready for ' + (cfg.minimumMacOS || 'macOS 14 or later') + '. Download the .dmg and drag Cortex into Applications.', n: 1, acts: [{ label: 'Download for macOS', href: '#get' }] };
        return { a: 'The Mac build isn\'t public yet. Join the waitlist and the .dmg will come to your inbox as soon as it\'s ready.', n: 1, acts: [{ label: 'Join the waitlist', href: '#get' }] };
      } },
    { id: 'd-req', src: 'docs', icon: 'monitor', title: 'What do I need to run it?', sub: 'From the docs',
      k: ['requirement', 'requirements', 'macos', 'sonoma', 'sequoia', 'version', 'intel', 'apple silicon', 'm1', 'm2', 'm3', 'windows', 'linux'],
      a: 'A Mac running macOS 14 Sonoma or later. A GitHub account is optional, for syncing your vault. Cortex is Mac-only.', n: 1, acts: [{ label: 'Join the waitlist', href: '#get' }] },
    { id: 'd-lang', src: 'docs', icon: 'wave', title: 'Which languages does it transcribe?', sub: 'From the docs',
      k: ['language', 'languages', 'hindi', 'spanish', 'transcribe', 'transcription', 'multilingual'],
      a: 'More than 99, with automatic language detection. Meetings are transcribed on your Mac with WhisperKit, so audio never leaves it.', n: 1 },
    { id: 'd-perf', src: 'docs', icon: 'bolt', title: 'Will it slow my Mac down?', sub: 'From the docs',
      k: ['slow', 'cpu', 'battery', 'performance', 'fast', 'heavy', 'resources', 'ram'],
      a: 'It\'s built to stay out of the way. It reads the accessibility tree first, under 0.2 ms per element, captures screen crops only when it must, and writes in batches every 250 ms.', n: 3, acts: [{ label: 'Read the FAQ', faq: 'Will it slow my Mac down?' }] },
    { id: 'd-agents', src: 'docs', icon: 'sparkles', title: 'Can Cortex do things for me?', sub: 'From the docs',
      k: ['do things', 'act on my behalf', 'autonomous', 'shadow', 'supervised', 'graduate'],
      a: 'Yes, once it has earned it. A new agent shadows you without acting, graduates to drafting for your one-click approval at 98% agreement over 50 runs, and only then can run on its own, alerting you on exceptions.', n: 50, acts: [{ label: 'Open Agents', tour: 'agents' }] },
    { id: 'd-offline', src: 'docs', icon: 'offline', title: 'Does it work offline?', sub: 'From the docs',
      k: ['offline', 'internet', 'no wifi', 'airplane'],
      a: 'Yes. Everything runs on your Mac. Vault changes wait locally and push together when you\'re back online.', n: 1 }
  ];
  var KBI = {}; KB.forEach(function (e) { KBI[e.id] = e; });

  function ansLeftOff() {
    var s = mem.summary(), prev = s.prev;
    if (prev && prev.lastSectionTitle && s.seconds < 90) {
      return { a: 'Last visit, ' + mem.relDay(prev.last) + ', you stopped at ' + prev.lastSectionTitle + '.' + (prev.joined ? ' You\'re already on the waitlist.' : ' You hadn\'t joined the waitlist yet.'), n: 3, acts: prev.lastSection ? [{ label: 'Take me back', section: prev.lastSection }] : [] };
    }
    if (s.moments < 6 || !s.sectionTitle) return { a: 'You\'ve only just arrived, so there isn\'t much to resume yet. Look around and ask me again.', n: s.moments };
    var before = s.read.filter(function (id) { return id !== s.section; }).map(function (id) { return mem.titles[id]; });
    var t = 'You\'re in ' + s.sectionTitle + '.';
    if (before.length) t += ' Before that you read ' + listJoin(before) + '.';
    if (s.redacted) t += ' You tried to leak ' + say(s.redacted, 'secret') + ', and every one was masked.';
    t += s.joined ? ' You\'re on the waitlist.' : ' Next step: join the waitlist.';
    return { a: t, n: s.moments, acts: s.joined ? [] : [{ label: 'Join the waitlist', href: '#get' }] };
  }
  function ansRead() {
    var s = mem.summary();
    if (!s.read.length) return { a: 'Nothing for long enough to count yet. I note a part once you\'ve spent a few seconds on it.', n: s.moments };
    var parts = s.read.map(function (id) { return mem.titles[id] + ' (' + mem.duration(mem.dwell[id]) + ')'; });
    var t = 'You\'ve read ' + listJoin(parts) + '.';
    if (s.screens.length) t += ' In the tour you opened ' + num(s.screens.length) + ' of the eleven screens.';
    return { a: t, n: s.moments };
  }
  function ansTime() {
    var s = mem.summary();
    return { a: 'You\'ve been here ' + mem.duration(s.seconds) + (s.topTitle ? ', most of it in ' + s.topTitle + ' (' + mem.duration(s.topSeconds) + ').' : '.'), n: s.moments };
  }
  function ansRedact() {
    var s = mem.summary();
    if (!s.redacted) return { a: 'Nothing to mask yet. Paste a fake key into the privacy playground and watch what gets written.', n: 0, acts: [{ label: 'Open the playground', href: '#privacy' }] };
    return { a: cap(say(s.redacted, 'secret')) + ' masked so far. None of them were written down, even here. The rail shows the masked versions only.', n: s.redacted };
  }
  function ansKnow() {
    var s = mem.summary(), dev = mem.device();
    var t = 'Only what happened on this page. You arrived at ' + mem.clockTime(mem.startedAt) + ' on ' + dev.os + ' in ' + dev.browser + ', and you\'ve spent ' + mem.duration(s.seconds) + (s.topTitle ? ', mostly in ' + s.topTitle : '') + '. I don\'t know your name or your email, and nothing has left this browser.';
    return { a: t, n: s.moments, acts: [{ label: 'Forget my visit', forget: true }] };
  }

  function score(q, e) {
    var sc = 0;
    e.k.forEach(function (k) { if (q.indexOf(k) !== -1) sc += k.length + (k.indexOf(' ') !== -1 ? 4 : 0); });
    if (e.title.toLowerCase().replace(/[?"]/g, '') === q.replace(/[?"]/g, '').trim()) sc += 100;
    return sc;
  }
  function findAnswer(q) {
    var nq = ' ' + q.toLowerCase().replace(/[’']/g, "'").replace(/\s+/g, ' ') + ' ';
    var best = null, bs = 0;
    KB.forEach(function (e) { var s = score(nq, e); if (s > bs) { bs = s; best = e; } });
    return bs >= 3 ? best : null;
  }

  function Hud(root) {
    this.root = root;
    this.input = $('.hud-input', root);
    this.ans = $('.hud-ans', root);
    this.text = $('.hud-text', root);
    this.stat = $('.hud-stat', root);
    this.src = $('.src', root);
    this.acts = $('.hud-acts', root);
    this.list = $('.hud-list', root);
    this.active = -1;
    this.items = [];
    this.typing = 0;
    this.renderSuggestions(['v-leftoff', 'tracking', 'd-never', 'promises']);
    var self = this;
    this.input.addEventListener('keydown', function (e) {
      if (e.key === 'ArrowDown') { e.preventDefault(); self.move(1); }
      else if (e.key === 'ArrowUp') { e.preventDefault(); self.move(-1); }
      else if (e.key === 'Enter') {
        e.preventDefault();
        var v = self.input.value.trim();
        if (v) self.ask(v); else if (self.active >= 0) self.ask(self.items[self.active].title, self.items[self.active]);
      }
    });
    this.input.addEventListener('input', function () { self.active = -1; self.paint(); });
  }
  Hud.prototype.renderSuggestions = function (ids) {
    var self = this;
    this.items = ids.map(function (id) { return KBI[id]; }).filter(Boolean);
    this.list.innerHTML = this.items.map(function (e, i) {
      return '<button type="button" class="hud-row" role="option" data-i="' + i + '"><span class="sq">' + icon(e.icon) + '</span><span><b>' + esc(e.title) + '</b><small>' + esc(e.sub) + '</small></span><span class="src ' + SRC[e.src][1] + '">' + esc(SRC[e.src][0]) + '</span></button>';
    }).join('');
    $$('.hud-row', this.list).forEach(function (b) {
      b.addEventListener('click', function () { var e = self.items[+b.getAttribute('data-i')]; self.ask(e.title, e); });
      b.addEventListener('mouseenter', function () { self.active = +b.getAttribute('data-i'); self.paint(); });
    });
    this.active = -1; this.paint();
  };
  Hud.prototype.move = function (d) { var n = this.items.length; if (!n) return; this.active = (this.active + d + n) % n; this.paint(); };
  Hud.prototype.paint = function () { var a = this.active; $$('.hud-row', this.list).forEach(function (b, i) { b.classList.toggle('is-active', i === a); b.setAttribute('aria-selected', i === a ? 'true' : 'false'); }); };
  Hud.prototype.ask = function (q, entry, opts) {
    opts = opts || {};
    var t0 = performance.now();
    var e = entry || findAnswer(q);
    this.input.value = q;
    if (!opts.silent) mem.asked(q);
    var r;
    if (!e) {
      r = { a: 'I couldn\'t find that in your visit, the docs or Alex\'s demo day. Try "where did I leave off?" or "what will Cortex never record?"', n: 0, src: 'docs' };
    } else {
      r = e.dyn ? e.dyn() : { a: e.a, n: e.n, acts: e.acts, chip: e.chip };
      r.src = e.src;
    }
    var ms = Math.max(0.01, (performance.now() - t0) / 1000);
    this.ans.hidden = false;
    this.stat.textContent = (r.n ? plural(r.n, 'moment') + ' · ' : '') + ms.toFixed(2) + ' s · in your browser';
    this.src.className = 'src ' + SRC[r.src][1];
    this.src.textContent = SRC[r.src][0];
    this.typeOut(r.a, function () { this.renderActs(r); }.bind(this), opts.fast);
    var rest = KB.filter(function (x) { return !e || x.id !== e.id; });
    var pick = ['v-leftoff', 'tracking', 'd-never', 'promises', 'd-get', 'invoice', 'v-know', 'd-store'].filter(function (id) { return !e || id !== e.id; }).slice(0, 3);
    this.renderSuggestions(pick);
    pulseMark(true);
  };
  Hud.prototype.typeOut = function (txt, done, fast) {
    var el = this.text, self = this;
    clearInterval(this.typing);
    this.acts.innerHTML = '';
    if (reduce || fast) { el.textContent = txt; done(); return; }
    var i = 0, step = Math.max(1, Math.round(txt.length / 70));
    el.innerHTML = '<span></span><span class="tw-caret"></span>';
    var span = el.firstChild;
    this.typing = setInterval(function () {
      i = Math.min(txt.length, i + step);
      span.textContent = txt.slice(0, i);
      if (i >= txt.length) { clearInterval(self.typing); el.textContent = txt; done(); }
    }, 16);
  };
  Hud.prototype.renderActs = function (r) {
    var self = this, html = '';
    if (r.chip) html += '<span class="chip-link">' + icon('link') + esc(r.chip) + '</span>';
    (r.acts || []).forEach(function (a, i) { html += '<button type="button" class="btn ' + (i === 0 ? 'btn-ink' : 'btn-paper') + ' btn-sm" data-a="' + i + '">' + esc(a.label) + '</button>'; });
    this.acts.innerHTML = html;
    $$('[data-a]', this.acts).forEach(function (b) {
      b.addEventListener('click', function () {
        var a = r.acts[+b.getAttribute('data-a')];
        if (a.copy) { copyText(a.copy); b.textContent = 'Copied'; return; }
        if (a.forget) { forgetVisit(); return; }
        closeHud();
        if (a.tour) { goScreen(a.tour, true); scrollToEl($('#tour')); }
        else if (a.href) scrollToEl($(a.href));
        else if (a.section) scrollToEl($('[data-memory="' + a.section + '"]'));
        else if (a.faq) openFaq(a.faq);
      });
    });
  };

  var heroHud = new Hud($('#heroHud'));
  var overlay = $('#hudOverlay');
  var overlayHud = new Hud($('.hud', overlay));
  var lastFocus = null;
  function openHud(q) {
    lastFocus = document.activeElement;
    overlay.classList.add('is-open'); overlay.setAttribute('aria-hidden', 'false');
    closeRail();
    setTimeout(function () { overlayHud.input.focus(); overlayHud.input.select(); }, 30);
    if (q) overlayHud.ask(q);
  }
  function closeHud() {
    if (!overlay.classList.contains('is-open')) return;
    overlay.classList.remove('is-open'); overlay.setAttribute('aria-hidden', 'true');
    if (lastFocus && lastFocus.focus) lastFocus.focus({ preventScroll: true });
  }
  overlay.addEventListener('mousedown', function (e) { if (e.target === overlay) closeHud(); });
  $$('[data-close-hud]').forEach(function (b) { b.addEventListener('click', closeHud); });
  $$('[data-ask]').forEach(function (b) { b.addEventListener('click', function () { openHud(b.getAttribute('data-ask')); }); });

  function typingTarget(el) { return el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.isContentEditable); }
  document.addEventListener('keydown', function (e) {
    var k = e.key;
    if ((e.metaKey || e.ctrlKey) && (k === 'k' || k === 'K')) { e.preventDefault(); overlay.classList.contains('is-open') ? closeHud() : openHud(); return; }
    if (k === 'Escape') { closeHud(); closeRail(); $('#companion').classList.contains('is-open') && toggleCompanion(false); return; }
    if (k === '/' && !typingTarget(document.activeElement) && !e.metaKey && !e.ctrlKey) { e.preventDefault(); openHud(); return; }
    if (!e.metaKey && !e.ctrlKey && !e.altKey && !typingTarget(document.activeElement) && /^[1-9]$/.test(k) && inView($('#tourStage'), 0.35)) {
      var sc = SCREENS.filter(function (s) { return s.key === k; })[0];
      if (sc) { e.preventDefault(); goScreen(sc.id, true); }
    }
  });

  /* hero auto-demo: types Alex's question once, unless you got there first */
  var heroTouched = false;
  heroHud.input.addEventListener('focus', function () { heroTouched = true; });
  function heroDemo() {
    if (heroTouched) return;
    var q = 'where did I put the tracking link from 3 PM?';
    if (reduce) { heroHud.ask(q, KBI.tracking, { silent: true, fast: true }); heroHud.input.value = ''; return; }
    var i = 0;
    var iv = setInterval(function () {
      if (heroTouched) { clearInterval(iv); heroHud.input.value = ''; return; }
      i++; heroHud.input.value = q.slice(0, i);
      if (i >= q.length) {
        clearInterval(iv);
        setTimeout(function () {
          if (heroTouched) return;
          heroHud.ask(q, KBI.tracking, { silent: true });
          setTimeout(function () { if (!heroTouched && document.activeElement !== heroHud.input) { heroHud.input.value = ''; } }, 2600);
        }, 380);
      }
    }, 38);
  }

  /* ======================================================================
     TOUR
     ====================================================================== */
  var SCREENS = [
    { id: 'now', key: '1', name: 'Now', title: 'Know where your head is at.', text: 'Your mind state, what you were doing before the interruption, and the one thing Cortex thinks it can take off your plate. Tick off a commitment, or let it auto-fill those invoice rows.' },
    { id: 'recall', key: '2', name: 'Recall', title: 'Ask for it the way you remember it.', text: 'Search everything you saw, said, copied or downloaded, in plain language. Answers come back with the moments they came from. Click a result to open that moment.' },
    { id: 'timeline', key: '3', name: 'Timeline', title: 'Scrub back through your day.', text: 'Every app, meeting and episode on one strip. Drag across the day to see exactly what was happening at any minute.' },
    { id: 'agents', key: '4', name: 'Agents', title: 'Hand off the loops you repeat.', text: 'Cortex spots workflows you do over and over, writes them up as a playbook, and lets an agent shadow you until it has earned the job. Click a candidate to see its pipeline.' },
    { id: 'meetings', key: '5', name: 'Meetings', title: 'Every promise, caught as it\'s made.', text: 'Calls are transcribed on your Mac. When someone commits to something, Cortex notes who, what and by when, ready to copy or send to Linear.' },
    { id: 'journal', key: '6', name: 'Journal', title: 'See how a problem got solved.', text: 'Cortex links the error, the pages you read and the fix into one chain, so next time you, or a teammate, can skip straight to the answer.' },
    { id: 'insights', key: '7', name: 'Insights', title: 'Learn when you do your best work.', text: 'Your cognitive rhythm across the week, where the hours went, what you shipped, and which topics you keep looking up.' },
    { id: 'calendar', key: '8', name: 'Calendar', title: 'Your day, with the follow-ups already on it.', text: 'Meetings, todos and the commitments you made in them, in one agenda, with reminders that know where each item came from.' },
    { id: 'privacy', key: '', name: 'Privacy', title: 'Secrets never touch the disk.', text: 'Three filters run before anything is written: secure fields, blocked apps and sites, and a scrubber for keys, cards and tokens. Flip the never-observe switches.' },
    { id: 'vault', key: '', name: 'Vault', title: 'Your memory is Markdown you own.', text: 'Episodes, playbooks and daily digests in a private GitHub repo. Append-only, Obsidian-ready, and readable without Cortex.' },
    { id: 'settings', key: '9', name: 'Settings', title: 'You decide what it sees.', text: 'Turn each source on or off, choose where your vault lives and how often it syncs, and set your shortcuts.' }
  ];
  var current = 'now';
  var deskEl = $('#desk'), stage = $('#tourStage'), scroller = $('#tourScroller');
  var benefitsEl = $('#benefits');

  function goScreen(id, user) {
    var sc = SCREENS.filter(function (s) { return s.id === id; })[0];
    if (!sc) return;
    var changed = id !== current;
    current = id;
    $$('.a-screen', deskEl).forEach(function (el) { el.classList.toggle('is-on', el.getAttribute('data-screen') === id); });
    $$('.a-nav [data-go]').forEach(function (b) { b.setAttribute('aria-current', b.getAttribute('data-go') === id ? 'true' : 'false'); });
    $$('.benefit').forEach(function (b) { b.setAttribute('aria-selected', b.getAttribute('data-go') === id ? 'true' : 'false'); b.tabIndex = b.getAttribute('data-go') === id ? 0 : -1; });
    var mb = $('.benefit[data-go="' + id + '"]');
    if (mb && benefitsEl.scrollWidth > benefitsEl.clientWidth + 4) benefitsEl.scrollTo({ left: mb.offsetLeft - 20, behavior: reduce ? 'auto' : 'smooth' });
    $('#tourTitle').textContent = sc.name + ' · ' + sc.title;
    $('#tourText').textContent = sc.text;
    var idx = SCREENS.indexOf(sc);
    $('#tourCount').textContent = (idx + 1) + ' / ' + SCREENS.length;
    var body = $('.a-screen.is-on .a-body', deskEl); if (body) body.scrollTop = 0;
    var sel = $('#screenSelect'); if (sel && sel.value !== id) sel.value = id;
    if (user && changed) mem.screen(id, sc.name);
    if (id === 'agents') animateRing();
  }
  $$('[data-go]').forEach(function (b) { b.addEventListener('click', function () { stopAutoplay(); goScreen(b.getAttribute('data-go'), true); }); });
  function step(d) { stopAutoplay(); var i = SCREENS.map(function (s) { return s.id; }).indexOf(current); goScreen(SCREENS[(i + d + SCREENS.length) % SCREENS.length].id, true); }
  $('#tourPrev').addEventListener('click', function () { step(-1); });
  $('#tourNext').addEventListener('click', function () { step(1); });
  $$('.benefit').forEach(function (b, i, all) {
    b.addEventListener('keydown', function (e) {
      var j = null;
      if (e.key === 'ArrowRight' || e.key === 'ArrowDown') j = (i + 1) % all.length;
      if (e.key === 'ArrowLeft' || e.key === 'ArrowUp') j = (i - 1 + all.length) % all.length;
      if (j != null) { e.preventDefault(); stopAutoplay(); goScreen(all[j].getAttribute('data-go'), true); all[j].focus(); }
    });
  });

  /* Autoplay through the six benefits until the visitor takes over */
  var AUTO = $$('.benefit').map(function (b) { return b.getAttribute('data-go'); });
  var AUTO_MS = 6500, autoOn = !reduce, autoT0 = 0, autoRaf = 0, stageVisible = true;
  function stopAutoplay() {
    if (!autoOn) return;
    autoOn = false; cancelAnimationFrame(autoRaf);
    $$('.benefit .bar').forEach(function (b) { b.style.width = '0'; });
  }
  function autoLoop(t) {
    if (!autoOn) return;
    if (!autoT0) autoT0 = t;
    if (!stageVisible || document.visibilityState !== 'visible') { autoT0 = t - (parseFloat(benefitsEl.dataset.p || 0) * AUTO_MS); autoRaf = requestAnimationFrame(autoLoop); return; }
    var p = Math.min(1, (t - autoT0) / AUTO_MS);
    benefitsEl.dataset.p = p;
    var bar = $('.benefit[aria-selected="true"] .bar');
    $$('.benefit .bar').forEach(function (b) { if (b !== bar) b.style.width = '0'; });
    if (bar) bar.style.width = 'calc((100% - 32px) * ' + p.toFixed(4) + ')';
    if (p >= 1) {
      var i = AUTO.indexOf(current);
      goScreen(AUTO[(i + 1) % AUTO.length], false);
      autoT0 = t;
    }
    autoRaf = requestAnimationFrame(autoLoop);
  }
  goScreen('now', false);
  if (autoOn) autoRaf = requestAnimationFrame(autoLoop);
  ['pointerdown', 'wheel', 'touchstart'].forEach(function (ev) {
    $('#desk').addEventListener(ev, function () { stopAutoplay(); }, { passive: true });
  });

  /* Wide screens: the real 1248 px desktop, scaled to fit.
     Below 900 px it would shrink past readable, so the window reflows instead (.fluid). */
  var FLUID_BELOW = 1000, isFluid = false;
  function fitDesk() {
    var w = scroller.clientWidth;
    isFluid = w < FLUID_BELOW;
    deskEl.classList.toggle('fluid', isFluid);
    if (isFluid) {
      deskEl.style.transform = '';
      stage.style.height = ''; stage.style.width = '';
      stage.style.transform = '';
      return;
    }
    var sc = Math.min(w / 1248, 1.12);
    deskEl.style.transform = 'scale(' + sc + ')';
    stage.style.height = Math.round(866 * sc) + 'px';
    stage.style.width = Math.round(1248 * sc) + 'px';
    stage.style.marginLeft = 'auto'; stage.style.marginRight = 'auto';
  }
  /* Screen picker in the window's menu bar (phones) */
  var screenSelect = $('#screenSelect');
  if (screenSelect) {
    screenSelect.innerHTML = SCREENS.map(function (s) { return '<option value="' + s.id + '">' + s.name + '</option>'; }).join('');
    screenSelect.addEventListener('change', function () { stopAutoplay(); goScreen(screenSelect.value, true); });
  }
  fitDesk();
  if (window.ResizeObserver) new ResizeObserver(fitDesk).observe(scroller); else window.addEventListener('resize', fitDesk);

  if (window.IntersectionObserver) {
    new IntersectionObserver(function (es) { es.forEach(function (e) { deskEl.classList.toggle('is-playing', e.isIntersecting); stageVisible = e.isIntersecting; }); }, { threshold: 0.15 }).observe(deskEl);
  }

  /* The window arrives tilted back and settles flat as you scroll to it */
  var tiltOn = !reduce;
  function tilt() {
    if (!tiltOn) return;
    if (isFluid) { stage.style.transform = ''; return; }
    var r = scroller.getBoundingClientRect(), vh = window.innerHeight;
    var p = Math.max(0, Math.min(1, (vh * 0.98 - r.top) / (vh * 0.62)));
    var e = 1 - Math.pow(1 - p, 3);
    stage.style.transform = 'rotateX(' + ((1 - e) * 16).toFixed(2) + 'deg) scale(' + (0.93 + 0.07 * e).toFixed(4) + ')';
  }
  window.addEventListener('scroll', tilt, { passive: true }); window.addEventListener('resize', tilt); tilt();

  /* companion (menu bar) */
  var compBtn = $('#companionBtn'), comp = $('#companion');
  function toggleCompanion(open) {
    var o = open == null ? !comp.classList.contains('is-open') : open;
    comp.classList.toggle('is-open', o); compBtn.setAttribute('aria-expanded', String(o)); comp.setAttribute('aria-hidden', String(!o));
    if (o) mem.log('tour', 'Opened the menu bar companion.', { raw: 'click · menu bar' });
  }
  compBtn.addEventListener('click', function (e) { e.stopPropagation(); toggleCompanion(); });
  deskEl.addEventListener('click', function (e) { if (comp.classList.contains('is-open') && !comp.contains(e.target)) toggleCompanion(false); });

  /* checkboxes + switches in the replica */
  function toggleCheck(c) {
    var on = c.getAttribute('aria-checked') !== 'true';
    c.setAttribute('aria-checked', String(on));
    var p = c.parentElement.querySelector('p'); if (p) p.classList.toggle('is-done', on);
    if (on && p) mem.log('tour', 'Ticked something off in the demo.', { tag: mem.short(p.textContent, 60), raw: 'click · checkbox' });
    var open = $$('.s-now .a-check').filter(function (x) { return x.getAttribute('aria-checked') !== 'true'; }).length;
    var oc = $('[data-open-count]'); if (oc) oc.textContent = open ? open + ' open' : 'All done';
  }
  $$('.a-check', deskEl).forEach(function (c) {
    c.addEventListener('click', function () { toggleCheck(c); });
    c.addEventListener('keydown', function (e) { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); toggleCheck(c); } });
  });
  $$('.a-toggle', deskEl).forEach(function (t) {
    t.addEventListener('click', function (e) {
      e.stopPropagation();
      var on = t.getAttribute('aria-checked') !== 'true'; t.setAttribute('aria-checked', String(on));
      mem.log('tour', 'Flipped a switch in the demo.', { tag: (t.getAttribute('aria-label') || 'switch') + (on ? ' · on' : ' · off'), raw: 'click · toggle' });
    });
  });
  var af = $('[data-autofill]');
  if (af) af.addEventListener('click', function () {
    if (af.dataset.done) return; af.dataset.done = '1';
    af.textContent = 'Filling 12 rows…';
    setTimeout(function () { af.textContent = '12 drafts ready in Xero'; af.style.background = '#4B5563'; }, 1500);
    mem.log('tour', 'Let the demo agent auto-fill 12 invoice rows.', { raw: 'click · auto-fill' });
  });
  var cl = $('[data-copylink]');
  if (cl) cl.addEventListener('click', function () { copyText('https://www.ups.com/track?tracknum=1Z999AA10123456784'); cl.textContent = 'Copied'; setTimeout(function () { cl.textContent = 'Copy link'; }, 1800); });

  /* Recall results */
  var RECALL = [
    { icon: 'copy', head: 'Clipboard → Slack', time: '3:14:08 PM', body: '<div class="msgs"><div class="a-row" style="gap:6px;font-size:11.5px"><b># ops</b><span class="a-muted">Slack</span></div><div class="msg"><i></i><div><b>Alex</b><code>ups.com/track?tracknum=1Z999AA10123456784</code></div></div><div class="msg"><i></i><div><b>Priya</b>got it — tracking link received, thanks!</div></div><div class="msg"><i></i><div><b>Marco</b>shipping ETA is Thursday then</div></div></div>', app: 'Slack — #ops', source: 'Clipboard copy from Gmail', during: 'Zoom · Design review', privacy: 'Passed all 3 filters · nothing redacted' },
    { icon: 'wave', head: 'Speech · Zoom', time: '3:12:40 PM', body: '<div class="msgs"><p class="a-voice" style="font-size:19px;margin:0">"…I\'ll drop the tracking link in Slack right after this."</p><span class="a-muted" style="font-size:11px">You · 23:10 into the call · transcribed on-device</span></div>', app: 'Zoom — Design review', source: 'Microphone · WhisperKit', during: 'Design review with Priya and Marco', privacy: 'Passed all 3 filters' },
    { icon: 'monitor', head: 'Screen · Slack', time: '3:15:02 PM', body: '<div class="msgs"><div class="msg"><i></i><div><b>Priya</b>got it — tracking link received, thanks!</div></div></div>', app: 'Slack — #ops', source: 'On-screen text via Accessibility', during: 'Zoom · Design review', privacy: 'Passed all 3 filters' },
    { icon: 'monitor', head: 'Screen · Gmail', time: '2:58:31 PM', body: '<div class="msgs"><b style="font-size:13px">Order #4471 has shipped</b><span style="font-size:11.5px">Your package is on its way. Track your package: <code>ups.com/track?tracknum=1Z999AA…</code></span></div>', app: 'Gmail — Inbox', source: 'On-screen text via Accessibility', during: 'Before the design review', privacy: 'Passed all 3 filters' },
    { icon: 'download', head: 'Download', time: '3:02:17 PM', body: '<div class="msgs"><div class="a-row"><span class="a-sq"><svg class="i"><use href="#i-file"/></svg></span><div><b style="font-size:12.5px">invoice_4471.pdf</b><div class="a-muted" style="font-size:11px">212 KB · ~/Downloads</div></div></div></div>', app: 'Safari', source: 'Downloads folder', during: 'Before the design review', privacy: 'Passed all 3 filters' }
  ];
  function renderRecall(i) {
    var r = RECALL[i];
    $$('#recallResults .res').forEach(function (el) { el.classList.toggle('on', +el.getAttribute('data-res') === i); });
    $('#recallDetail').innerHTML = '<div class="a-row"><span class="a-sq">' + icon(r.icon) + '</span><b style="font-size:13.5px;color:var(--a-head)">' + r.head + '</b><span class="a-mono">' + r.time + '</span><span class="a-muted" style="margin-left:auto">•••</span></div>' + r.body +
      '<dl><dt>App</dt><dd>' + r.app + '</dd><dt>Source</dt><dd>' + r.source + '</dd><dt>During</dt><dd>' + r.during + '</dd><dt>Privacy</dt><dd>' + r.privacy + '</dd></dl><span class="a-btn ghost">Jump to this moment ' + icon('arrow') + '</span>';
  }
  renderRecall(0);
  $$('#recallResults .res').forEach(function (el) { el.addEventListener('click', function () { renderRecall(+el.getAttribute('data-res')); }); });

  /* Timeline lanes + scrubber */
  var LANES = [
    { app: 'Xcode', b: [[9.2, 10.67, 'd'], [13.9, 14.65, 'd'], [17.8, 18.9, 'd']] },
    { app: 'Slack', b: [[10.7, 11.0], [12.5, 12.75], [15.18, 15.3], [18.9, 19.1]] },
    { app: 'Zoom', b: [[9.0, 9.25], [15.0, 15.7]] },
    { app: 'Safari', b: [[11.05, 12.45, 'l'], [14.35, 14.55, 'l'], [14.9, 15.0, 'l']] },
    { app: 'Sheets', b: [[16.0, 16.6], [17.15, 17.4]] },
    { app: 'Terminal', b: [[10.3, 10.6], [14.6, 14.66], [19.3, 19.6]] }
  ];
  var TL = [
    { h: 9.0, app: 'Zoom · Standup', text: 'Standup. Marco said the benchmarks would be ready Friday, and it was noted as his commitment.', pills: ['Speech', '2 commitments'] },
    { h: 9.2, app: 'Xcode · DataQueryAPI.swift', text: 'Deep work on Total Recall search begins. Notifications held for 88 minutes.', pills: ['Flow', 'Xcode'] },
    { h: 10.4, app: 'Terminal', text: 'swift test — 18 of 19 passed. testEmptyQueryClears failed.', pills: ['Typed', 'Terminal'] },
    { h: 11.1, app: 'Safari · sqlite.org', text: 'Read about FTS5 tokenizers and WAL journal mode. Four pages in 70 minutes.', pills: ['Screen', '4 pages'] },
    { h: 12.5, app: 'Slack · #eng', text: 'Asked the team about the backfill lock. Two replies, one link copied.', pills: ['Clipboard', 'Slack'] },
    { h: 13.9, app: 'Xcode · AudioResampler.swift', text: 'Back in Xcode after lunch, wiring system audio into the resampler.', pills: ['Flow'] },
    { h: 14.33, app: 'Xcode · crash', text: 'WhisperKit crashed on 48 kHz audio. A Journal chain starts here.', pills: ['Crash', 'Journal'] },
    { h: 14.55, app: 'Xcode', text: 'Rebuilt the converter with the real input format. Tests passed at 2:38.', pills: ['Fix', '19/19'] },
    { h: 15.0, app: 'Zoom · Design review', text: 'Design review with Priya and Marco begins, transcribed on-device.', pills: ['Speech', 'Meeting'] },
    { h: 15.18, app: 'Slack · #ops', text: 'You pasted the UPS tracking link into #ops while Priya was talking through the onboarding flow on Zoom.', pills: ['Clipboard', 'Speech'] },
    { h: 15.3, app: 'Zoom · Design review', text: '"I\'ll send the revised onboarding deck by Thursday." Commitment detected, owner: you.', pills: ['Speech', 'Commitment'] },
    { h: 16.0, app: 'Google Sheets → Xero', text: 'Invoice rows again, run 9 of 14. Cortex has seen this loop enough to offer help.', pills: ['Repeated', 'Agent'] },
    { h: 17.15, app: 'Xero', text: 'Saved invoice #4471 as a draft. Its Gmail shipping confirmation arrived at 2:58.', pills: ['Screen', 'Linked'] },
    { h: 17.8, app: 'Xcode', text: 'Back to DataQueryAPI.swift, mid-guard clause. This is your resume point.', pills: ['Flow', 'Resume point'] },
    { h: 19.3, app: 'Terminal', text: 'export OPENAI_API_KEY=[REDACTED_API_KEY]. The key was masked before it was written.', pills: ['Typed', '1 masked'] },
    { h: 19.75, app: 'Nothing yet', text: 'The rest of the evening is still unwritten.', pills: ['Later'] }
  ];
  var lanesEl = $('#lanes'), zone = $('#playzone'), head = $('#playhead');
  LANES.forEach(function (l) {
    var n = document.createElement('div'); n.className = 'lane-name'; n.innerHTML = '<i></i>' + l.app;
    var lane = document.createElement('div'); lane.className = 'lane';
    lane.innerHTML = l.b.map(function (b) { return '<b class="' + (b[2] || '') + '" style="left:' + ((b[0] - 9) / 12 * 100) + '%;width:' + ((b[1] - b[0]) / 12 * 100) + '%"></b>'; }).join('');
    lanesEl.insertBefore(n, zone); lanesEl.insertBefore(lane, zone);
  });
  var axis = document.createElement('div'); axis.className = 'axis a-mono';
  axis.innerHTML = ['9 AM', '11 AM', '1 PM', '3 PM', '5 PM', '7 PM', '9 PM'].map(function (x) { return '<span>' + x + '</span>'; }).join('');
  lanesEl.appendChild(axis);
  function fmtH(h) { var H = Math.floor(h), m = Math.round((h - H) * 60); if (m === 60) { H++; m = 0; } var ap = H >= 12 ? 'PM' : 'AM'; var hh = H % 12 || 12; return hh + ':' + (m < 10 ? '0' : '') + m + ' ' + ap; }
  var scrubLogged = false;
  function setScrub(h, user) {
    h = Math.max(9, Math.min(21, h));
    head.style.left = ((h - 9) / 12 * 100) + '%';
    head.setAttribute('data-t', fmtH(h));
    zone.setAttribute('aria-valuenow', h.toFixed(2)); zone.setAttribute('aria-valuetext', fmtH(h));
    var e = TL[0]; TL.forEach(function (x) { if (x.h <= h + 0.001) e = x; });
    $('#atLabel').textContent = 'At ' + fmtH(h);
    $('#atApp').textContent = e.app;
    $('#atText').textContent = e.text;
    $('#atPills').innerHTML = e.pills.map(function (p) { return '<span class="a-pill">' + esc(p) + '</span>'; }).join('');
    if (user && !scrubLogged) { scrubLogged = true; mem.log('tour', 'Scrubbed through Alex\'s day in the timeline.', { raw: 'drag · scrubber' }); }
  }
  setScrub(15.23);
  function scrubFromEvent(ev) { var r = zone.getBoundingClientRect(); setScrub(9 + (ev.clientX - r.left) / r.width * 12, true); }
  zone.addEventListener('pointerdown', function (ev) { zone.setPointerCapture(ev.pointerId); scrubFromEvent(ev); });
  zone.addEventListener('pointermove', function (ev) { if (ev.buttons & 1 || ev.pointerType === 'touch') { if (zone.hasPointerCapture(ev.pointerId)) scrubFromEvent(ev); } });
  zone.addEventListener('keydown', function (e) {
    var v = parseFloat(zone.getAttribute('aria-valuenow'));
    if (e.key === 'ArrowRight') { e.preventDefault(); setScrub(v + 0.25, true); }
    if (e.key === 'ArrowLeft') { e.preventDefault(); setScrub(v - 0.25, true); }
  });

  /* Agents */
  var AGENTS = [
    { title: 'Invoice rows: Sheets → Xero', sub: '14 runs today · avg 2m 40s · observed 9 days · 97.6% agreement in shadow', score: 94,
      steps: [['bolt', 'Trigger', 'New row in "Invoices Oct"', 'instant'], ['file', 'Input', 'Copy 6 fields from the row', '18 s'], ['sliders', 'Process', 'Match contact, map tax code', '52 s'], ['hourglass', 'Wait', 'Xero form loads', '~4 s'], ['check', 'Output', 'Save as draft invoice', '1m 26s']],
      phase: 0, prog: 82, shadow: '41 of 50 runs matched you',
      file: 'playbooks/finance/invoice_rows.md', from: 'Generated from 126 episodes',
      sop: '# SOP · Invoice rows → Xero\ntrigger: sheets.row_added("Invoices Oct")\nsteps:\n  - read: [client, amount, tax, due, ref, notes]\n  - xero.contacts.match(client)\n  - xero.invoice.create(draft: true, tax: map_tax(tax))\nguardrails: [draft_only, human_review, stop_on_mismatch]',
      btn: 'Keep shadowing', note: 'Never touches Xero without your review' },
    { title: 'Weekly KPI deck: Mixpanel → Slides', sub: 'Mondays · avg 34 min · observed 6 weeks · 50 of 50 shadow runs matched', score: 88,
      steps: [['bolt', 'Trigger', 'Monday 9:00 AM', 'weekly'], ['file', 'Input', 'Export 4 Mixpanel charts', '3m 10s'], ['sliders', 'Process', 'Paste into the KPI template', '12 min'], ['hourglass', 'Wait', 'Charts render', '~20 s'], ['check', 'Output', 'Draft deck for review', '18 min']],
      phase: 1, prog: 100, shadow: 'Graduated · 50 of 50 matched',
      file: 'playbooks/reporting/weekly_kpi_deck.md', from: 'Generated from 6 episodes',
      sop: '# SOP · Weekly KPI deck\ntrigger: schedule("Mon 09:00")\nsteps:\n  - mixpanel.export([activation, retention, revenue, nps])\n  - slides.template("KPI weekly").fill(charts)\n  - slides.notes(summary: true)\nguardrails: [draft_only, approve_before_share]',
      btn: 'Review this week\'s draft', note: 'Drafts only. You approve before anyone sees it' },
    { title: 'Lead enrichment: LinkedIn → HubSpot', sub: '9 runs this week · avg 4m 05s · observed 5 days', score: 76,
      steps: [['bolt', 'Trigger', 'New lead in HubSpot', 'instant'], ['search', 'Input', 'Open the LinkedIn profile', '40 s'], ['sliders', 'Process', 'Copy title, company, size', '2 min'], ['hourglass', 'Wait', 'HubSpot saves', '~3 s'], ['check', 'Output', 'Update the contact record', '1m 20s']],
      phase: -1, prog: 0, shadow: 'Not shadowing yet',
      file: 'playbooks/sales/lead_enrichment.md', from: 'Generated from 41 episodes',
      sop: '# SOP · Lead enrichment\ntrigger: hubspot.contact_created()\nsteps:\n  - linkedin.profile(contact.name, contact.company)\n  - hubspot.contact.update([title, company_size, industry])\nguardrails: [never_message, human_review]',
      btn: 'Start shadowing', note: 'Read-only on LinkedIn. Never sends messages' },
    { title: 'PR review checklist: GitHub → Linear', sub: '6 runs this week · avg 7m 30s · observed 9 days', score: 64,
      steps: [['bolt', 'Trigger', 'Review requested on GitHub', 'instant'], ['file', 'Input', 'Read the diff and tests', '3 min'], ['sliders', 'Process', 'Run the 8-point checklist', '3 min'], ['hourglass', 'Wait', 'CI finishes', '~4 min'], ['check', 'Output', 'Comment and file follow-ups', '1 min']],
      phase: -1, prog: 0, shadow: 'Needs more runs to be reliable',
      file: 'playbooks/engineering/pr_review.md', from: 'Generated from 28 episodes',
      sop: '# SOP · PR review checklist\ntrigger: github.review_requested()\nsteps:\n  - github.diff(), github.checks()\n  - checklist([tests, naming, errors, privacy, perf])\n  - linear.issue.create(followups)\nguardrails: [comment_draft_only, human_review]',
      btn: 'Watch a few more runs', note: 'Suggestions only. You post the review' }
  ];
  function renderAgent(i) {
    var a = AGENTS[i];
    $$('#agentList .cand').forEach(function (el) { el.classList.toggle('on', +el.getAttribute('data-agent') === i); });
    var g = [['Shadow', 'Agent predicts, you do'], ['Supervised', 'Drafts, you approve in 1 click'], ['Autonomous', 'Runs alone, alerts on exceptions']];
    $('#agentDetail').innerHTML =
      '<div class="a-row"><div><div class="a-h" style="font-size:19px">' + a.title + '</div><div class="a-muted" style="font-size:11px;margin-top:4px">' + a.sub + '</div></div><span class="a-pill" style="margin-left:auto;font-size:12.5px;font-weight:700;padding:5px 11px">Score ' + a.score + '</span></div>' +
      '<div class="a-label" style="margin-top:16px">Workflow pipeline</div>' +
      '<div class="wpipe">' + a.steps.map(function (s) { return '<div class="step"><span class="a-label">' + icon(s[0]) + s[1] + '</span><p>' + s[2] + '</p><span class="a-mono" style="font-size:10px">' + s[3] + '</span></div>'; }).join('') + '</div>' +
      '<div class="a-sunk"><div class="a-row" style="font-size:11px"><span class="a-label" style="color:var(--a-ink)">Graduation</span><span class="a-muted">Agents earn autonomy: 98% agreement over 50 real runs</span></div><div class="grad">' +
      g.map(function (x, k) {
        var locked = k > a.phase + (a.phase < 0 ? 1 : 0) || (a.phase < 0 && k > 0);
        var cur = k === Math.max(0, a.phase);
        return '<div class="' + (locked ? 'lock' : '') + '"><b><em>' + (k + 1) + '</em>' + x[0] + (locked ? ' ' + icon('lock') : '') + '</b><small>' + (cur ? a.shadow : x[1]) + '</small>' + (cur && a.prog ? '<div class="a-bar" style="margin-top:8px;height:4px"><i style="width:' + a.prog + '%"></i></div>' : '') + '</div>';
      }).join('') + '</div></div>' +
      '<div class="a-card tight" style="margin-top:12px;box-shadow:none"><div class="a-row"><span class="a-mono">' + icon('file') + '</span><span class="a-mono">' + a.file + '</span><span class="a-pill" style="margin-left:auto">' + a.from + '</span></div><pre style="margin-top:10px">' + esc(a.sop) + '</pre></div>' +
      '<div class="a-row" style="margin-top:12px"><span class="a-btn">' + a.btn + '</span><span class="a-btn ghost">Export SOP</span><span class="a-btn text">View flow diagram ' + icon('arrow') + '</span><span class="a-muted" style="margin-left:auto;font-size:11px">' + a.note + '</span></div>';
  }
  renderAgent(0);
  $$('#agentList .cand').forEach(function (el) { el.addEventListener('click', function () { var i = +el.getAttribute('data-agent'); renderAgent(i); mem.log('tour', 'Looked at an agent candidate.', { tag: AGENTS[i].title, raw: 'click · agent' }); }); });
  var ring = $('#readyRing');
  function animateRing() { if (reduce || !ring.animate) return; ring.animate([{ strokeDashoffset: 301.6 }, { strokeDashoffset: 54.3 }], { duration: 1100, easing: 'cubic-bezier(.3,.8,.3,1)' }); }

  /* Meetings wave + recording clock */
  var wave = $('#wave');
  var hs = [30, 52, 70, 44, 88, 60, 36, 74, 95, 58, 40, 66, 82, 50, 34, 72, 90, 62, 45, 78, 56, 38, 68, 86, 54, 42, 76, 64, 48, 70, 58, 36, 50, 30, 26, 22, 30, 24, 20, 18];
  wave.innerHTML = hs.map(function (h, i) { return '<i class="' + (i > 31 ? 'q' : '') + '" style="height:' + h + '%;animation-delay:-' + ((i * 137) % 1100) + 'ms;animation-duration:' + (900 + (i * 53) % 500) + 'ms"></i>'; }).join('');
  var recSec = 23 * 60 + 41;
  setInterval(function () {
    if (current !== 'meetings' || !deskEl.classList.contains('is-playing')) return;
    recSec++; var m = Math.floor(recSec / 60), s = recSec % 60;
    $$('[data-rec-clock]').forEach(function (el) { el.textContent = m + ':' + (s < 10 ? '0' : '') + s; });
  }, 1000);

  /* Insights heatmap */
  var HEAT = { Mon: '4222411444111', Tue: '4222411444111', Wed: '4222411444411', Thu: '4222413444111', Fri: '4434411411111', Sat: '1111111111111', Sun: '1131111111111' };
  var heat = $('#heat'), hh = '';
  Object.keys(HEAT).forEach(function (d) { hh += '<span>' + d + '</span>' + HEAT[d].split('').map(function (l) { return '<i class="l' + l + '"></i>'; }).join(''); });
  hh += '<span></span>' + ['8a', '9a', '10a', '11a', '12a', '1p', '2p', '3p', '4p', '5p', '6p', '7p', '8p'].map(function (x) { return '<span class="x">' + x + '</span>'; }).join('');
  heat.innerHTML = hh;

  /* Calendar month: October 2026 starts on a Thursday */
  var month = $('#month'), mh = ['M', 'T', 'W', 'T', 'F', 'S', 'S'].map(function (d) { return '<span>' + d + '</span>'; }).join('');
  [28, 29, 30].forEach(function (d) { mh += '<i class="dim">' + d + '</i>'; });
  var dots = [2, 5, 7, 9, 12, 14, 16, 19, 21, 23, 26, 28, 29];
  for (var d = 1; d <= 31; d++) mh += '<i class="' + (d === 27 ? 'on' : dots.indexOf(d) !== -1 ? 'dot' : '') + '">' + d + '</i>';
  mh += '<i class="dim">1</i>';
  month.innerHTML = mh;

  /* ======================================================================
     Privacy playground
     ====================================================================== */
  var ctx = 'terminal';
  var play = $('#playInput'), pw = $('#playPw'), outText = $('#outText'), outSum = $('#outSum'), outFile = $('#outFile');
  var SAMPLES = {
    key: 'export OPENAI_API_KEY=sk-proj-4fT9xQ2mLr8VbN3kWz7Ys1Hd',
    gh: 'git remote set-url origin https://ghp_A1b2C3d4E5f6G7h8I9j0K1l2M3n4O5p6Q7r8@github.com/alex/cortex.git',
    card: 'Paying the Figma invoice with 4242 4242 4242 4242, exp 09/28',
    bearer: 'curl -H "Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.e30.Zm9vYmFy" api.example.com/v1/me',
    ssn: 'SSN on the onboarding form: 123-45-6789'
  };
  var CTX_FILE = { terminal: 'ep_terminal', slack: 'ep_slack', password: 'ep_safari', '1password': 'ep_1password' };
  var typedTimer = 0, lastWritten = null;

  function renderOut(fresh) {
    var file = 'episodes/' + TODAY_ISO + '/' + CTX_FILE[ctx] + '.md';
    outFile.textContent = file;
    if (ctx === '1password') {
      outText.innerHTML = '<span class="ph">Observer paused. 1Password is on the never-observe list, so nothing from it is written. Not even that you were here.</span>';
      outSum.innerHTML = '<b>Stage 2</b> stopped it: blocked app.';
      return;
    }
    if (ctx === 'password') {
      outText.innerHTML = pw.value ? '[Secure Input Focused]' : '<span class="ph">Type a pretend password. Keys from secure fields are dropped, not filtered.</span>';
      outSum.innerHTML = pw.value ? '<b>Stage 1</b> stopped it: ' + plural(pw.value.length, 'keystroke') + ' dropped, none logged.' : '<span>Nothing written yet.</span>';
      return;
    }
    var v = play.value;
    if (!v) { outText.innerHTML = '<span class="ph">Start typing. Anything sensitive is masked before it lands here.</span>'; outSum.innerHTML = '<span>Nothing written yet.</span>'; return; }
    var s = mem.sanitize(v);
    outText.innerHTML = s.parts.map(function (p) { return p.redacted ? '<span class="red-tok' + (fresh ? ' fresh' : '') + '" title="' + esc(p.label) + ' masked">' + esc(p.t) + '</span>' : esc(p.t); }).join('');
    if (s.count) {
      var kinds = Object.keys(s.kinds).map(function (k) { var lbl = { card: 'card number', ssn: 'SSN', api: 'API key', bearer: 'bearer token' }[k]; return plural(s.kinds[k], lbl); });
      outSum.innerHTML = '<b>' + plural(s.count, 'secret') + ' masked</b><span>· ' + esc(listJoin(kinds)) + ' · ' + plural(v.length, 'character') + ' in, nothing sensitive out</span>';
    } else outSum.innerHTML = '<span>Clean. Nothing to mask in ' + plural(v.length, 'character') + '.</span>';
  }
  function commitTyped() {
    var label = { terminal: 'Terminal', slack: 'Slack' }[ctx];
    if (ctx === 'password') {
      if (!pw.value) return;
      mem.log('type', 'Typed into a password field. Keys dropped, nothing kept.', { raw: 'keys · secure field', secure: true, tag: '[Secure Input Focused]' });
      return;
    }
    var v = play.value; if (!v || v === lastWritten) return; lastWritten = v;
    var s = mem.sanitize(v);
    mem.log('type', s.count ? 'Typed in ' + label + '. ' + cap(say(s.count, 'secret')) + ' masked before I wrote it down.' : 'Typed in ' + label + '. Nothing to mask.', { raw: 'keys · ' + v.length + ' chars', secrets: s.count, tag: mem.short(s.text, 90) });
  }
  function onType() {
    mem.typed();
    renderOut(true);
    clearTimeout(typedTimer);
    typedTimer = setTimeout(commitTyped, 1200);   // same 1.2 s idle coalescing as the real observer
  }
  play.addEventListener('input', onType);
  pw.addEventListener('input', onType);
  $$('[data-ctx]').forEach(function (b) {
    b.addEventListener('click', function () {
      ctx = b.getAttribute('data-ctx');
      $$('[data-ctx]').forEach(function (x) { x.setAttribute('aria-pressed', String(x === b)); });
      var isPw = ctx === 'password', is1p = ctx === '1password';
      play.hidden = isPw; pw.hidden = !isPw;
      play.disabled = is1p;
      play.placeholder = is1p ? 'Cortex is paused while 1Password is in front.' : ctx === 'slack' ? 'Paste something you’d send in Slack…' : 'export OPENAI_API_KEY=sk-…';
      $('.samples').style.visibility = (isPw || is1p) ? 'hidden' : 'visible';
      renderOut(false);
      if (is1p) mem.log('type', 'Switched to 1Password. I paused, so nothing from it is noted.', { raw: 'app · 1password', blocked: true });
      if (isPw) setTimeout(function () { pw.focus(); }, 30);
    });
  });
  $$('[data-sample]').forEach(function (b) {
    b.addEventListener('click', function () {
      var t = SAMPLES[b.getAttribute('data-sample')];
      play.value = play.value ? play.value.replace(/\s*$/, '') + '\n' + t : t;
      play.focus(); onType();
    });
  });

  /* ======================================================================
     Use cases
     ====================================================================== */
  function pill(ic, t) { return '<span class="pill">' + (ic ? icon(ic) : '') + esc(t) + '</span>'; }
  var ROLES = [
    { id: 'dev', name: 'Developers', blurb: 'Debugging, context switches, PRs', title: 'Back from lunch, mid‑bug, and nothing is lost.',
      intro: 'Cortex keeps the thread when your attention gets pulled away, and turns each fix into something you can find again.',
      beats: [
        ['14:20', 'Xcode throws EXC_BAD_ACCESS in AudioResampler. Cortex quietly starts a chain in your Journal.', pill('warn', 'Trigger') + '<code>AudioResampler.swift:88</code>'],
        ['14:38', 'Three docs pages and one rebuilt converter later, the tests pass. The chain links the error, the reading and the fix, so the next person goes straight to the answer.', pill('', 'Trigger') + icon('arrow') + pill('', 'Research') + icon('arrow') + pill('', 'Fix') + icon('arrow') + pill('check', '19 of 19 passed')],
        ['09:05', 'Next morning you hit ⌘⇧Space and ask "where was I?" You get the failing test, the file, the next step, and your tabs back.', pill('history', 'Restores 6 tabs, 2 windows, 1 terminal')]
      ], screens: ['journal', 'now', 'recall'] },
    { id: 'founder', name: 'Founders', blurb: 'Meetings, promises, follow-through', title: 'Twelve meetings this week. Zero dropped promises.',
      intro: 'Every call is transcribed on your Mac, and every "I\'ll send that over" becomes a tracked commitment.',
      beats: [
        ['15:00', 'The design review starts on Zoom. Cortex transcribes it on your Mac with WhisperKit. No bot joins the call.', pill('lock', 'Transcribed on-device')],
        ['15:18', 'You say "I\'ll send the revised deck by Thursday." It\'s logged as your commitment, due Thursday, before you\'ve finished the sentence.', pill('check', 'Commitment detected · You · due Thu')],
        ['Fri', 'You ask "what did I promise this week?" Seven commitments across four meetings come back, ready to copy or send to Linear.', pill('mic', '7 commitments') + pill('calendar', '4 meetings')]
      ], screens: ['meetings', 'now', 'calendar'] },
    { id: 'ops', name: 'Finance & operations', blurb: 'The copy-paste loops', title: 'The copy-paste you do fourteen times a day.',
      intro: 'Cortex notices the loops you repeat, writes them down properly, and only takes over once it has proven itself.',
      beats: [
        ['10:12', 'You move an invoice row from Google Sheets into Xero. Then again. And again.', pill('file', 'Google Sheets') + icon('arrow') + pill('', 'Copy row') + icon('arrow') + pill('file', 'Xero')],
        ['11:40', 'After the third run, Cortex spots the loop and writes a playbook from what you actually did, across all 126 episodes.', '<code>playbooks/finance/invoice_rows.md</code>'],
        ['Day 9', 'The agent has shadowed you for 50 runs and matched 98% of them. Now it drafts and you approve with one click. That\'s 19 hours a month back.', '<span class="bar"><i style="width:98%"></i></span>' + pill('', 'Shadow') + icon('arrow') + pill('', 'Supervised')]
      ], screens: ['agents', 'now', 'vault'] },
    { id: 'sales', name: 'Sales', blurb: 'Calls, objections, follow-ups', title: 'Remember what the buyer actually said.',
      intro: 'Quotes, numbers and next steps from every call, findable by the way you remember them.',
      beats: [
        ['Mon', 'On the Acme procurement call: "Budget unlocks after the Q1 review." Transcribed on-device and searchable from then on.', pill('wave', 'Speech · Mon 11:42')],
        ['Thu', 'You ask Recall for "the Acme budget thing." You get the exact quote, when it was said, and the slide you had open at the time.', pill('wave', 'Speech') + pill('monitor', 'Screen · Pricing slide')],
        ['Thu', '"Book a follow-up with Acme procurement" is already on your Now screen, because you said you would.', pill('check', 'Commitment · next week')]
      ], screens: ['recall', 'meetings', 'now'] },
    { id: 'research', name: 'Research & writing', blurb: 'Sources, quotes, reading', title: 'Every source, findable by what it said.',
      intro: 'You don\'t need to bookmark or take notes as you read. Cortex keeps what you actually looked at.',
      beats: [
        ['Mon', 'Forty tabs on SQLite write-ahead logging, across two afternoons. No bookmarks, no notes.', pill('monitor', '40 pages')],
        ['Wed', 'Cortex has kept the passages you actually read, from on-screen text, along with everything you copied.', pill('monitor', 'Screen 18') + pill('copy', 'Clipboard 6')],
        ['Fri', 'You ask for "the article comparing WAL and rollback journals." You get the page, when you read it, and the paragraph you copied out of it.', pill('search', 'Answer from 3 moments')]
      ], screens: ['recall', 'insights', 'timeline'] },
    { id: 'teams', name: 'Teams', blurb: 'Playbooks, onboarding, rollout', title: 'Playbooks written from how your best people work.',
      intro: 'Each Mac keeps its own filtered memory, and the workflows worth sharing become playbooks the whole team can read.',
      beats: [
        ['Day 1', 'Roll Cortex out with the device management you already use, such as Jamf, Kandji or Intune. Permissions are granted by profile, so nobody has to dig through System Settings.', pill('shield', 'Configuration profile')],
        ['Week 2', 'Each Mac filters secrets on-device and writes its own append-only episodes. Nothing collides, and nothing sensitive is kept.', '<code>episodes/ep_macbook01_09-15-20.md</code>'],
        ['Month 1', 'Repeated workflows become SOPs a new hire can read on day one. Agents can run them once they\'ve earned it.', '<code>playbooks/customer_support/refund_exceptions.md</code>']
      ], screens: ['vault', 'agents', 'privacy'] }
  ];
  var rolesEl = $('#roles'), story = $('#story');
  rolesEl.innerHTML = ROLES.map(function (r, i) { return '<button class="role" role="tab" id="role-' + r.id + '" aria-controls="story" aria-selected="' + (i === 0) + '" tabindex="' + (i === 0 ? 0 : -1) + '" data-role="' + i + '"><b>' + esc(r.name) + '</b><small>' + esc(r.blurb) + '</small></button>'; }).join('');
  function renderRole(i, user) {
    var r = ROLES[i];
    $$('.role', rolesEl).forEach(function (b, k) { b.setAttribute('aria-selected', String(k === i)); b.tabIndex = k === i ? 0 : -1; });
    story.setAttribute('aria-labelledby', 'role-' + r.id);
    story.classList.remove('swap'); void story.offsetWidth; story.classList.add('swap');
    story.innerHTML = '<h3>' + esc(r.title) + '</h3><p>' + esc(r.intro) + '</p><ol class="beats">' +
      r.beats.map(function (b) { return '<li class="beat"><time>' + esc(b[0]) + '</time><span class="node"></span><div><p>' + esc(b[1]) + '</p>' + (b[2] ? '<div class="frag">' + b[2] + '</div>' : '') + '</div></li>'; }).join('') +
      '</ol><div class="story-foot"><span>See it in the tour:</span>' + r.screens.map(function (id) { var s = SCREENS.filter(function (x) { return x.id === id; })[0]; return '<button type="button" data-jump="' + id + '">' + icon('arrow') + esc(s.name) + '</button>'; }).join('') + '</div>';
    $$('[data-jump]', story).forEach(function (b) { b.addEventListener('click', function () { goScreen(b.getAttribute('data-jump'), true); scrollToEl($('#tour')); }); });
    if (user) mem.role(r.id, r.name.toLowerCase());
  }
  renderRole(0);
  $$('.role', rolesEl).forEach(function (b) {
    b.addEventListener('click', function () { renderRole(+b.getAttribute('data-role'), true); });
    b.addEventListener('keydown', function (e) {
      var i = +b.getAttribute('data-role'), n = ROLES.length, j = null;
      if (e.key === 'ArrowDown' || e.key === 'ArrowRight') j = (i + 1) % n;
      if (e.key === 'ArrowUp' || e.key === 'ArrowLeft') j = (i - 1 + n) % n;
      if (j != null) { e.preventDefault(); renderRole(j, true); rolesEl.children[j].focus(); }
    });
  });

  /* ======================================================================
     Get it: waitlist / download + the DMG window
     ====================================================================== */
  var form = $('#waitlist'), wlEmail = $('#wlEmail'), wlErr = $('#wlError'), wlDone = $('#wlDone'), dlBtn = $('#dlBtn'), dmgMsg = $('#dmgMsg');
  if (cfg.downloadUrl) {
    form.hidden = true; dlBtn.hidden = false; dlBtn.href = cfg.downloadUrl;
    $('#getLede').textContent = 'Cortex OS ' + (cfg.version || '') + ' for ' + (cfg.minimumMacOS || 'macOS 14 or later') + '. Drag it into Applications, or use the button.';
    dmgMsg.textContent = 'Drag Cortex into Applications to download';
    dlBtn.addEventListener('click', function () { mem.log('waitlist', 'Downloaded Cortex OS.', { raw: 'click · download' }); });
  }
  function showJoined(email) {
    form.hidden = true; wlDone.hidden = false;
    $('#wlEmailEcho').textContent = email || 'you';
    if (!email) $('#wlDone p').textContent = 'We\'ll email you the .dmg as soon as it\'s ready.';
  }
  function resetJoined() { if (cfg.downloadUrl) return; form.hidden = false; wlDone.hidden = true; }
  if (!cfg.downloadUrl && mem.summary().joined) showJoined(null);
  form.addEventListener('submit', function (e) {
    e.preventDefault();
    var v = wlEmail.value.trim();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(v)) { wlErr.hidden = false; wlErr.textContent = 'Enter an email address like name@company.com.'; wlEmail.focus(); return; }
    wlErr.hidden = true;
    var btn = form.querySelector('button[type="submit"]'); btn.disabled = true; btn.textContent = 'Joining…';
    var done = function () { btn.disabled = false; btn.textContent = 'Join the waitlist'; showJoined(v); mem.joined(); renderFinale(); };
    if (cfg.waitlistEndpoint) {
      var fd = new FormData(); fd.append(cfg.waitlistField || 'email', v); fd.append('source', 'cortex-os-website');
      fetch(cfg.waitlistEndpoint, { method: 'POST', body: fd, headers: { Accept: 'application/json' } })
        .then(function (r) { if (!r.ok) throw new Error(r.status); done(); })
        .catch(function () { btn.disabled = false; btn.textContent = 'Join the waitlist'; wlErr.hidden = false; wlErr.textContent = 'Couldn\'t reach the waitlist. Check your connection and try again.'; });
    } else {
      console.warn('[Cortex] waitlistEndpoint is empty in assets/js/config.js — the email was not sent anywhere.');
      setTimeout(done, 450);
    }
  });

  var app = $('#dmgApp'), folder = $('#dmgFolder'), dmgBody = $('#dmgBody');
  var drag = null;
  function overFolder(x, y) { var r = folder.getBoundingClientRect(); return x > r.left - 20 && x < r.right + 20 && y > r.top - 20 && y < r.bottom + 30; }
  function install() {
    mem.log('drag', cfg.downloadUrl ? 'Dragged Cortex into Applications.' : 'Tried to install Cortex by dragging it into Applications.', { raw: 'drag · dmg' });
    if (cfg.downloadUrl) {
      app.classList.add('installed'); folder.classList.add('hot');
      dmgMsg.textContent = 'Downloading Cortex OS…';
      var a = document.createElement('a'); a.href = cfg.downloadUrl; a.download = ''; document.body.appendChild(a); a.click(); a.remove();
      setTimeout(function () { app.classList.remove('installed'); folder.classList.remove('hot'); dmgMsg.textContent = 'Open the .dmg and drag Cortex into Applications'; }, 2400);
      return;
    }
    folder.classList.remove('nope'); void folder.offsetWidth; folder.classList.add('nope');
    dmgMsg.textContent = 'Not quite yet. Join the waitlist and we\'ll send the real thing.';
    if (!mem.summary().joined) setTimeout(function () { wlEmail.focus({ preventScroll: true }); }, 500);
  }
  app.addEventListener('pointerdown', function (e) {
    e.preventDefault();
    app.setPointerCapture(e.pointerId);
    drag = { x: e.clientX, y: e.clientY, moved: false };
    app.classList.add('dragging');
  });
  app.addEventListener('pointermove', function (e) {
    if (!drag) return;
    var dx = e.clientX - drag.x, dy = e.clientY - drag.y;
    if (Math.abs(dx) + Math.abs(dy) > 4) drag.moved = true;
    app.style.transform = 'translate(' + dx + 'px,' + dy + 'px) scale(1.04)';
    folder.classList.toggle('hot', overFolder(e.clientX, e.clientY));
  });
  function endDrag(e) {
    if (!drag) return;
    var hit = overFolder(e.clientX, e.clientY);
    app.classList.remove('dragging'); app.style.transform = '';
    folder.classList.remove('hot');
    if (hit) install();
    else if (!drag.moved) dmgMsg.textContent = 'Drag the icon onto the Applications folder';
    drag = null;
  }
  app.addEventListener('pointerup', endDrag);
  app.addEventListener('pointercancel', function () { if (drag) { app.classList.remove('dragging'); app.style.transform = ''; folder.classList.remove('hot'); drag = null; } });
  app.addEventListener('keydown', function (e) { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); install(); } });

  /* ======================================================================
     FAQ
     ====================================================================== */
  $$('.qa').forEach(function (d) {
    d.addEventListener('toggle', function () { if (d.open) mem.faq(d.getAttribute('data-q')); });
  });
  function openFaq(q) {
    var d = $$('.qa').filter(function (x) { return x.getAttribute('data-q') === q; })[0];
    if (!d) { scrollToEl($('#faq')); return; }
    d.open = true; scrollToEl(d);
  }

  /* ======================================================================
     Finale — where you left off
     ====================================================================== */
  function hlMd(t) {
    return esc(t).split('\n').map(function (line) {
      if (/^#/.test(line)) return '<span class="h">' + line + '</span>';
      line = line.replace(/^([a-z ]+:)(\s)/, '<span class="k">$1</span>$2');
      line = line.replace(/(\b(?:moments|masked|sent anywhere|visit|source):)/g, '<span class="k">$1</span>');
      line = line.replace(/\[\[([^\]]+)\]\]/g, '<span class="w">[[$1]]</span>');
      line = line.replace(/(\[(?:REDACTED_[A-Z_]+|Secure Input Focused)\])/g, '<span class="r">$1</span>');
      return line;
    }).join('\n');
  }
  function renderFinale() {
    var s = mem.summary();
    $('#loPill').textContent = plural(s.moments, 'moment') + ' · ' + s.redacted + ' masked';
    var t;
    if (s.seconds < 20 && s.moments <= 5) t = 'You just got here. Look around, and I\'ll write you a summary.';
    else {
      var parts = ['You\'ve been here ' + mem.duration(s.seconds) + (s.topTitle ? ', mostly in ' + s.topTitle : '') + '.'];
      if (s.screens.length) parts.push('You opened ' + num(s.screens.length) + ' of the eleven screens in the tour.');
      if (s.redacted) parts.push('You tried to leak ' + say(s.redacted, 'secret') + ', and ' + (s.redacted > 1 ? 'every one was' : 'it was') + ' masked before anything was written.');
      if (s.asked) parts.push('You asked me ' + say(s.asked, 'question') + '.');
      if (s.roles.length) parts.push('You read ' + say(s.roles.length, 'use case') + '.');
      t = parts.join(' ');
    }
    $('#loText').textContent = t;
    $('#loFocus').textContent = s.topTitle ? cap(s.topTitle) : 'Still looking around';
    $('#loStatus').textContent = cfg.downloadUrl ? 'Download available' : (s.joined ? 'On the waitlist' : 'Not on the waitlist yet');
    var left = TOTAL_SCREENS - s.screens.length;
    $('#loNext').textContent = !s.joined && !cfg.downloadUrl ? 'Join the waitlist' : (left > 0 ? 'Open the ' + left + ' screens you haven\'t seen' : 'Share what it noticed');
    var cta = $('#loCta');
    if (cfg.downloadUrl) { cta.textContent = 'Download for macOS'; cta.setAttribute('href', '#get'); }
    else if (s.joined) { cta.textContent = 'Back to the tour'; cta.setAttribute('href', '#tour'); }
    else { cta.textContent = 'Join the waitlist'; cta.setAttribute('href', '#get'); }
    var ep = mem.episodeMarkdown();
    $('#loPath').textContent = ep.path;
    var md = $('#loMd'); md.innerHTML = hlMd(ep.text);
  }
  $('#loCopy').addEventListener('click', function () {
    var b = this; copyText(mem.episodeMarkdown().text).then(function () { b.innerHTML = icon('check') + 'Copied'; setTimeout(function () { b.innerHTML = icon('copy') + 'Copy'; }, 1800); });
  });
  $$('[data-share]').forEach(function (b) {
    b.addEventListener('click', function () {
      var s = mem.summary();
      var text = 'A website just kept a memory of my visit: ' + plural(s.moments, 'moment') + ', ' + plural(s.redacted, 'secret') + ' masked, 0 sent anywhere. That\'s Cortex OS, for your whole Mac.';
      var url = cfg.shareUrl || location.href.split('#')[0];
      mem.log('share', 'Shared what I noticed.', { raw: 'click · share' });
      if (navigator.share) { navigator.share({ title: 'Cortex OS', text: text, url: url }).catch(function () {}); return; }
      window.open('https://twitter.com/intent/tweet?text=' + encodeURIComponent(text) + '&url=' + encodeURIComponent(url), '_blank', 'noopener');
    });
  });
  function forgetVisit() {
    closeHud();
    mem.forget();
    renderRailAll(); renderCounts(); renderMindbar(); renderFinale(); resetJoined();
    toast({ title: 'Forgotten.', msg: 'This page no longer remembers your visit, here or in your browser\'s storage. I\'ll keep noting new moments while this tab is open, unless you pause me.', timeout: 9000 });
  }
  $$('[data-forget]').forEach(function (b) { b.addEventListener('click', forgetVisit); });

  /* ======================================================================
     Wire memory events to the page
     ====================================================================== */
  var finaleEl = $('#left-off'), finaleTick = 0;
  mem.on(function (type, data) {
    if (type === 'moment') {
      addRail(data); renderCounts();
      showNoted(data);
      runPipeline(data);
      if (inView(finaleEl, 0.05)) renderFinale();
    } else if (type === 'tick') {
      renderCounts(); renderMindbar(); renderState();
      if (inView(finaleEl, 0.05) || (++finaleTick % 3 === 0)) renderFinale();
    } else if (type === 'state' || type === 'paused') {
      renderState();
    } else if (type === 'section') {
      $$('.nav-links a').forEach(function (a) { a.classList.toggle('is-here', NAVMAP[data] === a.getAttribute('href')); });
      if (data === 'finale') renderFinale();
    } else if (type === 'return') {
      if (data.seconds >= 20) {
        toast({ title: 'Welcome back.', sub: 'You were away for ' + mem.duration(data.seconds) + '.', msg: data.title ? 'You were in ' + data.title + '. I kept your place.' : 'I kept your place.', actions: [{ label: 'Where was I?', fn: function () { openHud('Where did I leave off?'); } }, { label: 'Thanks' }], timeout: 12000 });
      }
    }
  });
  renderRailAll(); renderCounts(); renderMindbar(); renderState(); renderFinale();

  /* returning visitor: the "Welcome back" card from the app (WF 09) */
  (function welcomeBack() {
    var p = mem.prev;
    if (!p || !p.last || Date.now() - p.last < 45000) return;
    var items = [];
    if (p.lastSectionTitle) items.push({ icon: 'history', text: 'You were reading ' + p.lastSectionTitle });
    if (p.screens && p.screens.length) items.push({ icon: 'monitor', text: 'You\'d opened ' + p.screens.length + ' of ' + TOTAL_SCREENS + ' screens in the tour' });
    if (p.redacted) items.push({ icon: 'shield', text: plural(p.redacted, 'secret') + ' masked, none kept' });
    items.push({ icon: 'mail', text: p.joined ? 'You\'re already on the waitlist' : 'You hadn\'t joined the waitlist yet' });
    setTimeout(function () {
      toast({
        title: 'Welcome back.', sub: 'Here\'s where you left off ' + mem.relDay(p.last) + '.', items: items,
        actions: [
          p.lastSection ? { label: 'Restore where I was', arrow: true, fn: function () { scrollToEl($('[data-memory="' + p.lastSection + '"]')); } } : { label: 'Take the tour', fn: function () { scrollToEl($('#tour')); } },
          { label: 'Later' }
        ]
      });
    }, reduce ? 300 : 2000);
  })();

  /* Cortex asks Alex's question the first time the Ask section comes into view */
  (function () {
    var ask = $('#ask'), fired = false;
    function go() { if (fired) return; fired = true; setTimeout(heroDemo, reduce ? 0 : 450); }
    if (!window.IntersectionObserver) { go(); return; }
    var io = new IntersectionObserver(function (es) { if (es[0].isIntersecting) { go(); io.disconnect(); } }, { threshold: 0.45 });
    io.observe($('#heroHud'));
  })();
})();
