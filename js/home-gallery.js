// js/home-gallery.js
// CVNova — all CV topics are shown together on the homepage.
// Each topic previews four popular, visually distinct designs; the full
// category link opens the complete searchable library without loading 5,400
// heavy preview cards on the landing page.
import { TEMPLATES, CATEGORIES } from './templates-data.js';
import { hydrateTemplateThumbs, openTemplatePreview, bindPreviewTriggers } from './template-preview.js';

const topicsEl = document.getElementById('homeTplTabs');
const legacyGrid = document.getElementById('homeTemplateGrid');
const noteEl = document.getElementById('homeTplNote');

const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'
}[c]));

const BN_TOPICS = {
  modern: ['আধুনিক CV', 'পরিষ্কার ও সমসাময়িক ডিজাইন, আধুনিক কর্মক্ষেত্রের জন্য।'],
  professional: ['প্রফেশনাল CV', 'কর্পোরেট, ব্যাংক, ফাইন্যান্স ও অফিসের চাকরির জন্য।'],
  minimal: ['মিনিমাল CV', 'সহজ, পরিচ্ছন্ন এবং পড়তে সুবিধাজনক ডিজাইন।'],
  creative: ['ক্রিয়েটিভ CV', 'ডিজাইন, মার্কেটিং ও পোর্টফোলিওভিত্তিক কাজের জন্য।'],
  executive: ['এক্সিকিউটিভ CV', 'সিনিয়র পদ, নেতৃত্ব ও ম্যানেজমেন্টের জন্য।'],
  student: ['স্টুডেন্ট ও ফ্রেশার CV', 'শিক্ষার্থী, নতুন গ্র্যাজুয়েট ও প্রথম চাকরির জন্য।'],
  academic: ['একাডেমিক CV', 'শিক্ষকতা, গবেষণা ও উচ্চশিক্ষার জন্য।'],
  ats: ['ATS-Friendly CV', 'নিয়োগ সফটওয়্যারে সহজে পড়ার উপযোগী সরল ডিজাইন।']
};

function isBase(t) {
  return !/^(bd|en|bk|bn)-/.test(t.id);
}

let activeLang = 'en';

function picksFor(category) {
  const list = TEMPLATES
    .filter(t => t.category === category && (t.lang || 'en') === activeLang && isBase(t))
    .sort((a, b) => (b.popularity || 0) - (a.popularity || 0));

  const selected = [];
  const layouts = new Set();
  for (const template of list) {
    if (layouts.has(template.archetype)) continue;
    layouts.add(template.archetype);
    selected.push(template);
    if (selected.length === 1) break;
  }
  for (const template of list) {
    if (selected.length === 1) break;
    if (!selected.includes(template)) selected.push(template);
  }
  return selected;
}

function card(template) {
  const name = activeLang === 'bn' ? 'প্রিভিউ' : 'Preview';
  const use = activeLang === 'bn' ? 'ব্যবহার করুন' : 'Use template';
  const category = activeLang === 'bn' ? (BN_TOPICS[template.category]?.[0] || template.categoryLabel) : template.categoryLabel;
  const popularity = template.popularity >= 95
    ? (activeLang === 'bn' ? ' · সেরা পছন্দ' : ' · Top pick')
    : template.popularity >= 85 ? (activeLang === 'bn' ? ' · জনপ্রিয়' : ' · Popular') : '';
  return `
    <article class="template-card home-topic-card" data-preview-tpl="${esc(template.id)}"
      tabindex="0" role="button" aria-label="${esc(name)}: ${esc(template.name)}">
      <div class="tpl-thumb" data-tpl-id="${esc(template.id)}">
        <span class="tpl-live-badge">${activeLang === 'bn' ? 'লাইভ প্রিভিউ' : 'Live preview'}</span>
        <span class="tpl-zoom-hint">${activeLang === 'bn' ? 'সম্পূর্ণ CV দেখতে ক্লিক করুন' : 'Click to see full CV'}</span>
      </div>
      <div class="template-info">
        <div>
          <div class="name">${esc(template.name)}</div>
          <div class="cat">${esc(category)} · ${activeLang === 'bn' ? 'বাংলা' : 'English'}</div>
        </div>
        <span class="tpl-pop">★ ${esc(template.popularity)}${popularity}</span>
      </div>
      <div class="template-cta">
        <button type="button" class="btn btn-secondary btn-sm" data-preview-tpl="${esc(template.id)}">${name}</button>
        <a href="builder?t=${encodeURIComponent(template.id)}" class="btn btn-primary btn-sm">${use}</a>
      </div>
    </article>`;
}

function renderTopics() {
  if (!topicsEl) return;
  const languageTemplates = TEMPLATES.filter(t => (t.lang || 'en') === activeLang);
  topicsEl.innerHTML = CATEGORIES.map(category => {
    const count = languageTemplates.filter(t => t.category === category.id).length;
    const templates = picksFor(category.id);
    const topic = activeLang === 'bn'
      ? (BN_TOPICS[category.id] || [category.label, category.desc])
      : [category.heading, category.desc];
    return `
      <section class="home-topic-section" aria-labelledby="home-topic-${esc(category.id)}">
        <div class="home-topic-heading">
          <div class="home-topic-heading-copy">
            <span class="home-topic-kicker">${activeLang === 'bn' ? 'বিষয়ভিত্তিক CV সংগ্রহ' : 'CURATED CV COLLECTION'}</span>
            <h3 id="home-topic-${esc(category.id)}">
              <span class="home-topic-icon" aria-hidden="true">${category.icon}</span>
              ${esc(topic[0])}
            </h3>
            <p>${esc(topic[1])}</p>
          </div>
          <a class="home-topic-all" href="templates?lang=${activeLang}&amp;cat=${encodeURIComponent(category.id)}">
            ${activeLang === 'bn' ? 'সব দেখুন' : 'View all'} <span aria-hidden="true">→</span>
            <small>${count.toLocaleString()} ${activeLang === 'bn' ? 'টি ডিজাইন' : 'designs'}</small>
          </a>
        </div>
        <div class="template-grid home-topic-card-grid">${templates.map(card).join('')}</div>
      </section>`;
  }).join('');

  try { hydrateTemplateThumbs(topicsEl); } catch (error) {
    console.warn('CVNova homepage previews could not be hydrated.', error);
  }
}

function init() {
  if (!topicsEl) return;
  topicsEl.classList.add('home-topic-groups');
  topicsEl.removeAttribute('role');
  topicsEl.setAttribute('aria-label', 'CV templates grouped by topic');
  if (legacyGrid) legacyGrid.hidden = true;
  if (noteEl) noteEl.hidden = true;

  const style = document.createElement('link');
  style.rel = 'stylesheet';
  style.href = 'css/home-gallery-pro.css';
  document.head.appendChild(style);

  bindPreviewTriggers(topicsEl);
  topicsEl.addEventListener('keydown', event => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    const cardEl = event.target.closest('.home-topic-card');
    if (!cardEl || event.target !== cardEl) return;
    event.preventDefault();
    openTemplatePreview(cardEl.dataset.previewTpl);
  });

  document.querySelectorAll('[data-home-lang]').forEach(button => {
    button.addEventListener('click', () => {
      activeLang = button.dataset.homeLang === 'bn' ? 'bn' : 'en';
      document.querySelectorAll('[data-home-lang]').forEach(item => {
        const selected = item.dataset.homeLang === activeLang;
        item.classList.toggle('active', selected);
        item.setAttribute('aria-pressed', selected ? 'true' : 'false');
      });
      renderTopics();
      const browseAll = document.getElementById('homeBrowseAll');
      if (browseAll) {
        browseAll.href = 'templates?lang=' + activeLang;
        browseAll.textContent = activeLang === 'bn' ? 'সব বাংলা CV Template দেখুন →' : 'Browse all English CV templates →';
      }
    });
  });

  document.querySelectorAll('[data-home-lang]').forEach(button => {
    const selected = button.dataset.homeLang === activeLang;
    button.classList.toggle('active', selected);
    button.setAttribute('aria-pressed', selected ? 'true' : 'false');
  });
  renderTopics();
}

init();
