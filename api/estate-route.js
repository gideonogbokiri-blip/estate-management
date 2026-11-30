/*
 * Estate-scoped entry point.
 *
 * Every estate role signs in at /login/ and lands on /estate/<slug>/.
 * This function reads the session cookie, resolves the actor's role for that
 * estate from the API, and serves the matching Flutter bundle. No per-estate
 * static build or redeploy is needed: a newly approved estate works at once.
 *
 * The URL stays /estate/<slug>/; the served HTML keeps its own base href, so
 * assets continue to load from the role bundle (/web/, /security/, ...).
 */
const fs = require('node:fs');
const path = require('node:path');

function slugify(value) {
  return String(value || '')
    .normalize('NFKD')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '');
}

function readCookie(header, name) {
  const parts = String(header || '').split(';');
  for (const part of parts) {
    const [key, ...rest] = part.trim().split('=');
    if (key === name) return decodeURIComponent(rest.join('='));
  }
  return null;
}

function roleFolder(roles) {
  const list = (roles || []).map((role) => String(role).toUpperCase());
  if (list.includes('ESTATE_CHAIRMAN') || list.includes('ESTATE_MANAGER') ||
      list.includes('FINANCE_MANAGER')) return 'admin';
  if (list.includes('SECURITY_OFFICER')) return 'security';
  if (list.includes('LANDLORD')) return 'landlord-live';
  if (list.includes('RESIDENT')) return 'web';
  return 'web';
}

module.exports = async (req, res) => {
  const host = req.headers['x-forwarded-host'] || req.headers.host;
  const proto = String(req.headers['x-forwarded-proto'] || 'https').split(',')[0].trim();
  const origin = `${proto}://${host}`;
  const requestedSlug = slugify(
    decodeURIComponent(String(req.url || '').split('?')[0].split('/')[2] || ''),
  );

  const redirectToLogin = () => {
    res.statusCode = 302;
    res.setHeader('Location', '/login/');
    res.setHeader('Cache-Control', 'no-store');
    res.end();
  };

  const token = readCookie(req.headers.cookie, 'lancon_token');
  if (!token) return redirectToLogin();

  try {
    const headers = { Authorization: `Bearer ${token}`, Accept: 'application/json' };
    const meResponse = await fetch(`${origin}/api/v1/auth/me`, { headers });
    if (!meResponse.ok) return redirectToLogin();

    const estatesResponse = await fetch(`${origin}/api/v1/estate/estates/mine`, { headers });
    const estatesBody = estatesResponse.ok ? await estatesResponse.json() : { items: [] };
    const estates = estatesBody.items || [];
    const estate = estates.find((item) => slugify(item.name) === requestedSlug) || estates[0];
    if (!estate) return redirectToLogin();

    const folder = roleFolder(estate.roles);
    const filePath = path.join(__dirname, '..', 'client', 'build', folder, 'index.html');
    const html = fs.readFileSync(filePath, 'utf8');

    res.statusCode = 200;
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.setHeader('Cache-Control', 'no-store');
    res.end(html);
  } catch (error) {
    res.statusCode = 500;
    res.setHeader('Content-Type', 'text/plain; charset=utf-8');
    res.end('Estate workspace could not be opened.');
  }
};
