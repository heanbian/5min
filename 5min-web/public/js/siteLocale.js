/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Client-side language for about / FAQ / privacy / terms.
 * Canonical HTML stays zh-CN; this script follows the app UI language.
 */

import {
  LOCALE_CODES,
  LOCALE_NATIVE_NAMES,
  STORAGE_KEY,
  detectLocale,
  ensureLocale,
  resolveLocale,
} from './i18n/locales.js';
import { siteCopy } from './i18n/siteCopy.js';

const page = document.body?.dataset?.sitePage || '';

const pickLocale = () => {
  try {
    const fromQuery = resolveLocale(new URLSearchParams(location.search).get('lang'));
    if (fromQuery) return fromQuery;
  } catch {
    /* ignore */
  }
  return detectLocale();
};

const applyPack = async (locale) => {
  const pack = await ensureLocale(locale);
  const copy = siteCopy[locale] || siteCopy['zh-CN'];
  const pageCopy = copy?.pages?.[page];
  if (!pageCopy) return;

  document.documentElement.lang = pack.htmlLang || locale;
  document.documentElement.dir = 'ltr';
  document.documentElement.dataset.script = pack.dir === 'rtl' ? 'rtl' : 'ltr';
  document.title = pageCopy.title;
  const main = document.querySelector('main');
  if (!main) return;

  const brand = document.querySelector('.brand-row a span');
  const brandLink = document.querySelector('.brand-row a');
  if (brand) brand.textContent = copy.brand;
  if (brandLink) brandLink.setAttribute('aria-label', copy.homeAria);

  const head = document.querySelector('.page-head');
  if (head) {
    const h1 = head.querySelector('h1');
    const meta = head.querySelector('.meta');
    const lede = head.querySelector('.lede');
    if (h1) h1.innerHTML = pageCopy.h1;
    if (meta) meta.innerHTML = pageCopy.meta;
    if (lede) lede.innerHTML = pageCopy.lede;
  }

  if (page === 'faq') {
    const list = document.querySelector('.faq');
    if (list && Array.isArray(pageCopy.items)) {
      list.innerHTML = pageCopy.items
        .map((item) => `<li><h3>${item.q}</h3><p>${item.a}</p></li>`)
        .join('');
    }
  } else if (Array.isArray(pageCopy.sections)) {
    main.querySelectorAll('section.section').forEach((section, index) => {
      const block = pageCopy.sections[index];
      if (!block) return;
      const h2 = section.querySelector('h2');
      if (h2) h2.textContent = block.h2;
      const rest = [...section.children].filter((el) => el.tagName !== 'H2');
      rest.forEach((el) => el.remove());
      section.insertAdjacentHTML('beforeend', block.html);
    });
  }

  const nav = document.querySelector('.doc-nav');
  if (nav) {
    nav.setAttribute('aria-label', copy.navLabel);
    const labels = {
      './': copy.navHome,
      'donate.html': copy.navDonate,
      'knowledge.html': copy.navKnowledge,
      'download.html': copy.navDownload,
      'privacy.html': copy.navPrivacy,
      'terms.html': copy.navTerms,
      'faq.html': copy.navFaq,
      'about.html': copy.navAbout,
    };
    for (const a of nav.querySelectorAll('a')) {
      const href = a.getAttribute('href') || '';
      if (labels[href]) a.textContent = labels[href];
    }
  }
};

const mountLang = (locale) => {
  const row = document.querySelector('.brand-row');
  if (!row || row.querySelector('.site-lang')) return;
  const wrap = document.createElement('label');
  wrap.className = 'site-lang';
  const span = document.createElement('span');
  span.textContent = (siteCopy[locale] || siteCopy['zh-CN']).langLabel;
  const select = document.createElement('select');
  select.setAttribute('aria-label', span.textContent);
  for (const code of LOCALE_CODES) {
    const opt = document.createElement('option');
    opt.value = code;
    opt.textContent = LOCALE_NATIVE_NAMES[code] || code;
    if (code === locale) opt.selected = true;
    select.append(opt);
  }
  select.addEventListener('change', () => {
    const next = resolveLocale(select.value) || 'zh-CN';
    try {
      localStorage.setItem(STORAGE_KEY, next);
    } catch {
      /* ignore */
    }
    const url = new URL(location.href);
    url.searchParams.set('lang', next);
    location.assign(url.toString());
  });
  wrap.append(span, select);
  row.append(wrap);
};

void (async () => {
  if (!page) return;
  const locale = pickLocale();
  try {
    localStorage.setItem(STORAGE_KEY, locale);
  } catch {
    /* ignore */
  }
  await applyPack(locale);
  mountLang(locale);
})();
