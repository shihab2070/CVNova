// js/builder-demo.js
// CVNova — "Builder CV" demo, built with code (no video file).
// Shows how to create a CV in the Builder and download it in 56 seconds:
//   open Builder → type personal details → add photo → write summary →
//   experience / education / skills → + Add section → Style & colors →
//   CV score → Download PDF → free or paid clean PDF → done.
// Opened from the "Watch Builder demo" button on the home page.
// Uses the styles of css/cv-tour.css.
(function () {
  'use strict';
  if (document.getElementById('builderDemo')) return;

  var HTML = ''
    + '<div class="tour-overlay" id="builderDemo" hidden>'
    + '  <div class="tour-panel" role="dialog" aria-modal="true" aria-label="CVNova Builder CV demo video">'
    + '    <div class="tour-head">'
    + '      <span class="tour-dots" aria-hidden="true"><i></i><i></i><i></i></span>'
    + '      <span class="tour-title">CVNova Builder CV — create and download a CV in 56 seconds</span>'
    + '      <button type="button" class="tour-close" id="bdClose" aria-label="Close demo">×</button>'
    + '    </div>'
    + '    <div class="tour-stage">'
    + '      <div class="tour-browser">'
    + '        <div class="tour-urlbar"><span>md-shihab-hossain-sheikh.github.io/CVNova/builder?t=aurora</span></div>'
    + '        <div class="tour-screen bd-screen" id="bdScreen" aria-hidden="true">'
    + '          <section class="tour-scene tour-builder bd-scene tour-active">'
    + '            <div class="tb-top">'
    + '              <span class="tb-back">← Templates</span>'
    + '              <b class="tb-name">Aurora</b>'
    + '              <span class="tb-tag">Modern</span>'
    + '              <span class="tb-spacer"></span>'
    + '              <span class="tb-saved" id="bdSaved">✓ Saved</span>'
    + '              <span class="tb-btn">💾 Save</span>'
    + '              <span class="tb-btn" id="bdStyleBtn">🎨 Style &amp; colors</span>'
    + '              <span class="tb-btn primary" id="bdDownload">⬇ Download PDF</span>'
    + '            </div>'
    + '            <div class="tb-body">'
    + '              <aside class="tb-form">'
    + '                <div class="tb-block">'
    + '                  <div class="tb-btitle"><i>1</i> Personal details</div>'
    + '                  <div class="bd-grid2">'
    + '                    <label class="tb-field" data-f="name"><span>Full name</span><b id="bdFName" class="ph">Type your name…</b></label>'
    + '                    <label class="tb-field" data-f="title"><span>Job title</span><b id="bdFTitle" class="ph">Job title…</b></label>'
    + '                    <label class="tb-field" data-f="email"><span>Email</span><b id="bdFEmail" class="ph">you@email.com</b></label>'
    + '                    <label class="tb-field" data-f="phone"><span>Phone</span><b id="bdFPhone" class="ph">+880 1XXX XXXXXX</b></label>'
    + '                  </div>'
    + '                  <div class="bd-photo" id="bdPhoto"><i id="bdPhotoIco">＋</i><span id="bdPhotoTxt">Upload photo — JPG / PNG</span></div>'
    + '                </div>'
    + '                <div class="tb-block">'
    + '                  <div class="tb-btitle"><i>2</i> Profile summary</div>'
    + '                  <label class="tb-field" data-f="summary"><span>Write 2–3 lines about you</span><b id="bdFSummary" class="ph">Write 2 lines about yourself…</b></label>'
    + '                </div>'
    + '                <div class="tb-block tb-reveal" data-r="exp">'
    + '                  <div class="tb-btitle"><i>3</i> Experience</div>'
    + '                  <div class="tb-item"><b>Senior Software Engineer</b><small>CloudNest · 2022 – Present</small></div>'
    + '                  <div class="tb-item"><b>Software Engineer</b><small>PixelWorks · 2019 – 2022</small></div>'
    + '                </div>'
    + '                <div class="tb-block tb-reveal" data-r="edu">'
    + '                  <div class="tb-btitle"><i>4</i> Education</div>'
    + '                  <div class="tb-item"><b>BSc in Computer Science</b><small>BUET · 2015 – 2019</small></div>'
    + '                </div>'
    + '                <div class="tb-block tb-reveal" data-r="skills">'
    + '                  <div class="tb-btitle"><i>5</i> Skills</div>'
    + '                  <div class="tb-skills"><span>React</span><span>Node.js</span><span>TypeScript</span><span>PostgreSQL</span></div>'
    + '                </div>'
    + '                <div class="tb-block tb-reveal" data-r="proj">'
    + '                  <div class="tb-btitle"><i>6</i> Projects</div>'
    + '                  <div class="tb-item"><b>FinTrack</b><small>Budgeting dashboard · React</small></div>'
    + '                </div>'
    + '                <div class="tb-add" id="bdAddSection">＋ Add section</div>'
    + '              </aside>'
    + '              <div class="tb-prev">'
    + '                <div class="tb-paper" id="bdPaper">'
    + '                  <div class="tb-p-head">'
    + '                    <div class="tb-p-ava bd-ava" id="bdAva"></div>'
    + '                    <div>'
    + '                      <b id="bdDocName">Your Name</b>'
    + '                      <small id="bdDocRole">Job title</small>'
    + '                      <em id="bdDocEmail">you@email.com · Dhaka, Bangladesh</em>'
    + '                    </div>'
    + '                  </div>'
    + '                  <div class="tb-p-sec">Summary</div>'
    + '                  <p class="tb-p-text" id="bdDocSummary">Your summary appears here as you type.</p>'
    + '                  <div class="tb-p-sec tb-reveal" data-r="exp">Experience</div>'
    + '                  <div class="tb-p-item tb-reveal" data-r="exp"><b>Senior Software Engineer · CloudNest</b><small>2022 – Present</small><span>Led the rebuild of the customer portal and cut load time by 45%.</span></div>'
    + '                  <div class="tb-p-item tb-reveal" data-r="exp"><b>Software Engineer · PixelWorks</b><small>2019 – 2022</small><span>Built booking and payment flows used by 40k users.</span></div>'
    + '                  <div class="tb-p-sec tb-reveal" data-r="edu">Education</div>'
    + '                  <div class="tb-p-item tb-reveal" data-r="edu"><b>BSc in Computer Science &amp; Engineering</b><small>BUET · 2015 – 2019</small></div>'
    + '                  <div class="tb-p-sec tb-reveal" data-r="skills">Skills</div>'
    + '                  <div class="tb-p-chips tb-reveal" data-r="skills"><span>React</span><span>Node.js</span><span>TypeScript</span><span>PostgreSQL</span></div>'
    + '                  <div class="tb-p-sec tb-reveal" data-r="proj">Projects</div>'
    + '                  <div class="tb-p-item tb-reveal" data-r="proj"><b>FinTrack</b><small>Open-source budgeting dashboard · React</small></div>'
    + '                </div>'
    + '                <div class="tour-style-panel" id="bdStylePanel">'
    + '                  <div class="tsp-head"><b>Style &amp; Colors</b><span class="tsp-close" id="bdStyleClose">×</span></div>'
    + '                  <div class="tsp-label">Quick styles</div>'
    + '                  <div class="tsp-looks">'
    + '                    <span class="tsp-look" data-look="1"><i style="background:#4f46e5"></i>Classic</span>'
    + '                    <span class="tsp-look" data-look="2" id="bdLook2"><i style="background:#0d9488"></i>Teal fresh</span>'
    + '                    <span class="tsp-look" data-look="3"><i style="background:#1d4ed8"></i>Navy</span>'
    + '                    <span class="tsp-look" data-look="4"><i style="background:#b45309"></i>Warm</span>'
    + '                  </div>'
    + '                  <div class="tsp-label">Accent color</div>'
    + '                  <div class="tsp-swatches">'
    + '                    <span class="tsp-swatch" data-c="#6366f1" style="--sw:#6366f1"></span>'
    + '                    <span class="tsp-swatch" data-c="#0d9488" id="bdSwatchTeal" style="--sw:#0d9488"></span>'
    + '                    <span class="tsp-swatch" data-c="#2563eb" style="--sw:#2563eb"></span>'
    + '                    <span class="tsp-swatch" data-c="#e11d48" style="--sw:#e11d48"></span>'
    + '                    <span class="tsp-swatch" data-c="#b45309" style="--sw:#b45309"></span>'
    + '                  </div>'
    + '                  <div class="tsp-label">Font</div>'
    + '                  <div class="tsp-fonts"><span class="on">Inter</span><span>Poppins</span><span>Lora</span></div>'
    + '                </div>'
    + '              </div>'
    + '            </div>'
    + '          </section>'
    + '          <div class="bd-score" id="bdScore">'
    + '            <div class="bd-score-head"><b>✦ My CV score</b><span class="tsp-close" id="bdScoreClose">×</span></div>'
    + '            <div class="bd-score-ring"><span class="bd-score-num">92</span><span>Strong CV! Clear contact details, a short summary, real results and the right skills.</span></div>'
    + '            <ul><li>Name, title, email and phone are present</li><li>Summary is short and easy to read</li><li>Experience has numbers and results</li><li>Skills match the job title</li></ul>'
    + '          </div>'
    + '          <div class="tour-dl" id="bdDl">'
    + '            <div class="tour-dl-card">'
    + '              <div class="tour-dl-title">Choose how to download</div>'
    + '              <div class="tour-dl-opts">'
    + '                <div class="tour-dl-opt free">'
    + '                  <b>Free download <i>৳0</i></b>'
    + '                  <small>PDF with a CVNova watermark. No payment. Opens right away.</small>'
    + '                  <span class="tour-dl-btn" id="bdDlFree">Download free</span>'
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
    + '          <div class="tour-end" id="bdEnd">'
    + '            <span class="tour-end-ico">✓</span>'
    + '            <strong>A complete CV in the Builder</strong>'
    + '            <span>Personal details, photo, summary, experience, education, skills, projects, style, score and A4 PDF — all in one place.</span>'
    + '            <a href="builder?t=aurora" class="tour-end-btn">Try the Builder →</a>'
    + '          </div>'
    + '          <svg class="tour-cursor" id="bdCursor" viewBox="0 0 24 24"><path d="M5 3l14 8-6.2 1.6L10.5 19z" fill="#fff" stroke="#1e293b" stroke-width="1.6" stroke-linejoin="round"/></svg>'
    + '          <span class="tour-ripple" id="bdRipple"></span>'
    + '        </div>'
    + '      </div>'
    + '      <div class="tour-chapters" id="bdChapters" role="group" aria-label="Builder demo chapters"></div>'
    + '      <div class="tour-caption" id="bdCaption" aria-live="polite">Step 1 · Open the Builder and start with a ready template</div>'
    + '    </div>'
    + '    <div class="tour-controls">'
    + '      <button type="button" class="tour-ctrl" id="bdPlay" aria-label="Play demo">▶</button>'
    + '      <div class="tour-bar" id="bdBar" role="slider" aria-label="Demo progress" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0" tabindex="0">'
    + '        <div class="tour-fill" id="bdFill"></div>'
    + '      </div>'
    + '      <span class="tour-time" id="bdTime">0:00 / 0:56</span>'
    + '    </div>'
    + '  </div>'
    + '</div>';

  var host = document.createElement('div');
  host.innerHTML = HTML;
  var overlay = host.firstChild;
  document.body.appendChild(overlay);

  var closeBtn = document.getElementById('bdClose');
  var playBtn = document.getElementById('bdPlay');
  var bar = document.getElementById('bdBar');
  var fill = document.getElementById('bdFill');
  var timeEl = document.getElementById('bdTime');
  var screen = document.getElementById('bdScreen');
  var captionEl = document.getElementById('bdCaption');
  var chaptersEl = document.getElementById('bdChapters');
  var stylePanel = document.getElementById('bdStylePanel');
  var styleBtn = document.getElementById('bdStyleBtn');
  var scoreBox = document.getElementById('bdScore');
  var dlDialog = document.getElementById('bdDl');
  var endCard = document.getElementById('bdEnd');
  var cursor = document.getElementById('bdCursor');
  var ripple = document.getElementById('bdRipple');
  var savedBadge = document.getElementById('bdSaved');
  var addSectionBtn = document.getElementById('bdAddSection');
  var paper = document.getElementById('bdPaper');
  var photoBox = document.getElementById('bdPhoto');
  var photoIco = document.getElementById('bdPhotoIco');
  var photoTxt = document.getElementById('bdPhotoTxt');
  var ava = document.getElementById('bdAva');

  var fields = {
    name: { form: overlay.querySelector('[data-f="name"]'), val: document.getElementById('bdFName') },
    title: { form: overlay.querySelector('[data-f="title"]'), val: document.getElementById('bdFTitle') },
    email: { form: overlay.querySelector('[data-f="email"]'), val: document.getElementById('bdFEmail') },
    phone: { form: overlay.querySelector('[data-f="phone"]'), val: document.getElementById('bdFPhone') },
    summary: { form: overlay.querySelector('[data-f="summary"]'), val: document.getElementById('bdFSummary') }
  };
  var doc = {
    name: document.getElementById('bdDocName'),
    role: document.getElementById('bdDocRole'),
    email: document.getElementById('bdDocEmail'),
    summary: document.getElementById('bdDocSummary')
  };
  var reveals = Array.prototype.slice.call(overlay.querySelectorAll('[data-r]'));
  var lookBtns = Array.prototype.slice.call(overlay.querySelectorAll('.tsp-look'));
  var swatches = Array.prototype.slice.call(overlay.querySelectorAll('.tsp-swatch'));

  var DATA = {
    name: 'Shihab Hossain',
    title: 'Full Stack Developer',
    email: 'shihab@email.com',
    phone: '+880 1712 345678',
    summary: 'I build fast, friendly web apps with React and Node.js. 4 years of experience in Dhaka.'
  };

  // Timeline (seconds), total 56.
  var T = {
    name: [2.8, 5.4],
    title: [5.7, 7.3],
    email: [7.6, 9.3],
    phone: [9.6, 11.2],
    photo: 12.1,
    summary: [13.6, 17.8],
    exp: 18.6,
    edu: 21.2,
    skills: 23.2,
    addClick: 25.6,
    proj: 26.2,
    styleOpen: 28.6,
    colorClick: 30.9,
    lookClick: 32.1,
    styleClose: 33.4,
    scoreOpen: 35.0,
    scoreClose: 38.2,
    dlClick: 41.2,
    dlFreeClick: 46.6,
    end: 51.2,
    total: 56.0
  };
  var TOTAL = T.total;

  // Cursor steps: move to an element, then click it.
  var PH = [
    { sel: '#bdAddSection', move: [24.7, 25.3], click: T.addClick },
    { sel: '#bdStyleBtn', move: [27.5, 28.3], click: T.styleOpen },
    { sel: '#bdSwatchTeal', move: [29.9, 30.6], click: T.colorClick },
    { sel: '#bdLook2', move: [31.2, 31.8], click: T.lookClick },
    { sel: '#bdStyleClose', move: [32.7, 33.2], click: T.styleClose },
    { sel: '#bdDownload', move: [34.0, 34.6], click: T.scoreOpen },
    { sel: '#bdScoreClose', move: [37.4, 38.0], click: T.scoreClose },
    { sel: '#bdDownload', move: [40.0, 40.9], click: T.dlClick },
    { sel: '#bdDlFree', move: [45.2, 46.1], click: T.dlFreeClick }
  ];

  var CHAPTERS = [
    { at: 0, label: 'Builder' },
    { at: 2.8, label: 'Details' },
    { at: T.photo, label: 'Photo' },
    { at: 13.6, label: 'Summary' },
    { at: T.exp, label: 'Sections' },
    { at: T.addClick, label: 'Add section' },
    { at: T.styleOpen, label: 'Style' },
    { at: T.scoreOpen, label: 'Score' },
    { at: T.dlClick, label: 'Download' }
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

  function setField(key, text, placeholder, active) {
    var f = fields[key];
    if (!f || !f.val) return;
    f.val.textContent = text || placeholder;
    f.val.classList.toggle('ph', !text);
    if (f.form) f.form.classList.toggle('on', !!active);
  }

  function captionFor(s) {
    if (s < 2.6) return 'Step 1 · Open the Builder — a ready template loads with example text';
    if (s < T.photo - 0.2) return 'Step 2 · Type personal details — the A4 preview updates live as you type';
    if (s < 13.6 - 0.2) return 'Step 3 · Upload one clear photo — JPG or PNG, it compresses by itself';
    if (s < T.exp - 0.2) return 'Step 4 · Write a short summary — 2 to 3 lines works best';
    if (s < T.addClick - 0.2) return 'Step 5 · Check experience, education and skills — remove what you do not need';
    if (s < T.styleOpen - 0.2) return 'Step 6 · Use “+ Add section” for Projects, Languages or Certificates';
    if (s < T.scoreOpen - 0.2) return 'Step 7 · Open “Style & colors” — change the color and style in one click';
    if (s < T.dlClick - 0.2) return 'Step 8 · Check “My CV score” before you download';
    if (s < T.end) return 'Step 9 · Download the A4 PDF — free with watermark, or clean paid by bKash';
    return 'Done! A full CV made in the Builder — try it free on CVNova';
  }

  function screenPoint(sel) {
    var el = overlay.querySelector(sel);
    if (!el) return null;
    var sRect = screen.getBoundingClientRect();
    var r = el.getBoundingClientRect();
    if (!r.width && !r.height) return null;
    if (r.width === 0 || r.height === 0) return null;
    return { x: r.left - sRect.left + r.width * 0.55, y: r.top - sRect.top + r.height * 0.55 };
  }
  function cornerPoint() {
    var sRect = screen.getBoundingClientRect();
    return { x: sRect.width - 16, y: sRect.height - 10 };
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

    /* ---------- Style & colors ---------- */
    if (stylePanel) stylePanel.classList.toggle('open', s >= T.styleOpen && s < T.styleClose);
    if (styleBtn) styleBtn.classList.toggle('primary', s >= T.styleOpen && s < T.styleClose);
    var pickedColor = s >= T.colorClick;
    var pickedLook = s >= T.lookClick;
    if (screen) {
      var accent = pickedColor ? '#0d9488' : '#6366f1';
      var accent2 = pickedLook ? '#134e4a' : (pickedColor ? '#0f766e' : '#4338ca');
      screen.style.setProperty('--ta', accent);
      screen.style.setProperty('--ta2', accent2);
    }
    if (paper) paper.classList.toggle('look2', pickedLook);
    swatches.forEach(function (el) {
      el.classList.toggle('on', pickedColor ? el.dataset.c === '#0d9488' : el.dataset.c === '#6366f1');
    });
    lookBtns.forEach(function (el) {
      el.classList.toggle('on', pickedLook ? el.dataset.look === '2' : el.dataset.look === '1');
    });

    /* ---------- Typing ---------- */
    var n = typed(DATA.name, T.name, time);
    var ti = typed(DATA.title, T.title, time);
    var em = typed(DATA.email, T.email, time);
    var ph = typed(DATA.phone, T.phone, time);
    var su = typed(DATA.summary, T.summary, time);

    setField('name', n, 'Type your name…', time >= T.name[0] - 0.2 && time < T.title[0]);
    setField('title', ti, 'Job title…', time >= T.title[0] - 0.2 && time < T.email[0]);
    setField('email', em, 'you@email.com', time >= T.email[0] - 0.2 && time < T.phone[0]);
    setField('phone', ph, '+880 1XXX XXXXXX', time >= T.phone[0] - 0.2 && time < T.photo);
    setField('summary', su, 'Write 2 lines about yourself…', time >= T.summary[0] - 0.2 && time < T.exp - 0.2);

    if (doc.name) doc.name.textContent = n || 'Your Name';
    if (doc.role) doc.role.textContent = ti || 'Job title';
    if (doc.email) doc.email.textContent = (em || 'you@email.com') + (ph ? ' · ' + ph : ' · Dhaka, Bangladesh');
    if (doc.summary) doc.summary.textContent = su || 'Your summary appears here as you type.';

    /* ---------- Photo ---------- */
    var hasPhoto = s >= T.photo;
    if (photoBox) photoBox.classList.toggle('has', hasPhoto);
    if (photoIco) photoIco.textContent = hasPhoto ? '✓' : '＋';
    if (photoTxt) photoTxt.textContent = hasPhoto ? 'Photo added — clear face photo ✓' : 'Upload photo — JPG / PNG';
    var initials = (n || '').trim().split(/\s+/).map(function (w) { return w.charAt(0); }).join('').slice(0, 2).toUpperCase();
    if (ava) {
      ava.classList.toggle('has', hasPhoto);
      ava.textContent = hasPhoto ? (initials || 'SH') : '';
    }

    /* ---------- Sections that get filled ---------- */
    var open = { exp: s >= T.exp, edu: s >= T.edu, skills: s >= T.skills, proj: s >= T.proj };
    reveals.forEach(function (el) {
      el.classList.toggle('in', !!open[el.dataset.r]);
    });
    if (addSectionBtn) {
      addSectionBtn.classList.toggle('added', open.proj || s >= T.addClick);
      addSectionBtn.textContent = (open.proj || s >= T.addClick) ? '✓ Projects section added' : '＋ Add section';
    }
    if (savedBadge) savedBadge.classList.toggle('show', s >= T.exp);

    /* ---------- CV score popup ---------- */
    if (scoreBox) scoreBox.classList.toggle('show', s >= T.scoreOpen && s < T.scoreClose + 0.2);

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
        var step = PH[active];
        var to = screenPoint(step.sel);
        var from = active === 0 ? cornerPoint() : (screenPoint(PH[active - 1].sel) || cornerPoint());
        if (!to) to = from;
        var p = ease(clamp((s - step.move[0]) / (step.move[1] - step.move[0]), 0, 1));
        var px = from.x + (to.x - from.x) * p;
        var py = from.y + (to.y - from.y) * p;
        var pressing = s >= step.click - 0.14 && s <= step.click + 0.08;
        cursor.classList.add('show');
        cursor.classList.toggle('press', pressing);
        var scale = pressing ? 0.82 : 1;
        cursor.style.transform = 'translate(' + Math.round(px - 4) + 'px,' + Math.round(py - 4) + 'px) scale(' + scale + ')';
        if (s >= step.click && s <= step.click + 0.55) fireRipple(step.sel + '#' + active, to);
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

  window.CVNovaBuilderDemo = { open: openDemo, close: closeDemo };
})();
