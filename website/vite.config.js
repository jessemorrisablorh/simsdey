import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import { PUBLIC_SEO_ROUTES, SITE_URL } from './src/data/seoRoutes.js';

function escapeHtml(value = '') {
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

function buildRouteShellHtml(route) {
  const highlights = (route.highlights || [])
    .map((item) => `<li>${escapeHtml(item)}</li>`)
    .join('');

  return `<main style="max-width:960px;margin:0 auto;padding:48px 20px;font-family:Inter,system-ui,sans-serif;color:#f8fafc">
  <header>
    <p><a href="/" style="color:#84cc16;font-weight:700;text-decoration:none">Simsdey</a></p>
    <nav aria-label="Primary">
      <a href="/esim">Buy Travel eSIM</a> |
      <a href="/numbers">Buy Virtual Phone Number</a> |
      <a href="/verify">Buy Quick Verification OTP</a> |
      <a href="/compatibility">eSIM Compatibility</a>
    </nav>
  </header>
  <h1>${escapeHtml(route.h1 || route.title)}</h1>
  <p>${escapeHtml(route.summary || route.description)}</p>
  ${highlights ? `<ul>${highlights}</ul>` : ''}
</main>`;
}

function applySeoToHtml(templateHtml, route) {
  const canonicalUrl = `${SITE_URL}${route.path === '/' ? '/' : route.path}`;
  const titleEsc = escapeHtml(route.title);
  const descEsc = escapeHtml(route.description);
  const kwEsc = escapeHtml(route.keywords || '');
  const urlEsc = escapeHtml(canonicalUrl);

  let html = templateHtml
    .replace(/<title>[\s\S]*?<\/title>/, `<title>${titleEsc}</title>`)
    .replace(/(<meta\s+name="title"\s+content=")[^"]*(")/, `$1${titleEsc}$2`)
    .replace(/(<meta\s+name="description"\s+content=")[^"]*(")/, `$1${descEsc}$2`)
    .replace(/(<meta\s+name="keywords"\s+content=")[^"]*(")/, `$1${kwEsc}$2`)
    .replace(/(<link\s+rel="canonical"\s+href=")[^"]*(")/, `$1${urlEsc}$2`)
    .replace(/(<meta\s+property="og:url"\s+content=")[^"]*(")/, `$1${urlEsc}$2`)
    .replace(/(<meta\s+property="og:title"\s+content=")[^"]*(")/, `$1${titleEsc}$2`)
    .replace(/(<meta\s+property="og:description"\s+content=")[^"]*(")/, `$1${descEsc}$2`)
    .replace(/(<meta\s+name="twitter:url"\s+content=")[^"]*(")/, `$1${urlEsc}$2`)
    .replace(/(<meta\s+name="twitter:title"\s+content=")[^"]*(")/, `$1${titleEsc}$2`)
    .replace(/(<meta\s+name="twitter:description"\s+content=")[^"]*(")/, `$1${descEsc}$2`);

  if (Array.isArray(route.jsonLd) && route.jsonLd.length > 0) {
    const graphPayload = JSON.stringify({
      '@context': 'https://schema.org',
      '@graph': route.jsonLd.map(({ '@context': _ctx, ...rest }) => rest),
    });
    html = html.replace(
      /<script id="route-jsonld" type="application\/ld\+json">[\s\S]*?<\/script>/,
      `<script id="route-jsonld" type="application/ld+json">${graphPayload}</script>`
    );
  }

  return html.replace('<div id="root"></div>', `<div id="root">${buildRouteShellHtml(route)}</div>`);
}

function seoPrerenderPlugin() {
  return {
    name: 'simsdey-seo-prerender',
    closeBundle() {
      const distDir = path.resolve(__dirname, 'dist');
      const indexPath = path.join(distDir, 'index.html');
      if (!fs.existsSync(indexPath)) return;

      const templateHtml = fs.readFileSync(indexPath, 'utf8');
      const seoDir = path.join(distDir, '_seo');
      fs.mkdirSync(seoDir, { recursive: true });

      for (const route of PUBLIC_SEO_ROUTES) {
        const rendered = applySeoToHtml(templateHtml, route);
        if (route.path === '/') {
          fs.writeFileSync(indexPath, rendered, 'utf8');
        } else {
          fs.writeFileSync(path.join(seoDir, `${route.slug}.html`), rendered, 'utf8');
        }
      }
    },
  };
}

function loadDevCatalogKeys() {
  const out = {};
  try {
    const envPath = path.resolve(__dirname, '../functions/.env');
    if (fs.existsSync(envPath)) {
      for (const line of fs.readFileSync(envPath, 'utf8').split('\n')) {
        const idx = line.indexOf('=');
        if (idx > 0 && !line.trim().startsWith('#')) {
          out[line.slice(0, idx).trim()] = line.slice(idx + 1).trim();
        }
      }
    }
  } catch (_) {}
  try {
    const dynPath = path.resolve(__dirname, 'public/api/.simsdey_catalog_keys.json');
    if (fs.existsSync(dynPath)) {
      const dyn = JSON.parse(fs.readFileSync(dynPath, 'utf8'));
      if (dyn.esim_access) out.ESIM_ACCESS_CODE = dyn.esim_access;
      if (dyn.telnyx) out.TELNYX_API_KEY = dyn.telnyx;
      if (dyn.fivesim) out.FIVESIM_API_KEY = dyn.fivesim;
      if (dyn.herosms) out.HEROSMS_API_KEY = dyn.herosms;
      if (dyn.brevo) out.BREVO_API_KEY = dyn.brevo;
    }
  } catch (_) {}
  return out;
}

const devKeys = loadDevCatalogKeys();

function parseSaPriceEntry(entry, requirePhysical = false) {
  if (!entry || typeof entry !== 'object') return null;
  if (entry.cost !== undefined && entry.count !== undefined) {
    const cost = Number(entry.cost || 0);
    const count = Number(entry.count || 0);
    const phys = entry.physicalCount !== undefined ? Number(entry.physicalCount) : null;
    if (requirePhysical && phys !== null && phys <= 0) return null;
    const effectiveCnt = (requirePhysical && phys !== null) ? phys : count;
    return cost > 0 && effectiveCnt > 0 ? { cost, count: effectiveCnt } : null;
  }
  // Support price-tier maps like { "0.45": 120, "0.60": 50 }
  let minCost = Infinity;
  let totalCount = 0;
  for (const [k, v] of Object.entries(entry)) {
    const p = Number(k);
    const cnt = typeof v === 'object' ? Number(v?.count || 0) : Number(v || 0);
    const phys = typeof v === 'object' && v?.physicalCount !== undefined ? Number(v.physicalCount) : null;
    if (requirePhysical && phys !== null && phys <= 0) continue;
    const effectiveCnt = (requirePhysical && phys !== null) ? phys : cnt;
    if (Number.isFinite(p) && p > 0 && effectiveCnt > 0) {
      totalCount += effectiveCnt;
      if (p < minCost) minCost = p;
    }
  }
  return totalCount > 0 && Number.isFinite(minCost) ? { cost: minCost, count: totalCount } : null;
}

function extractSaCountryMap(json, countryId) {
  if (!json || typeof json !== 'object') return null;
  if (json[countryId] && typeof json[countryId] === 'object') return json[countryId];
  if (json.wa || json.tg || json.go || json.ot) return json;
  const firstKey = Object.keys(json)[0];
  return firstKey && typeof json[firstKey] === 'object' ? json[firstKey] : null;
}

const SA_SERVICES = {
  whatsapp: 'wa', google: 'go', telegram: 'tg', openai: 'dr', tiktok: 'lf',
  instagram: 'ig', twitter: 'tw', facebook: 'fb', snapchat: 'fu', apple: 'wx',
  amazon: 'am', uber: 'ub', tinder: 'oi', steam: 'mt', microsoft: 'mm',
  linkedin: 'tn', netflix: 'nf', yahoo: 'mb', spotify: 'alj', reddit: 'bnl',
  paypal: 'ts', discord: 'ds', any_other: 'ot',
};
const ALLOWED_OTP_COUNTRIES = ['US', 'GB', 'CA', 'DE'];
const HERO_COUNTRY_MAP = {
  US: '187', GB: '16', CA: '36', DE: '43',
};
const FIVE_SIM_MAP = {
  US: 'usa', GB: 'england', CA: 'canada', DE: 'germany',
};
const calcSmsRetail = (w) => {
  const cost = Number(w) || 0;
  if (cost <= 0) return 1.50;
  const markedUp = cost > 1.00
    ? Math.max(2.37, cost * 1.25 + 0.55)
    : cost > 0.30
      ? cost * 1.15 + 1.22
      : cost * 1.35 + 1.12;
  return Math.max(1.50, Number(markedUp.toFixed(2)));
};
const devOtpCache = new Map();
const devEsimCache = new Map();
const devWelcomeSentSet = new Set();
let devGaTokenCache = { token: '', exp: 0 };
let devGaReportCache = { ts: 0, body: '' };

function ga4Base64Url(input) {
  return Buffer.from(input).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function getDevGa4AccessToken(sa) {
  const nowSec = Math.floor(Date.now() / 1000);
  if (devGaTokenCache.token && devGaTokenCache.exp - 60 > nowSec) {
    return devGaTokenCache.token;
  }
  const header = ga4Base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = ga4Base64Url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/analytics.readonly',
    aud: 'https://oauth2.googleapis.com/token',
    iat: nowSec,
    exp: nowSec + 3600,
  }));
  const unsigned = `${header}.${claims}`;
  const signer = crypto.createSign('RSA-SHA256');
  signer.update(unsigned);
  const sig = signer.sign(sa.private_key).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  const jwt = `${unsigned}.${sig}`;

  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });
  const tokenJson = await tokenRes.json().catch(() => ({}));
  if (!tokenRes.ok || !tokenJson.access_token) {
    throw new Error(tokenJson.error_description || tokenJson.error || `OAuth failed (${tokenRes.status})`);
  }
  devGaTokenCache = { token: tokenJson.access_token, exp: nowSec + Number(tokenJson.expires_in || 3600) };
  return tokenJson.access_token;
}

async function verifyDevFirebaseUserInfo(authHeader) {
  const token = String(authHeader || '').replace(/^Bearer\s+/i, '').trim();
  if (!token) return null;
  const apiKey = 'AIzaSyAX_Ep4FOWrqo4G5mD9g_5eQ-kC-FbrDrI';
  const r = await fetch(`https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${apiKey}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ idToken: token }),
  });
  if (!r.ok) return null;
  const uJson = await r.json().catch(() => ({}));
  const u = uJson?.users?.[0];
  if (!u?.localId) return null;
  return {
    token,
    uid: String(u.localId),
    email: String(u.email || ''),
    displayName: String(u.displayName || ''),
  };
}

async function verifyDevFirebaseAdmin(authHeader) {
  const info = await verifyDevFirebaseUserInfo(authHeader);
  if (!info) return false;
  const docRes = await fetch(`https://firestore.googleapis.com/v1/projects/simsdey/databases/(default)/documents/users/${encodeURIComponent(info.uid)}`, {
    headers: { Authorization: `Bearer ${info.token}`, Accept: 'application/json' },
  });
  if (!docRes.ok) return false;
  const docJson = await docRes.json().catch(() => ({}));
  const role = String(docJson?.fields?.role?.stringValue || '').toLowerCase();
  const isAdminFlag = Boolean(docJson?.fields?.isAdmin?.booleanValue);
  return isAdminFlag || role === 'admin' || role === 'superadmin';
}

function renderDevWelcomeEmail(tpl, vars) {
  const esc = (s) => String(s || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
  const replacePlain = (s) => String(s || '')
    .replace(/\{\{fullName\}\}/g, vars.fullName)
    .replace(/\{\{firstName\}\}/g, vars.firstName)
    .replace(/\{\{email\}\}/g, vars.email)
    .replace(/\{\{referralCode\}\}/g, vars.referralCode);
  const replaceHtml = (s) => esc(s)
    .replace(/\{\{fullName\}\}/g, esc(vars.fullName))
    .replace(/\{\{firstName\}\}/g, esc(vars.firstName))
    .replace(/\{\{email\}\}/g, esc(vars.email))
    .replace(/\{\{referralCode\}\}/g, esc(vars.referralCode));

  const subject = replacePlain(tpl.subject || 'Welcome to Simsdey!').trim() || 'Welcome to Simsdey!';
  const headline = replaceHtml(tpl.headline || '');
  const paragraphs = replaceHtml(tpl.messageBody || '').split(/\r?\n/).map((line) => {
    const t = line.trim();
    return t === '' ? '<div style="height:12px;"></div>' : `<p style="margin:0 0 8px 0;color:#CBD5E1;font-size:15px;line-height:1.6;">${t}</p>`;
  }).join('');
  const ctaText = replaceHtml(tpl.ctaText || '');
  let ctaUrl = replacePlain(tpl.ctaUrl || 'https://simsdey.com/esim').trim();
  if (!/^https?:\/\//i.test(ctaUrl)) ctaUrl = 'https://simsdey.com/esim';
  const ctaBlock = ctaText
    ? `<div style="margin:26px 0 8px 0;"><a href="${esc(ctaUrl)}" style="display:inline-block;background:#84CC16;color:#090D16;font-weight:800;font-size:14px;text-decoration:none;padding:13px 24px;border-radius:12px;">${ctaText}</a></div>`
    : '';
  const footerNote = replaceHtml(tpl.footerNote || 'Simsdey Digital Telecom • https://simsdey.com');
  const htmlContent = `<!DOCTYPE html><html><body style="margin:0;padding:24px;background:#090D16;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,sans-serif;"><table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:600px;margin:0 auto;background:#0F172A;border:1px solid #23354E;border-radius:20px;overflow:hidden;"><tr><td style="padding:28px 32px;border-bottom:1px solid #23354E;"><span style="display:inline-block;font-size:20px;font-weight:800;color:#FFFFFF;">Simsdey</span><span style="display:inline-block;margin-left:8px;padding:3px 9px;border-radius:999px;background:rgba(132,204,22,0.14);color:#84CC16;font-size:11px;font-weight:700;">GLOBAL CONNECTIVITY</span></td></tr><tr><td style="padding:32px;">${headline ? `<h1 style="margin:0 0 18px 0;color:#FFFFFF;font-size:22px;line-height:1.3;font-weight:800;">${headline}</h1>` : ''}${paragraphs}${ctaBlock}</td></tr><tr><td style="padding:18px 32px;background:#090D16;border-top:1px solid #23354E;color:#64748B;font-size:12px;">${footerNote}</td></tr></table></body></html>`;
  return { subject, htmlContent, textContent: replacePlain(tpl.messageBody || '') };
}

function devOtpCatalogPlugin() {
  return {
    name: 'simsdey-dev-otp-catalog',
    configureServer(server) {
      server.middlewares.use('/api/esimaccess/open/package/list', async (req, res, next) => {
        if ((req.method || 'GET').toUpperCase() !== 'POST') return next();
        try {
          const chunks = [];
          for await (const chunk of req) chunks.push(chunk);
          const rawBody = Buffer.concat(chunks).toString('utf8') || '{"type":"BASE"}';
          const cacheKey = rawBody.trim();
          const cached = devEsimCache.get(cacheKey);
          if (cached && Date.now() - cached.ts < 300000) {
            res.setHeader('Content-Type', 'application/json');
            res.setHeader('X-Simsdey-Cache', 'HIT');
            res.end(cached.body);
            return;
          }
          const incomingCode = String(req.headers['rt-accesscode'] || '').trim();
          const accessCode = incomingCode || (devKeys.ESIM_ACCESS_CODE || '').trim();
          const endpoints = [
            'https://api.esimaccess.com/api/v1/open/package/list',
            'https://simsdey.com/api/proxy.php?provider=esimaccess&path=open%2Fpackage%2Flist',
          ];
          let upRes = null;
          let upText = '';
          let lastErr = null;
          for (const url of endpoints) {
            try {
              const controller = new AbortController();
              const timer = setTimeout(() => controller.abort(), 30000);
              const r = await fetch(url, {
                method: 'POST',
                headers: {
                  ...(accessCode ? { 'RT-AccessCode': accessCode } : {}),
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
                body: rawBody,
                signal: controller.signal,
              });
              clearTimeout(timer);
              const txt = await r.text();
              if (r.ok) {
                upRes = r;
                upText = txt;
                break;
              }
              upRes = r;
              upText = txt;
            } catch (e) {
              lastErr = e;
            }
          }
          if (!upRes) {
            throw lastErr || new Error('Unable to reach eSIM Access API.');
          }
          if (upRes.ok) {
            try {
              const j = JSON.parse(upText);
              if (j?.success && Array.isArray(j?.obj?.packageList) && j.obj.packageList.length > 0) {
                devEsimCache.set(cacheKey, { ts: Date.now(), body: upText });
              }
            } catch (_) {}
          }
          res.statusCode = upRes.status;
          res.setHeader('Content-Type', 'application/json');
          res.end(upText);
        } catch (err) {
          res.statusCode = 502;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify({ success: false, message: err?.message || 'Unable to reach eSIM Access API.' }));
        }
      });
      server.middlewares.use('/api/proxy.php', async (req, res, next) => {
        try {
          const u = new URL(req.url || '/', 'http://localhost');
          const action = u.searchParams.get('action');
          if (action === 'sync_catalog_keys') {
            const chunks = [];
            for await (const chunk of req) chunks.push(chunk);
            const raw = Buffer.concat(chunks).toString('utf8');
            let payload = {};
            try {
              payload = JSON.parse(raw || '{}');
            } catch (_) {}
            const dynPath = path.resolve(__dirname, 'public/api/.simsdey_catalog_keys.json');
            let existing = {};
            try {
              if (fs.existsSync(dynPath)) existing = JSON.parse(fs.readFileSync(dynPath, 'utf8'));
            } catch (_) {}
            for (const k of ['esim_access', 'telnyx', 'fivesim', 'herosms', 'sms_activate', 'brevo']) {
              if (typeof payload[k] === 'string' && payload[k].trim()) {
                existing[k] = payload[k].trim();
              }
            }
            delete existing.pvadeals;
            if (existing.esim_access) devKeys.ESIM_ACCESS_CODE = existing.esim_access;
            if (existing.telnyx) devKeys.TELNYX_API_KEY = existing.telnyx;
            if (existing.fivesim) devKeys.FIVESIM_API_KEY = existing.fivesim;
            if (existing.herosms) devKeys.HEROSMS_API_KEY = existing.herosms;
            if (existing.brevo) devKeys.BREVO_API_KEY = existing.brevo;
            existing.updatedAt = new Date().toISOString();
            try {
              fs.mkdirSync(path.dirname(dynPath), { recursive: true });
              fs.writeFileSync(dynPath, JSON.stringify(existing), { mode: 0o600 });
            } catch (_) {}
            devOtpCache.clear();
            res.setHeader('Content-Type', 'application/json');
            res.end(JSON.stringify({ status: true, message: 'Server catalog keys synced cleanly.' }));
            return;
          }
          if (action === 'test_brevo') {
            res.setHeader('Content-Type', 'application/json');
            const isAdminUser = await verifyDevFirebaseAdmin(req.headers.authorization);
            if (!isAdminUser) {
              res.statusCode = 403;
              res.end(JSON.stringify({ status: false, message: 'Admin authentication required.' }));
              return;
            }
            const chunks = [];
            for await (const chunk of req) chunks.push(chunk);
            let payload = {};
            try { payload = JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}'); } catch (_) {}
            const brevoKey = String(payload.apiKey || devKeys.BREVO_API_KEY || '').trim();
            if (!brevoKey) {
              res.statusCode = 400;
              res.end(JSON.stringify({ status: false, message: 'Brevo API key is missing.' }));
              return;
            }
            const r = await fetch('https://api.brevo.com/v3/account', {
              headers: { 'api-key': brevoKey, Accept: 'application/json' },
            });
            const j = await r.json().catch(() => ({}));
            if (r.ok) {
              const planType = j?.plan?.[0]?.type || 'free';
              const credits = j?.plan?.[0]?.credits;
              res.end(JSON.stringify({
                status: true,
                message: `Brevo connected! Account: ${j.email || ''} (${planType}${credits !== undefined ? ` • ${credits} email credits` : ''}).`,
              }));
              return;
            }
            res.statusCode = r.status;
            res.end(JSON.stringify({ status: false, message: j?.message || `Brevo rejected API key (HTTP ${r.status}).` }));
            return;
          }
          if (action === 'send_welcome_email') {
            res.setHeader('Content-Type', 'application/json');
            const userInfo = await verifyDevFirebaseUserInfo(req.headers.authorization);
            if (!userInfo) {
              res.statusCode = 401;
              res.end(JSON.stringify({ status: false, message: 'Authentication required.' }));
              return;
            }
            const chunks = [];
            for await (const chunk of req) chunks.push(chunk);
            let payload = {};
            try { payload = JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}'); } catch (_) {}
            const testMode = Boolean(payload.testMode);
            let toEmail = userInfo.email;
            if (testMode) {
              const isAdminUser = await verifyDevFirebaseAdmin(req.headers.authorization);
              if (!isAdminUser) {
                res.statusCode = 403;
                res.end(JSON.stringify({ status: false, message: 'Administrator access required.' }));
                return;
              }
              toEmail = String(payload.toEmail || userInfo.email || '').trim();
              if (!toEmail.includes('@')) {
                res.statusCode = 400;
                res.end(JSON.stringify({ status: false, message: 'Enter a valid test email address.' }));
                return;
              }
            } else if (devWelcomeSentSet.has(userInfo.uid)) {
              res.end(JSON.stringify({ status: true, alreadySent: true }));
              return;
            }

            const brevoKey = String((testMode && payload.apiKey) || devKeys.BREVO_API_KEY || '').trim();
            if (!brevoKey) {
              res.end(JSON.stringify({ status: false, configured: false, message: 'Brevo API key is not configured yet.' }));
              return;
            }

            const uDocRes = await fetch(`https://firestore.googleapis.com/v1/projects/simsdey/databases/(default)/documents/users/${encodeURIComponent(userInfo.uid)}`, {
              headers: { Authorization: `Bearer ${userInfo.token}`, Accept: 'application/json' },
            });
            const uDoc = uDocRes.ok ? await uDocRes.json().catch(() => ({})) : {};
            const uFields = uDoc?.fields || {};
            if (!testMode && uFields?.welcomeEmailSent?.booleanValue === true) {
              devWelcomeSentSet.add(userInfo.uid);
              res.end(JSON.stringify({ status: true, alreadySent: true }));
              return;
            }

            let tpl = {
              enabled: true,
              senderName: 'Simsdey',
              senderEmail: 'jmorris547@gmail.com',
              replyToEmail: 'support@simsdey.com',
              subject: 'Welcome to Simsdey, {{fullName}}!',
              headline: 'Your Global Connectivity Account Is Ready',
              messageBody: 'Hi {{fullName}},\n\nWelcome to Simsdey! Your account ({{email}}) is now active.\n\nYour personal invite code is {{referralCode}}.',
              ctaText: 'Explore Simsdey Marketplace',
              ctaUrl: 'https://simsdey.com/esim',
              footerNote: 'Simsdey Digital Telecom • https://simsdey.com',
            };
            if (testMode && payload.templateOverride && typeof payload.templateOverride === 'object') {
              tpl = { ...tpl, ...payload.templateOverride };
            } else {
              const tRes = await fetch('https://firestore.googleapis.com/v1/projects/simsdey/databases/(default)/documents/admin_settings/welcome_email', {
                headers: { Authorization: `Bearer ${userInfo.token}`, Accept: 'application/json' },
              });
              if (tRes.ok) {
                const tDoc = await tRes.json().catch(() => ({}));
                const tf = tDoc?.fields || {};
                if (tf.enabled?.booleanValue !== undefined) tpl.enabled = Boolean(tf.enabled.booleanValue);
                for (const k of ['senderName', 'senderEmail', 'replyToEmail', 'subject', 'headline', 'messageBody', 'ctaText', 'ctaUrl', 'footerNote']) {
                  if (tf[k]?.stringValue !== undefined) tpl[k] = String(tf[k].stringValue);
                }
              }
            }

            if (!testMode && !tpl.enabled) {
              res.end(JSON.stringify({ status: true, skipped: true }));
              return;
            }

            const fullName = String(uFields?.fullName?.stringValue || userInfo.displayName || toEmail.split('@')[0] || 'Traveler').trim();
            const firstName = fullName.split(/\s+/)[0] || fullName;
            const referralCode = String(uFields?.referralCode?.stringValue || 'SIMSDEY').trim() || 'SIMSDEY';
            const rendered = renderDevWelcomeEmail(tpl, { fullName, firstName, email: toEmail, referralCode });

            const bRes = await fetch('https://api.brevo.com/v3/smtp/email', {
              method: 'POST',
              headers: { 'api-key': brevoKey, 'Content-Type': 'application/json', Accept: 'application/json' },
              body: JSON.stringify({
                sender: { name: tpl.senderName || 'Simsdey', email: tpl.senderEmail || 'jmorris547@gmail.com' },
                to: [{ email: toEmail, name: fullName }],
                ...(tpl.replyToEmail ? { replyTo: { email: tpl.replyToEmail, name: tpl.senderName || 'Simsdey' } } : {}),
                subject: rendered.subject,
                htmlContent: rendered.htmlContent,
                textContent: rendered.textContent,
                tags: [testMode ? 'welcome_test' : 'welcome_signup'],
              }),
            });
            const bJson = await bRes.json().catch(() => ({}));
            if (bRes.ok) {
              if (!testMode) {
                devWelcomeSentSet.add(userInfo.uid);
                await fetch(`https://firestore.googleapis.com/v1/projects/simsdey/databases/(default)/documents/users/${encodeURIComponent(userInfo.uid)}?updateMask.fieldPaths=welcomeEmailSent&updateMask.fieldPaths=welcomeEmailSentAt`, {
                  method: 'PATCH',
                  headers: { Authorization: `Bearer ${userInfo.token}`, 'Content-Type': 'application/json' },
                  body: JSON.stringify({
                    fields: {
                      welcomeEmailSent: { booleanValue: true },
                      welcomeEmailSentAt: { stringValue: new Date().toISOString() },
                    },
                  }),
                }).catch(() => {});
              }
              res.end(JSON.stringify({
                status: true,
                messageId: bJson?.messageId || '',
                message: testMode ? `Test welcome email sent to ${toEmail} via Brevo!` : 'Welcome email sent.',
              }));
              return;
            }
            res.statusCode = bRes.status;
            res.end(JSON.stringify({ status: false, message: bJson?.message || `Brevo send failed (HTTP ${bRes.status}).` }));
            return;
          }
          if (action === 'ga4_report') {
            res.setHeader('Content-Type', 'application/json');
            const isAdminUser = await verifyDevFirebaseAdmin(req.headers.authorization);
            if (!isAdminUser) {
              res.statusCode = 403;
              res.end(JSON.stringify({ status: false, message: 'Admin authentication required.' }));
              return;
            }
            const propertyId = '571571755';
            const saPath = path.resolve(__dirname, 'public/api/.ga_service_account.json');
            if (!fs.existsSync(saPath)) {
              res.end(JSON.stringify({
                status: false,
                configured: false,
                permissionPending: false,
                propertyId,
                message: 'Place your Google Cloud service account JSON key at website/public/api/.ga_service_account.json to display live GA4 reports.',
              }));
              return;
            }
            const forceRefresh = u.searchParams.get('refresh') === '1';
            if (!forceRefresh && devGaReportCache.body && Date.now() - devGaReportCache.ts < 60000) {
              res.end(devGaReportCache.body);
              return;
            }
            const sa = JSON.parse(fs.readFileSync(saPath, 'utf8'));
            const accessToken = await getDevGa4AccessToken(sa);
            const runGa = async (endpoint, payload) => {
              const r = await fetch(`https://analyticsdata.googleapis.com/v1beta/properties/${propertyId}:${endpoint}`, {
                method: 'POST',
                headers: { Authorization: `Bearer ${accessToken}`, 'Content-Type': 'application/json' },
                body: JSON.stringify(payload),
              });
              const j = await r.json().catch(() => ({}));
              return { status: r.status, json: j };
            };
            const rt = await runGa('runRealtimeReport', { metrics: [{ name: 'activeUsers' }] });
            if (rt.status === 403 || rt.status === 401) {
              res.end(JSON.stringify({
                status: false,
                configured: true,
                permissionPending: true,
                propertyId,
                message: rt.json?.error?.message || `Service account lacks Viewer access on GA4 Property ${propertyId}.`,
              }));
              return;
            }
            const sum = await runGa('runReport', {
              dateRanges: [
                { startDate: '7daysAgo', endDate: 'today', name: '7d' },
                { startDate: '30daysAgo', endDate: 'today', name: '30d' },
              ],
              metrics: [
                { name: 'activeUsers' },
                { name: 'sessions' },
                { name: 'screenPageViews' },
                { name: 'eventCount' },
                { name: 'ecommercePurchases' },
              ],
            });
            if (sum.status >= 400) {
              res.end(JSON.stringify({
                status: false,
                configured: true,
                permissionPending: sum.status === 403,
                propertyId,
                message: sum.json?.error?.message || `GA4 API returned HTTP ${sum.status}`,
              }));
              return;
            }
            const [pages, geo, plat] = await Promise.all([
              runGa('runReport', {
                dateRanges: [{ startDate: '30daysAgo', endDate: 'today' }],
                dimensions: [{ name: 'unifiedPagePathScreen' }],
                metrics: [{ name: 'screenPageViews' }, { name: 'activeUsers' }],
                limit: 6,
              }),
              runGa('runReport', {
                dateRanges: [{ startDate: '30daysAgo', endDate: 'today' }],
                dimensions: [{ name: 'country' }],
                metrics: [{ name: 'activeUsers' }, { name: 'sessions' }],
                limit: 6,
              }),
              runGa('runReport', {
                dateRanges: [{ startDate: '30daysAgo', endDate: 'today' }],
                dimensions: [{ name: 'platform' }],
                metrics: [{ name: 'activeUsers' }, { name: 'sessions' }],
                limit: 5,
              }),
            ]);
            const rtActive = (rt.json?.rows || []).reduce((acc, r) => acc + Number(r?.metricValues?.[0]?.value || 0), 0);
            const emptySum = { activeUsers: 0, sessions: 0, screenPageViews: 0, eventCount: 0, conversions: 0 };
            let summary7d = { ...emptySum };
            let summary30d = { ...emptySum };
            for (const row of (sum.json?.rows || [])) {
              const name = String(row?.dimensionValues?.[0]?.value || '');
              const m = row?.metricValues || [];
              const parsed = {
                activeUsers: Number(m[0]?.value || 0),
                sessions: Number(m[1]?.value || 0),
                screenPageViews: Number(m[2]?.value || 0),
                eventCount: Number(m[3]?.value || 0),
                conversions: Number(m[4]?.value || 0),
              };
              if (name === 'date_range_0' || name === '7d') summary7d = parsed;
              else if (name === 'date_range_1' || name === '30d') summary30d = parsed;
            }
            const mapRows = (rObj, k1, k2) => (rObj.status === 200 ? (rObj.json?.rows || []) : []).map((r) => ({
              name: String(r?.dimensionValues?.[0]?.value || '') || '(not set)',
              [k1]: Number(r?.metricValues?.[0]?.value || 0),
              [k2]: Number(r?.metricValues?.[1]?.value || 0),
            }));
            const body = JSON.stringify({
              status: true,
              configured: true,
              permissionPending: false,
              propertyId,
              realtimeActiveUsers: rtActive,
              summary7d,
              summary30d,
              topPages: mapRows(pages, 'views', 'users'),
              topCountries: mapRows(geo, 'users', 'sessions'),
              platforms: mapRows(plat, 'users', 'sessions'),
              updatedAt: new Date().toISOString(),
            });
            devGaReportCache = { ts: Date.now(), body };
            res.end(body);
            return;
          }
          if (action !== 'otp_catalog') return next();
          const country = (u.searchParams.get('country') || 'US').toUpperCase().replace(/[^A-Z]/g, '') || 'US';
          if (!ALLOWED_OTP_COUNTRIES.includes(country)) {
            res.statusCode = 400;
            res.setHeader('Content-Type', 'application/json');
            res.end(JSON.stringify({
              status: false,
              country,
              message: 'Quick OTP numbers are available strictly for USA, UK, Canada, and Germany.',
            }));
            return;
          }
          const forceRefresh = u.searchParams.get('refresh') === '1';
          const cached = !forceRefresh ? devOtpCache.get(country) : null;
          if (cached && Date.now() - cached.ts < 45000) {
            res.setHeader('Content-Type', 'application/json');
            res.end(cached.body);
            return;
          }

          const fsKey = (devKeys.FIVESIM_API_KEY || '').trim();
          const heroKey = (devKeys.HEROSMS_API_KEY || devKeys.SMS_ACTIVATE_API_KEY || '').trim();
          let fsBal = 0;
          let heroBal = 0;
          let heroConnected = false;

          await Promise.all([
            fsKey ? fetch('https://5sim.net/v1/user/profile', {
              headers: { Authorization: `Bearer ${fsKey}`, Accept: 'application/json' },
            }).then((r) => r.json()).then((d) => { fsBal = Number(d?.balance || 0); }).catch(() => {}) : null,
            heroKey ? fetch(`https://hero-sms.io/stubs/handler_api.php?api_key=${encodeURIComponent(heroKey)}&action=getBalance`)
              .then((r) => r.text()).then((t) => {
                const clean = t.trim();
                if (clean.startsWith('ACCESS_BALANCE:')) {
                  heroConnected = true;
                  heroBal = parseFloat(clean.slice(15)) || 0;
                }
              }).catch(() => {}) : null,
          ]);

          const fsFunded = fsBal >= 15 && Boolean(fsKey);
          const heroFunded = heroConnected && heroBal >= 0.15;

          const services = {};
          const fundedProviders = [];
          const connectedProviders = [];
          if (fsFunded) fundedProviders.push('5sim');
          if (heroConnected) connectedProviders.push('herosms');
          if (heroFunded) fundedProviders.push('herosms');

          if (heroConnected && HERO_COUNTRY_MAP[country]) {
            const hc = HERO_COUNTRY_MAP[country];
            try {
              const rh = await fetch(`https://hero-sms.io/stubs/handler_api.php?api_key=${encodeURIComponent(heroKey)}&action=getPrices&country=${hc}`);
              if (rh.ok) {
                const jh = await rh.json();
                const cData = extractSaCountryMap(jh, hc);
                if (cData && typeof cData === 'object') {
                  for (const [slug, saCode] of Object.entries(SA_SERVICES)) {
                    const parsed = parseSaPriceEntry(cData[saCode], slug === 'whatsapp');
                    if (parsed) {
                      const w = Number(parsed.cost.toFixed(2));
                      services[slug] = {
                        wholesalePriceUsd: w,
                        retailPriceUsd: calcSmsRetail(parsed.cost),
                        stockCount: parsed.count,
                        supplierId: 'herosms',
                        supplierServiceCode: saCode,
                        supplierCountryId: hc,
                        purchasable: heroBal >= parsed.cost,
                        live: true,
                      };
                    }
                  }
                }
              }
            } catch (_) {}
          }

          if (fsFunded) {
            const fsCountry = FIVE_SIM_MAP[country] || country.toLowerCase();
            try {
              const r5 = await fetch(`https://5sim.net/v1/guest/prices?country=${encodeURIComponent(fsCountry)}`, {
                headers: { Accept: 'application/json' },
              });
              if (r5.ok) {
                const j5 = await r5.json();
                const cMap = j5?.[fsCountry] || j5?.[Object.keys(j5 || {})[0]];
                if (cMap && typeof cMap === 'object') {
                  for (const [k, ops] of Object.entries(cMap)) {
                    const svcLower = k.toLowerCase();
                    let bestOp = null;
                    let bestRate = -1;
                    let bestCost = Infinity;
                    let cnt = 0;
                    for (const [opName, op] of Object.entries(ops || {})) {
                      const oc = Number(op?.count || 0);
                      const ocost = Number(op?.cost || 0);
                      const orate = Number(op?.rate || 0);
                      if (oc > 0 && ocost > 0) {
                        cnt += oc;
                        if (orate > bestRate || (orate === bestRate && ocost < bestCost)) {
                          bestRate = orate;
                          bestCost = ocost;
                          bestOp = opName;
                        }
                      }
                    }
                    if (svcLower === 'whatsapp' && bestRate < 10) continue;
                    if (cnt > 0 && Number.isFinite(bestCost)) {
                      const w = Number(bestCost.toFixed(2));
                      const retail = calcSmsRetail(w);
                      if (!services[svcLower] || !services[svcLower].purchasable || retail < services[svcLower].retailPriceUsd) {
                        services[svcLower] = {
                          wholesalePriceUsd: w,
                          retailPriceUsd: retail,
                          stockCount: cnt,
                          supplierId: '5sim',
                          fiveSimOperator: bestOp || 'any',
                          successRate: bestRate > 0 ? Number((bestRate / 100).toFixed(2)) : 0.95,
                          purchasable: true,
                          live: true,
                        };
                      }
                    }
                  }
                }
              }
            } catch (_) {}
          }

          res.setHeader('Content-Type', 'application/json');
          if (Object.keys(services).length > 0) {
            const body = JSON.stringify({
              status: true,
              country,
              fundedProviders,
              connectedProviders,
              balances: {
                herosms: heroConnected ? Number(heroBal.toFixed(2)) : null,
                fivesim: fsKey ? Number(fsBal.toFixed(2)) : null,
              },
              services,
            });
            devOtpCache.set(country, { ts: Date.now(), body });
            res.end(body);
          } else {
            res.statusCode = 503;
            res.end(JSON.stringify({
              status: false,
              country,
              fundedProviders,
              connectedProviders,
              message: connectedProviders.length === 0 && fundedProviders.length === 0
                ? 'Live OTP inventory is temporarily unavailable. Please try again shortly.'
                : 'No live OTP numbers currently in stock for this country.',
            }));
          }
        } catch (err) {
          res.statusCode = 500;
          res.setHeader('Content-Type', 'application/json');
          res.end(JSON.stringify({ status: false, message: err.message }));
        }
      });
    },
  };
}

function injectQueryApiKey(getKey) {
  return (proxy) => {
    proxy.on('proxyReq', (proxyReq) => {
      const key = (getKey() || '').trim();
      if (!key) return;
      const reqUrl = proxyReq.path || '';
      if (!reqUrl.includes('api_key=')) {
        const sep = reqUrl.includes('?') ? '&' : '?';
        proxyReq.path = `${reqUrl}${sep}api_key=${encodeURIComponent(key)}`;
      }
    });
  };
}

function injectHeader(headerName, getValue) {
  return (proxy) => {
    proxy.on('proxyReq', (proxyReq) => {
      const value = typeof getValue === 'function' ? getValue() : getValue;
      if (!value) return;
      const existing = proxyReq.getHeader(headerName);
      if (!existing || String(existing).trim() === '' || String(existing).trim() === 'Bearer') {
        proxyReq.setHeader(headerName, value);
      }
    });
  };
}

export default defineConfig({
  plugins: [react(), devOtpCatalogPlugin(), seoPrerenderPlugin()],
  server: {
    port: 3000,
    open: true,
    proxy: {
      '/api/esimaccess': {
        target: 'https://api.esimaccess.com/api/v1',
        changeOrigin: true,
        rewrite: (p) => p.replace(/^\/api\/esimaccess/, ''),
        configure: injectHeader('RT-AccessCode', () => devKeys.ESIM_ACCESS_CODE),
      },
      '/api/5sim': {
        target: 'https://5sim.net/v1',
        changeOrigin: true,
        rewrite: (p) => p.replace(/^\/api\/5sim/, ''),
        configure: injectHeader('Authorization', () => devKeys.FIVESIM_API_KEY ? `Bearer ${devKeys.FIVESIM_API_KEY}` : ''),
      },
      '/api/telnyx': {
        target: 'https://api.telnyx.com/v2',
        changeOrigin: true,
        rewrite: (p) => p.replace(/^\/api\/telnyx/, ''),
        configure: injectHeader('Authorization', () => devKeys.TELNYX_API_KEY ? `Bearer ${devKeys.TELNYX_API_KEY}` : ''),
      },
      '/api/paystack': {
        target: 'https://api.paystack.co',
        changeOrigin: true,
        rewrite: (p) => p.replace(/^\/api\/paystack/, ''),
        configure: injectHeader('Authorization', () => devKeys.PAYSTACK_SECRET_KEY ? `Bearer ${devKeys.PAYSTACK_SECRET_KEY}` : ''),
      },
      '/api/smsactivate': {
        target: 'https://hero-sms.io',
        changeOrigin: true,
        rewrite: (p) => p.replace(/^\/api\/smsactivate/, ''),
        configure: injectQueryApiKey(() => devKeys.HEROSMS_API_KEY || devKeys.SMS_ACTIVATE_API_KEY),
      },
      '/api/herosms': {
        target: 'https://hero-sms.io',
        changeOrigin: true,
        rewrite: (p) => p.replace(/^\/api\/herosms/, ''),
        configure: injectQueryApiKey(() => devKeys.HEROSMS_API_KEY || devKeys.SMS_ACTIVATE_API_KEY),
      },
    },
  },
  esbuild: {
    drop: ['debugger'],
    pure: ['console.log', 'console.debug', 'console.info'],
  },
  build: {
    sourcemap: false,
    rollupOptions: {
      output: {
        manualChunks: {
          vendor: ['react', 'react-dom', 'react-router-dom'],
          firebase: ['firebase/app', 'firebase/auth', 'firebase/firestore'],
          icons: ['lucide-react'],
        },
      },
    },
    chunkSizeWarningLimit: 800,
  },
});
