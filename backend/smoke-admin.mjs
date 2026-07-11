// Smoke test for the admin owner-management endpoints, against the dev server.
// Assumes an admin exists: admin@example.com / adminpass123 (see create-admin).
// Run: node smoke-admin.mjs
const BASE = 'http://localhost:3001/v1';
const stamp = Date.now().toString(36);
let failures = 0;

function check(name, cond, extra = '') {
  const ok = Boolean(cond);
  if (!ok) failures++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : '  ' + extra}`);
}

async function api(method, path, { token, body } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const res = await fetch(BASE + path, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
  let data = null;
  if ((res.headers.get('content-type') ?? '').includes('application/json')) {
    data = await res.json();
  }
  return { status: res.status, data };
}

const login = (email, password) =>
  api('POST', '/auth/login', { body: { email, password } });

// --- admin login ---
const adminLogin = await login('admin@example.com', 'adminpass123');
check('admin login', adminLogin.status === 200 || adminLogin.status === 201,
  JSON.stringify(adminLogin.data));
const admin = adminLogin.data.accessToken;

// --- auth guards ---
const anon = await api('GET', '/admin/owners', {});
check('anonymous /admin/owners is 401', anon.status === 401);

// --- create owner ---
const email = `owner.${stamp}@example.com`;
const created = await api('POST', '/admin/owners', {
  token: admin,
  body: { name: 'Smoke Owner', email, phone: '+639170000000' },
});
check('create owner returns 201 + one-time password',
  created.status === 201 &&
  typeof created.data.temporaryPassword === 'string' &&
  created.data.temporaryPassword.length >= 12 &&
  created.data.owner?.active === true &&
  created.data.owner?._count?.houses === 0,
  JSON.stringify(created.data));
const ownerId = created.data.owner.id;
const pw1 = created.data.temporaryPassword;

// --- new owner can log in with the temp password ---
const ownerLogin1 = await login(email, pw1);
check('owner logs in with temp password',
  (ownerLogin1.status === 200 || ownerLogin1.status === 201) &&
  ownerLogin1.data.user?.role === 'OWNER',
  JSON.stringify(ownerLogin1.data));
const ownerToken = ownerLogin1.data.accessToken;

// --- non-admin cannot hit admin routes ---
const ownerHitsAdmin = await api('GET', '/admin/owners', { token: ownerToken });
check('owner (non-admin) gets 403 on /admin/owners', ownerHitsAdmin.status === 403);

// --- duplicate email ---
const dupe = await api('POST', '/admin/owners', {
  token: admin, body: { name: 'Dupe', email },
});
check('duplicate email is 409', dupe.status === 409);

// --- list (now paginated: { data, total, page, limit }) ---
const list = await api('GET', '/admin/owners', { token: admin });
const row = list.data.data?.find?.((o) => o.id === ownerId);
check('owner appears in list with house count + active',
  list.status === 200 && typeof list.data.total === 'number' &&
  row && row._count?.houses === 0 && row.active === true,
  JSON.stringify(row));

// --- reset password ---
const reset = await api('POST', `/admin/owners/${ownerId}/reset-password`, { token: admin });
const pw2 = reset.data.temporaryPassword;
check('reset returns a new password', reset.status === 201 && pw2 && pw2 !== pw1);
const oldPwLogin = await login(email, pw1);
check('old password no longer works after reset', oldPwLogin.status === 401);
const newPwLogin = await login(email, pw2);
check('new password works after reset',
  newPwLogin.status === 200 || newPwLogin.status === 201);

// --- deactivate ---
const deact = await api('POST', `/admin/owners/${ownerId}/deactivate`, { token: admin });
check('deactivate sets active=false', deact.status === 201 && deact.data.active === false);
const suspendedLogin = await login(email, pw2);
check('suspended owner cannot log in (401)', suspendedLogin.status === 401);

// --- activate ---
const act = await api('POST', `/admin/owners/${ownerId}/activate`, { token: admin });
check('activate sets active=true', act.status === 201 && act.data.active === true);
const reLogin = await login(email, pw2);
check('reactivated owner can log in again',
  reLogin.status === 200 || reLogin.status === 201);

// --- not found ---
const missing = await api('POST', '/admin/owners/00000000-0000-0000-0000-000000000000/deactivate', { token: admin });
check('unknown owner is 404', missing.status === 404);

console.log(failures === 0 ? '\nAll admin smoke checks passed.' : `\n${failures} CHECK(S) FAILED`);
process.exit(failures === 0 ? 0 : 1);
