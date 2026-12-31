// js/ai-cv-demo.js
// CVNova — AI CV demo, built with code (no video file).
// Shows the AI CV flow in 46 seconds:
//   open AI CV Maker → answer the questions (name, job title, summary) →
//   Create CV → pick a design → upload photo → Download A4 PDF → done.
// Opened from the "Watch AI CV demo" button on the home page.
// Uses the styles of css/cv-tour.css.
(function () {
  'use strict';
  if (document.getElementById('aiCvDemo')) return;

  var HTML = ''
    + '<div class="tour-overlay" id="aiCvDemo" hidden>'
    + '  <div class="tour-panel" role="dialog" aria-modal="true" aria-label="CVNova AI CV demo video">'
    + '    <div class="tour-head">'
    + '      <span class="tour-dots" aria-hidden="true"><i></i><i></i><i></i></span>'
    + '      <span class="tour-title">CVNova AI CV — make and download a CV with AI</span>'
    + '      <button type="button" class="tour-close" id="adClose" aria-label="Close demo">×</button>'
    + '    </div>'
    + '    <div class="tour-stage">'
    + '      <div class="tour-browser">'
    + '        <div class="tour-urlbar"><span>md-shihab-hossain-sheikh.github.io/CVNova/ai-cv</span></div>'
    + '        <div class="tour-screen aid-screen" id="adScreen" aria-hidden="true">'
    + '          <div class="aid-top">'
    + '            <img class="aid-logo" src="icons/logo-mark.svg" alt="" /><b>CVNova</b>'
    + '            <span class="aid-tag">✨ AI CV Maker</span>'
    + '            <span class="aid-spacer"></span>'
    + '            <span class="aid-lang"><span class="on">বাংলা</span><span>English</span></span>'
    + '          </div>'
    + '          <div class="aid-body">'
    + '            <section class="aid-chat">'
    + '              <div class="aid-chat-head"><span class="aid-bot">✨</span><div><b>CVNova</b><small>Answer in Bangla or English</small></div></div>'
    + '              <div class="aid-msg bot" id="adM1"><span>আপনার পুরো নাম কী?</span></div>'
    + '              <div class="aid-msg user" id="adM2"><span id="adAName"></span></div>'
    + '              <div class="aid-msg bot" id="adM3"><span>আপনি কোন পদে আবেদন করতে চান?</span></div>'
    + '              <div class="aid-msg user" id="adM4"><span id="adATitle"></span></div>'
    + '              <div class="aid-msg bot" id="adM5"><span>নিজের সম্পর্কে ২–৩ লাইনে লিখুন।</span></div>'
    + '              <div class="aid-msg user" id="adM6"><span id="adASum"></span></div>'
    + '              <div class="aid-input"><span id="adInputTxt">আপনার উত্তর লিখুন…</span><b class="aid-send">Send</b></div>'
    + '            </section>'
    + '            <section class="aid-result">'
    + '              <div class="aid-progress" id="adProgress">'
    + '                <span class="aid-eyebrow">Quick questions</span>'
    + '                <b>Step <span id="adStep">1</span> of 18</b>'
    + '                <div class="aid-steps"><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div>'
    + '              </div>'
    + '              <div class="aid-create" id="adCreate">'
    + '                <span>All answers are ready. Tap below to build your CV now.</span>'
    + '                <b class="aid-main-btn" id="adCreateBtn">✨ Create CV</b>'
    + '              </div>'
    + '              <div class="aid-ready" id="adReady">'
    + '                <span class="aid-eyebrow">Your CV is ready</span>'
    + '                <b>Choose any design</b>'
    + '                <div class="aid-designs" id="adDesigns">'
    + '                  <div class="aid-design" data-d="1" id="adDesignAurora"><i style="background:#4f46e5"></i><b>Aurora</b><small>Modern</small></div>'
    + '                  <div class="aid-design" data-d="2"><i style="background:#0f766e"></i><b>Nova</b><small>Minimal</small></div>'
    + '                  <div class="aid-design" data-d="3"><i style="background:#b45309"></i><b>Regent</b><small>Executive</small></div>'
    + '                </div>'
    + '                <div class="aid-paper" id="adPaper">'
    + '                  <div class="aid-p-head">'
    + '                    <span class="aid-ava" id="adAva">SA</span>'
    + '                    <div><b id="adDocName">Your Name</b><small id="adDocRole">Job title</small><em>shabnam.akter@gmail.com · Dhaka, Bangladesh</em></div>'
    + '                  </div>'
    + '                  <div class="aid-sec">Summary</div>'
    + '                  <p id="adDocSum">Your summary appears here.</p>'
    + '                  <div class="aid-sec">Experience</div>'
    + '                  <div class="aid-item"><b>Marketing Executive · PRAN-RFL Group</b><small>2022 – Present</small></div>'
    + '                  <div class="aid-item"><b>Brand Executive · ACI Limited</b><small>2020 – 2022</small></div>'
    + '                  <div class="aid-sec">Education</div>'
    + '                  <div class="aid-item"><b>BBA in Marketing</b><small>University of Dhaka · 2016 – 2020</small></div>'
    + '                  <div class="aid-sec">Skills</div>'
    + '                  <div class="aid-chips"><span>Brand Promotion</span><span>Market Research</span><span>MS Excel</span><span>Sales</span></div>'
    + '                </div>'
    + '                <div class="aid-actions">'
    + '                  <span class="aid-small" id="adPhotoBtn">📷 Change photo</span>'
    + '                  <span class="aid-small">✏️ Edit in builder</span>'
    + '                </div>'
    + '                <b class="aid-main-btn disabled" id="adDlBtn">⬇ Download A4 PDF</b>'
    + '              </div>'
    + '            </section>'
    + '          </div>'
    + '          <div class="tour-dl" id="adDl">'
    + '            <div class="tour-dl-card">'
    + '              <div class="tour-dl-title">Choose how to download</div>'
    + '              <div class="tour-dl-opts">'
    + '                <div class="tour-dl-opt free">'
    + '                  <b>Free download <i>৳0</i></b>'
    + '                  <small>PDF with a CVNova watermark. No payment. Opens right away.</small>'
    + '                  <span class="tour-dl-btn" id="adDlFree">Download free</span>'
    + '                </div>'
    + '                <div class="tour-dl-opt paid">'
    + '                  <b>Paid clean <s class="tpl-price-old">৳71</s> <i>৳42</i></b>'
    + '                  <small>Clean PDF without watermark. Template <s class="tpl-price-old">৳71</s> ৳37 + ৳5 service. Pay by bKash, admin approves.</small>'
    + '                  <span class="tour-dl-btn ghost">Pay &amp; download</span>'
    + '                </div>'
    + '              </div>'
    + '              <div class="tour-dl-done">'
    + '                <span class="tour-dl-check">✓</span>'
    + '                <b>PDF ready!</b>'
    + '                <small>A4 PDF saved to your device — print it or send it with your job application.</small>'
    + '              </div>'
    + '            </div>'
    + '          </div>'
    + '          <div class="tour-end" id="adEnd">'
    + '            <span class="tour-end-ico">✓</span>'
    + '            <strong>Your AI CV is ready</strong>'
    + '            <span>Answer a few simple questions, pick a design and download your A4 PDF — done in a few minutes.</span>'
    + '            <a href="ai-cv" class="tour-end-btn">Try the AI CV Maker →</a>'
    + '          </div>'
    + '          <svg class="tour-cursor" id="adCursor" viewBox="0 0 24 24"><path d="M5 3l14 8-6.2 1.6L10.5 19z" fill="#fff" stroke="#1e293b" stroke-width="1.6" stroke-linejoin="round"/></svg>'
    + '          <span class="tour-ripple" id="adRipple"></span>'
    + '        </div>'
    + '      </div>'
    + '      <div class="tour-chapters" id="adChapters" role="group" aria-label="AI CV demo chapters"></div>'
    + '      <div class="tour-caption" id="adCaption" aria-live="polite">Step 1 · Open the AI CV Maker — answer in Bangla or English</div>'
    + '    </div>'
    + '    <div class="tour-controls">'
    + '      <button type="button" class="tour-ctrl" id="adPlay" aria-label="Play demo">▶</button>'
    + '      <div class="tour-bar" id="adBar" role="slider" aria-label="Demo progress" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0" tabindex="0">'
    + '        <div class="tour-fill" id="adFill"></div>'
    + '      </div>'
    + '      <span class="tour-time" id="adTime">0:00 / 0:46</span>'
    + '    </div>'
    + '  </div>'
    + '</div>';

  var host = document.createElement('div');
  host.innerHTML = HTML;
  var overlay = host.firstChild;
  document.body.appendChild(overlay);

  var closeBtn = document.getElementById('adClose');
  var playBtn = document.getElementById('adPlay');
  var bar = document.getElementById('adBar');
  var fill = document.getElementById('adFill');
  var timeEl = document.getElementById('adTime');
  var screen = document.getElementById('adScreen');
  var captionEl = document.getElementById('adCaption');
  var chaptersEl = document.getElementById('adChapters');
  var cursor = document.getElementById('adCursor');
  var ripple = document.getElementById('adRipple');
  var dlDialog = document.getElementById('adDl');
  var endCard = document.getElementById('adEnd');
  var createBox = document.getElementById('adCreate');
  var readyBox = document.getElementById('adReady');
  var progressBox = document.getElementById('adProgress');
  var stepEl = document.getElementById('adStep');
  var inputTxt = document.getElementById('adInputTxt');
  var designAurora = document.getElementById('adDesignAurora');
  var dlBtn = document.getElementById('adDlBtn');
  var paper = document.getElementById('adPaper');
  var box = {
    name: document.getElementById('adAName'),
    title: document.getElementById('adATitle'),
    sum: document.getElementById('adASum'),
    docName: document.getElementById('adDocName'),
    docRole: document.getElementById('adDocRole'),
    docSum: document.getElementById('adDocSum'),
    photoBtn: document.getElementById('adPhotoBtn')
  };
  var msgs = {
    m2: document.getElementById('adM2'),
    m3: document.getElementById('adM3'),
    m4: document.getElementById('adM4'),
    m5: document.getElementById('adM5'),
    m6: document.getElementById('adM6')
  };
  var steps = Array.prototype.slice.call(overlay.querySelectorAll('.aid-steps i'));
  var msgDots = Array.prototype.slice.call(overlay.querySelectorAll('.aid-msg'));

  var DATA = {
    name: 'Shabnam Akter',
    title: 'Marketing Executive',
    summary: '3 years of experience in brand marketing. I plan campaigns, work with agencies and track results with clear reports.'
  };

  // Timeline in seconds. Total 46.
  var T = {
    qName: [2.6, 6.4],
    qTitle: [9.4, 12.8],
    qSummary: [16.0, 21.6],
    createShow: 23.0,
    createClick: 26.2,
    designShow: 27.0,
    designClick: 29.6,
    photo: 31.0,
    dlClick: 34.4,
    dlFreeClick: 39.4,
    end: 43.0,
    total: 46.0
  };
  var TOTAL = T.total;

  var PH = [
    { sel: '#adCreateBtn', move: [24.6, 25.4], click: T.createClick },
    { sel: '#adDesignAurora', move: [28.4, 29.0], click: T.designClick },
    { sel: '#adPhotoBtn', move: [30.2, 30.7], click: T.photo },
    { sel: '#adDlBtn', move: [33.2, 34.0], click: T.dlClick },
    { sel: '#adDlFree', move: [38.0, 39.0], click: T.dlFreeClick }
  ];

  var CHAPTERS = [
    { at: 0, label: 'AI CV Maker' },
    { at: 2.6, label: 'Questions' },
    { at: 23, label: 'Create CV' },
    { at: 27, label: 'Design' },
    { at: 31, label: 'Photo' },
    { at: 34.4, label: 'Download' }
  ];
  var chapterBtns = [];

  var reduceMotion = false;
  try { reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) {}

  var t = 0;
  var playing = false;
  var rafId = 0;
  var lastTs = 0;
  var rippleDone = {};
  var lastFocus = null;

  function clamp(v, a, b) { return Math.max(a, Math.min(b, v)); }
  function ease(p) { return p < 0.5 ? 2 * p * p : -1 + (4 - 2 * p) * p; }
  function typed(text, range, time) {
    var p = clamp((time - range[0]) / (range[1] - range[0]), 0, 1);
    return text.slice(0, Math.round(text.length * p));
  }
  function fmt(sec) {
    var s = Math.max(0, Math.floor(sec));
    return '0:' + String(s % 60).padStart(2, '0');
  }

  function captionFor(s) {
    if (s < T.qName[0]) return 'Step 1 · Open the AI CV Maker — answer in Bangla or English';
    if (s < T.qTitle[0] - 0.4) return 'Step 2 · Type your full name — the AI writes the CV around you';
    if (s < T.qSummary[0] - 0.4) return 'Step 3 · Choose the job title you are applying for';
    if (s < T.createShow - 0.4) return 'Step 4 · Write 2–3 lines about yourself — optional questions can be skipped';
    if (s < T.designShow) return 'Step 5 · All answers are ready — tap “Create CV”';
    if (s < T.photo - 0.4) return 'Step 6 · Pick any design — the full CV preview appears at once';
    if (s < T.dlClick - 0.4) return 'Step 7 · Add one clear photo — JPG or PNG';
    if (s < T.end) return 'Step 8 · Download the A4 PDF — free with watermark, or clean paid by bKash';
    return 'Done! A full CV made with AI — try it free on CVNova';
  }

  function screenPoint(sel) {
    var el = overlay.querySelector(sel);
    if (!el) return null;
    var sRect = screen.getBoundingClientRect();
    var r = el.getBoundingClientRect();
    if (!r.width && !r.height) return null;
    return { x: r.left - sRect.left + r.width * 0.55, y: r.top - sRect.top + r.height * 0.55 };
  }
  function cornerPoint() {
    var sRect = screen.getBoundingClientRect();
    return { x: sRect.width - 18, y: sRect.height - 12 };
  }
  function fireRipple(key, pt) {
    if (!ripple || rippleDone[key]) return;
    rippleDone[key] = true;
    ripple.style.left = Math.round(pt.x) + 'px';
    ripple.style.top = Math.round(pt.y) + 'px';
    ripple.classList.remove('go');
    void ripple.offsetWidth;
    ripple.classList.add('go');
  }

  function buildChapters() {
    if (!chaptersEl) return;
    chaptersEl.innerHTML = '';
    chapterBtns = CHAPTERS.map(function (ch, i) {
      var b = document.createElement('button');
      b.type = 'button';
      b.className = 'tour-chapter';
      b.textContent = (i + 1) + '. ' + ch.label;
      b.addEventListener('click', function () {
        seek(ch.at + 0.01);
        if (!playing) play();
      });
      chaptersEl.appendChild(b);
      return b;
    });
  }

  function render(time) {
    var s = time;

    /* ---------- Questions ---------- */
    var showName = s >= T.qName[0] - 0.4 && s < T.qTitle[0] - 0.4;
    var name = typed(DATA.name, T.qName, time);
    var titleTyping = s >= T.qTitle[0] && s < T.qSummary[0] - 0.4;
    var title = typed(DATA.title, T.qTitle, time);
    var sumTyping = s >= T.qSummary[0] && s < T.createShow - 0.4;
    var sum = typed(DATA.summary, T.qSummary, time);

    if (showName) inputTxt.textContent = name || 'আপনার উত্তর লিখুন…';
    else if (titleTyping) inputTxt.textContent = title || 'আপনার উত্তর লিখুন…';
    else if (sumTyping) inputTxt.textContent = sum || 'আপনার উত্তর লিখুন…';
    else inputTxt.textContent = 'আপনার উত্তর লিখুন…';

    if (msgs.m2) msgs.m2.classList.toggle('show', !!name);
    if (box.name) box.name.textContent = name;
    if (msgs.m3) msgs.m3.classList.toggle('show', !!name && s >= T.qTitle[0] - 0.3);
    if (msgs.m4) msgs.m4.classList.toggle('show', !!title);
    if (box.title) box.title.textContent = title;
    if (msgs.m5) msgs.m5.classList.toggle('show', !!title && s >= T.qSummary[0] - 0.3);
    if (msgs.m6) msgs.m6.classList.toggle('show', !!sum);
    if (box.sum) box.sum.textContent = sum;

    /* ---------- Progress ---------- */
    var answered = (name ? 1 : 0) + (title ? 1 : 0) + (sum ? 1 : 0);
    var step = clamp(Math.round(1 + (answered / 3) * 17), 1, 18);
    if (stepEl) stepEl.textContent = String(s >= T.createShow ? 18 : step);
    steps.forEach(function (el, i) {
      el.classList.toggle('on', s >= T.createShow || i < Math.round((answered / 3) * steps.length));
    });

    /* ---------- Create CV ---------- */
    if (createBox) createBox.classList.toggle('show', s >= T.createShow && s < T.designShow);
    if (progressBox) progressBox.classList.toggle('hide', s >= T.createShow);

    /* ---------- Designs + preview ---------- */
    if (readyBox) readyBox.classList.toggle('show', s >= T.designShow && s < T.end);
    var picked = s >= T.designClick;
    if (designAurora) designAurora.classList.toggle('on', picked);
    if (paper) paper.classList.toggle('show', picked);
    if (dlBtn) {
      dlBtn.classList.toggle('disabled', !(picked && s >= T.photo));
      dlBtn.classList.toggle('primary', picked && s >= T.photo);
    }
    if (box.docName) box.docName.textContent = name || 'Your Name';
    if (box.docRole) box.docRole.textContent = title || 'Job title';
    if (box.docSum) box.docSum.textContent = sum || 'Your summary appears here.';
    if (box.photoBtn) box.photoBtn.classList.toggle('done', s >= T.photo);
    if (screen) {
      screen.style.setProperty('--ta', picked ? '#4f46e5' : '#6366f1');
      screen.style.setProperty('--ta2', picked ? '#4338ca' : '#4338ca');
    }

    /* ---------- Download dialog ---------- */
    if (dlDialog) {
      dlDialog.classList.toggle('show', s >= T.dlClick && s < T.end);
      dlDialog.classList.toggle('done', s >= T.dlFreeClick);
    }

    /* ---------- End card ---------- */
    if (endCard) endCard.classList.toggle('show', s >= T.end);

    /* ---------- Cursor ---------- */
    if (cursor) {
      var active = -1;
      for (var i = 0; i < PH.length; i++) {
        if (s >= PH[i].move[0] && s <= PH[i].click + 0.65) { active = i; break; }
      }
      if (active >= 0) {
        var ph = PH[active];
        var to = screenPoint(ph.sel);
        var from = active === 0 ? cornerPoint() : (screenPoint(PH[active - 1].sel) || cornerPoint());
        if (!to) to = from;
        var p = ease(clamp((s - ph.move[0]) / (ph.move[1] - ph.move[0]), 0, 1));
        var px = from.x + (to.x - from.x) * p;
        var py = from.y + (to.y - from.y) * p;
        var pressing = s >= ph.click - 0.14 && s <= ph.click + 0.08;
        cursor.classList.add('show');
        cursor.classList.toggle('press', pressing);
        var scale = pressing ? 0.82 : 1;
        cursor.style.transform = 'translate(' + Math.round(px - 4) + 'px,' + Math.round(py - 4) + 'px) scale(' + scale + ')';
        if (s >= ph.click && s <= ph.click + 0.55) fireRipple(ph.sel + '#' + active, to);
      } else {
        cursor.classList.remove('show', 'press');
      }
    }

    /* ---------- Caption + chapters + progress ---------- */
    if (captionEl) captionEl.textContent = captionFor(s);
    if (chapterBtns.length) {
      var activeCh = 0;
      for (var c = 0; c < CHAPTERS.length; c++) if (s >= CHAPTERS[c].at) activeCh = c;
      chapterBtns.forEach(function (b, i) {
        b.classList.toggle('on', i === activeCh);
        b.classList.toggle('done', i < activeCh);
      });
    }
    var pct = clamp(time / TOTAL, 0, 1) * 100;
    if (fill) fill.style.width = pct + '%';
    if (bar) bar.setAttribute('aria-valuenow', String(Math.round(pct)));
    if (timeEl) timeEl.textContent = fmt(time) + ' / ' + fmt(TOTAL);
    if (playBtn) {
      var ended = time >= TOTAL - 0.01;
      playBtn.textContent = playing ? '❚❚' : (ended ? '↻' : '▶');
      playBtn.setAttribute('aria-label', playing ? 'Pause demo' : (ended ? 'Replay demo' : 'Play demo'));
    }
  }

  function resetAll() {
    rippleDone = {};
    if (ripple) ripple.classList.remove('go');
    if (cursor) cursor.classList.remove('show', 'press');
  }

  function frame(ts) {
    if (!playing) return;
    if (!lastTs) lastTs = ts;
    var dt = (ts - lastTs) / 1000;
    lastTs = ts;
    if (dt > 0.2) dt = 0.2;
    t += dt;
    if (t >= TOTAL) { t = TOTAL; playing = false; }
    render(t);
    if (playing) rafId = requestAnimationFrame(frame);
  }

  function play() {
    if (playing) return;
    if (t >= TOTAL - 0.01) { t = 0; resetAll(); }
    playing = true;
    lastTs = 0;
    render(t);
    rafId = requestAnimationFrame(frame);
  }
  function pause() {
    if (!playing) return;
    playing = false;
    if (rafId) cancelAnimationFrame(rafId);
    render(t);
  }
  function seek(time) {
    t = clamp(time, 0, TOTAL);
    resetAll();
    PH.forEach(function (ph, i) { if (t >= ph.click) rippleDone[ph.sel + '#' + i] = true; });
    render(t);
    if (playing) lastTs = 0;
  }

  function openDemo() {
    lastFocus = document.activeElement;
    overlay.hidden = false;
    document.body.style.overflow = 'hidden';
    t = 0;
    resetAll();
    if (reduceMotion) {
      t = TOTAL;
      render(t);
    } else {
      render(0);
      play();
    }
    if (playBtn) playBtn.focus({ preventScroll: true });
  }
  function closeDemo() {
    pause();
    overlay.hidden = true;
    document.body.style.overflow = '';
    if (lastFocus && lastFocus.focus) lastFocus.focus({ preventScroll: true });
    lastFocus = null;
  }

  buildChapters();

  if (closeBtn) closeBtn.addEventListener('click', closeDemo);
  overlay.addEventListener('click', function (e) {
    if (e.target === overlay) closeDemo();
  });
  document.addEventListener('keydown', function (e) {
    if (overlay.hidden) return;
    if (e.key === 'Escape') { closeDemo(); e.preventDefault(); }
    else if (e.key === ' ' && e.target === document.body) {
      e.preventDefault();
      if (playing) pause(); else play();
    }
  });

  if (playBtn) playBtn.addEventListener('click', function () {
    if (playing) pause(); else play();
  });
  if (bar) bar.addEventListener('click', function (e) {
    var r = bar.getBoundingClientRect();
    var ratio = clamp((e.clientX - r.left) / r.width, 0, 1);
    seek(ratio * TOTAL);
    if (!playing) play();
  });

  document.addEventListener('visibilitychange', function () {
    if (document.hidden && playing) pause();
  });
  window.addEventListener('resize', function () {
    if (!overlay.hidden && !playing) render(t);
  });

  window.CVNovaAiDemo = { open: openDemo, close: closeDemo };
})();
