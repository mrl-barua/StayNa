// One-shot smoke test for the tickets phase, against the dev server.
// Run: node smoke-tickets.mjs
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
  else data = await response.arrayBuffer();
  return { status: response.status, data, type };
}

const PNG_1PX = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  'base64',
);

function ticketForm({ category = 'MAINTENANCE', title, description = 'It is broken.', photoCount = 0, badPhoto = false } = {}) {
  const form = new FormData();
  form.append('category', category);
  if (title !== undefined) form.append('title', title);
  form.append('description', description);
  for (let i = 0; i < photoCount; i++) {
    form.append('photos', new Blob([PNG_1PX], { type: 'image/png' }), `photo${i}.png`);
  }
  if (badPhoto) {
    form.append('photos', new Blob([Buffer.from('hello')], { type: 'text/plain' }), 'x.txt');
  }
  return form;
}

// --- setup: owner, room, two tenancies, two tenants ---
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
  body: { name: `TicketSmoke ${stamp}`, capacity: 2, monthlyRate: 3500 },
});
check('create room', room.status === 201, JSON.stringify(room.data));

async function makeTenant(suffix) {
  const tenancy = await api('POST', `/rooms/${room.data.id}/tenancies`, {
    token: owner,
    body: { tenantName: `Ticket Tenant ${suffix}`, monthlyRent: 3500, dueDay: 15, moveIn: '2026-06-01' },
  });
  const register = await api('POST', '/auth/register', {
    body: {
      inviteCode: tenancy.data.activeInvite?.code,
      email: `ticket.${suffix}.${stamp}@example.com`,
      password: 'tenant12345',
      name: `Ticket Tenant ${suffix}`,
    },
  });
  return register.data.accessToken;
}
const tenant = await makeTenant('a');
const stranger = await makeTenant('b');
check('tenants registered', Boolean(tenant) && Boolean(stranger));

// --- create ---
const created = await api('POST', '/tickets', {
  token: tenant,
  form: ticketForm({ title: 'Leaking faucet', photoCount: 2 }),
});
check('tenant files ticket with photos',
  created.status === 201 && created.data.status === 'OPEN' && created.data.photos?.length === 2,
  JSON.stringify(created.data));
const ticketId = created.data.id;

const noPhotos = await api('POST', '/tickets', {
  token: tenant,
  form: ticketForm({ title: 'Noisy neighbor', category: 'NEIGHBOR' }),
});
check('photos are optional', noPhotos.status === 201 && noPhotos.data.photos?.length === 0);

const noTitle = await api('POST', '/tickets', { token: tenant, form: ticketForm({}) });
check('missing title is 400', noTitle.status === 400);
const badCategory = await api('POST', '/tickets', { token: tenant, form: ticketForm({ title: 'X', category: 'NOPE' }) });
check('unknown category is 400', badCategory.status === 400);
const badPhoto = await api('POST', '/tickets', { token: tenant, form: ticketForm({ title: 'X', badPhoto: true }) });
check('non-image photo is 415', badPhoto.status === 415);
const ownerCreate = await api('POST', '/tickets', { token: owner, form: ticketForm({ title: 'X' }) });
check('owner cannot file tickets (403)', ownerCreate.status === 403);

// --- lists ---
const mine = await api('GET', '/tickets/me', { token: tenant });
check('tenant sees own tickets', mine.status === 200 && mine.data.some((t) => t.id === ticketId));
const strangerList = await api('GET', '/tickets/me', { token: stranger });
check('other tenant does not see the ticket', !strangerList.data.some?.((t) => t.id === ticketId));

const ownerList = await api('GET', '/tickets', { token: owner });
const row = ownerList.data.find?.((t) => t.id === ticketId);
check('owner list carries tenant+room context and counts',
  row?.tenancy?.tenantName === 'Ticket Tenant a' &&
  Boolean(row?.tenancy?.room?.house?.name) &&
  row?._count?.photos === 2,
  JSON.stringify(row));
const openOnly = await api('GET', '/tickets?status=OPEN', { token: owner });
const resolvedOnly = await api('GET', '/tickets?status=RESOLVED', { token: owner });
check('status filter works',
  openOnly.data.some((t) => t.id === ticketId) && !resolvedOnly.data.some((t) => t.id === ticketId));

// --- detail + privacy ---
const asTenant = await api('GET', `/tickets/${ticketId}`, { token: tenant });
const asOwner = await api('GET', `/tickets/${ticketId}`, { token: owner });
const asStranger = await api('GET', `/tickets/${ticketId}`, { token: stranger });
check('tenant and owner see detail', asTenant.status === 200 && asOwner.status === 200);
check('other tenant gets 404', asStranger.status === 404);

// --- status lifecycle ---
const progress = await api('POST', `/tickets/${ticketId}/status`, {
  token: owner, body: { status: 'IN_PROGRESS' },
});
check('owner moves ticket to IN_PROGRESS', progress.status === 201 && progress.data.status === 'IN_PROGRESS');
const sameStatus = await api('POST', `/tickets/${ticketId}/status`, {
  token: owner, body: { status: 'IN_PROGRESS' },
});
check('same-status update is 409', sameStatus.status === 409);
const tenantStatus = await api('POST', `/tickets/${ticketId}/status`, {
  token: tenant, body: { status: 'RESOLVED' },
});
check('tenant cannot change status (403)', tenantStatus.status === 403);
const badStatus = await api('POST', `/tickets/${ticketId}/status`, {
  token: owner, body: { status: 'CLOSED' },
});
check('unknown status is 400', badStatus.status === 400);

// --- comments ---
const tenantComment = await api('POST', `/tickets/${ticketId}/comments`, {
  token: tenant, body: { body: 'Still leaking today.' },
});
check('tenant comments', tenantComment.status === 201 && tenantComment.data.author?.role === 'TENANT');
const ownerComment = await api('POST', `/tickets/${ticketId}/comments`, {
  token: owner, body: { body: 'Plumber comes Saturday.' },
});
check('owner comments', ownerComment.status === 201 && ownerComment.data.author?.role === 'OWNER');
const emptyComment = await api('POST', `/tickets/${ticketId}/comments`, { token: tenant, body: { body: '' } });
check('empty comment is 400', emptyComment.status === 400);
const strangerComment = await api('POST', `/tickets/${ticketId}/comments`, {
  token: stranger, body: { body: 'hi' },
});
check('other tenant cannot comment (404)', strangerComment.status === 404);

const thread = await api('GET', `/tickets/${ticketId}`, { token: owner });
check('thread holds both comments in order',
  thread.data.comments?.length === 2 &&
  thread.data.comments[0].body === 'Still leaking today.' &&
  thread.data.comments[1].body === 'Plumber comes Saturday.');

// --- ticket photo access control ---
const filename = created.data.photos[0].path.split('/').pop();
const photoOwner = await api('GET', `/files/tickets/${filename}`, { token: owner });
const photoTenant = await api('GET', `/files/tickets/${filename}`, { token: tenant });
const photoStranger = await api('GET', `/files/tickets/${filename}`, { token: stranger });
const photoAnon = await api('GET', `/files/tickets/${filename}`, {});
check('owner can fetch ticket photo', photoOwner.status === 200 && photoOwner.type === 'image/png');
check('tenant can fetch ticket photo', photoTenant.status === 200);
check('other tenant photo fetch is 404', photoStranger.status === 404);
check('anonymous photo fetch is 401', photoAnon.status === 401);
const missing = await api('GET', '/files/tickets/deadbeef.png', { token: owner });
check('unknown photo is 404', missing.status === 404);

console.log(failures === 0 ? '\nAll smoke checks passed.' : `\n${failures} CHECK(S) FAILED`);
process.exit(failures === 0 ? 0 : 1);
