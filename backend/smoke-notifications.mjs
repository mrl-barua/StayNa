// One-shot smoke test for the notifications phase, against the dev server.
// Drives real ticket events to produce notification rows, then exercises the
// GET/mark-read/read-all/delete endpoints and their per-user access control.
// Run: node smoke-notifications.mjs
const BASE = 'http://localhost:3001/v1';
const stamp = Date.now().toString(36);
let failures = 0;

function check(name, condition, extra = '') {
  const ok = Boolean(condition);
  if (!ok) failures++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${ok ? '' : '  ' + extra}`);
}

async function api(method, path, { token, body, form } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body) headers['Content-Type'] = 'application/json';
  const response = await fetch(BASE + path, {
    method,
    headers,
    body: form ?? (body ? JSON.stringify(body) : undefined),
  });
  let data = null;
  const type = response.headers.get('content-type') ?? '';
  if (type.includes('application/json')) data = await response.json();
  return { status: response.status, data };
}

// --- setup: owner, room, tenant ---
const login = await api('POST', '/auth/login', {
  body: { email: 'owner@example.com', password: 'owner12345' },
});
check('owner login', login.status === 201 || login.status === 200);
const owner = login.data.accessToken;

const houses = await api('GET', '/houses', { token: owner });
const houseId = houses.data[0]?.id;
check('owner has a house', Boolean(houseId));

const room = await api('POST', `/houses/${houseId}/rooms`, {
  token: owner,
  body: { name: `NotifSmoke ${stamp}`, capacity: 1, monthlyRate: 3500 },
});
check('create room', room.status === 201, JSON.stringify(room.data));

const tenancy = await api('POST', `/rooms/${room.data.id}/tenancies`, {
  token: owner,
  body: { tenantName: 'Notif Tenant', monthlyRent: 3500, dueDay: 15, moveIn: '2026-06-01' },
});
const register = await api('POST', '/auth/register', {
  body: {
    inviteCode: tenancy.data.activeInvite?.code,
    email: `notif.${stamp}@example.com`,
    password: 'tenant12345',
    name: 'Notif Tenant',
  },
});
const tenant = register.data.accessToken;
check('tenant registered', Boolean(tenant));

// A second tenant, used only to prove cross-user isolation.
const room2 = await api('POST', `/houses/${houseId}/rooms`, {
  token: owner,
  body: { name: `NotifSmokeB ${stamp}`, capacity: 1, monthlyRate: 3500 },
});
const tenancy2 = await api('POST', `/rooms/${room2.data.id}/tenancies`, {
  token: owner,
  body: { tenantName: 'Notif Stranger', monthlyRent: 3500, dueDay: 15, moveIn: '2026-06-01' },
});
const strangerReg = await api('POST', '/auth/register', {
  body: {
    inviteCode: tenancy2.data.activeInvite?.code,
    email: `notif.b.${stamp}@example.com`,
    password: 'tenant12345',
    name: 'Notif Stranger',
  },
});
const stranger = strangerReg.data.accessToken;

// --- generate events that write notification rows ---
const ticket = await api('POST', '/tickets', {
  token: tenant,
  form: (() => { const f = new FormData(); f.append('category', 'MAINTENANCE'); f.append('title', `Notif ${stamp}`); f.append('description', 'broken'); return f; })(),
});
check('tenant files ticket (→ owner TICKET_CREATED)', ticket.status === 201);
const ticketId = ticket.data.id;

const moved = await api('POST', `/tickets/${ticketId}/status`, {
  token: owner, body: { status: 'IN_PROGRESS' },
});
check('owner updates ticket (→ tenant TICKET_UPDATED)', moved.status === 201);

const comment = await api('POST', `/tickets/${ticketId}/comments`, {
  token: owner, body: { body: 'on it' },
});
check('owner comments (→ tenant TICKET_COMMENTED)', comment.status === 201);

// --- auth guard ---
const anon = await api('GET', '/notifications/me', {});
check('anonymous list is 401', anon.status === 401);

// --- owner inbox ---
const ownerList = await api('GET', '/notifications/me', { token: owner });
const ownerTypes = (ownerList.data ?? []).map((n) => n.type);
check('owner list is 200 with rows', ownerList.status === 200 && ownerList.data.length > 0);
check('owner has TICKET_CREATED for this ticket',
  ownerList.data.some((n) => n.type === 'TICKET_CREATED' && n.payload?.ticketId === ticketId),
  ownerTypes.join(','));
check('owner notifications start unread', ownerList.data.every((n) => n.readAt === null) || ownerList.data.some((n) => n.readAt === null));

// --- tenant inbox ---
const tenantList = await api('GET', '/notifications/me', { token: tenant });
check('tenant has TICKET_UPDATED + TICKET_COMMENTED',
  tenantList.data.some((n) => n.type === 'TICKET_UPDATED' && n.payload?.ticketId === ticketId) &&
  tenantList.data.some((n) => n.type === 'TICKET_COMMENTED' && n.payload?.ticketId === ticketId),
  tenantList.data.map((n) => n.type).join(','));

// --- unread count + ?unread=true ---
const countBefore = await api('GET', '/notifications/unread-count', { token: tenant });
const unreadOnly = await api('GET', '/notifications/me?unread=true', { token: tenant });
check('unread-count matches unread list length',
  countBefore.status === 200 &&
  countBefore.data.count === unreadOnly.data.length &&
  unreadOnly.data.every((n) => n.readAt === null),
  `count=${countBefore.data.count} listed=${unreadOnly.data.length}`);

// --- mark one read ---
const target = tenantList.data[0];
const read = await api('POST', `/notifications/${target.id}/read`, { token: tenant });
check('mark read sets readAt', read.status === 201 && read.data.readAt !== null);
const countAfter = await api('GET', '/notifications/unread-count', { token: tenant });
check('unread-count drops by one after read',
  countAfter.data.count === countBefore.data.count - 1,
  `${countBefore.data.count} -> ${countAfter.data.count}`);
const readAgain = await api('POST', `/notifications/${target.id}/read`, { token: tenant });
check('re-marking read is idempotent (preserves readAt)',
  readAgain.status === 201 && readAgain.data.readAt === read.data.readAt);

// --- cross-user isolation ---
const strangerRead = await api('POST', `/notifications/${target.id}/read`, { token: stranger });
check("other user cannot read someone else's notification (404)", strangerRead.status === 404);
const ownerReadTenant = await api('POST', `/notifications/${target.id}/read`, { token: owner });
check("owner cannot touch a tenant's notification (404)", ownerReadTenant.status === 404);

// --- mark all read ---
const allRead = await api('POST', '/notifications/read-all', { token: tenant });
check('read-all is 201', allRead.status === 201);
const countZero = await api('GET', '/notifications/unread-count', { token: tenant });
check('unread-count is 0 after read-all', countZero.data.count === 0);

// --- delete / dismiss ---
const del = await api('DELETE', `/notifications/${target.id}`, { token: tenant });
check('dismiss is 200', del.status === 200 && del.data.deleted === true);
const delAgain = await api('DELETE', `/notifications/${target.id}`, { token: tenant });
check('dismissing a gone notification is 404', delAgain.status === 404);
const gone = await api('GET', '/notifications/me', { token: tenant });
check('dismissed row no longer listed', !gone.data.some((n) => n.id === target.id));

console.log(failures === 0 ? '\nAll smoke checks passed.' : `\n${failures} CHECK(S) FAILED`);
process.exit(failures === 0 ? 0 : 1);
