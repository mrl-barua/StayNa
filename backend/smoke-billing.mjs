// One-shot smoke test for the billing + payments phase, against the dev server.
// Run: node smoke-billing.mjs
const BASE = 'http://localhost:3001';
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

function proofForm(amount) {
  const form = new FormData();
  form.append('amount', String(amount));
  form.append('proof', new Blob([PNG_1PX], { type: 'image/png' }), 'proof.png');
  return form;
}

// --- owner setup ---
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
  body: { name: `Smoke ${stamp}`, capacity: 1, monthlyRate: 3500 },
});
check('create room', room.status === 201, JSON.stringify(room.data));

const tenancy = await api('POST', `/rooms/${room.data.id}/tenancies`, {
  token: owner,
  body: {
    tenantName: 'Smoke Tenant',
    monthlyRent: 3500,
    dueDay: 15,
    moveIn: '2026-06-01',
  },
});
check('create tenancy', tenancy.status === 201, JSON.stringify(tenancy.data));
const tenancyId = tenancy.data.id;
const inviteCode = tenancy.data.activeInvite?.code;

const register = await api('POST', '/auth/register', {
  body: {
    inviteCode,
    email: `smoke.${stamp}@example.com`,
    password: 'tenant12345',
    name: 'Smoke Tenant',
  },
});
check('tenant register', register.status === 201, JSON.stringify(register.data));
const tenant = register.data.accessToken;

// --- one-off charge ---
const charge = await api('POST', `/tenancies/${tenancyId}/bills`, {
  token: owner,
  body: { description: 'Electricity — May 2026', amount: 450, dueDate: '2026-06-20' },
});
check('owner creates extra charge', charge.status === 201 && charge.data.status === 'UNPAID', JSON.stringify(charge.data));
const billId = charge.data.id;

const overdueCharge = await api('POST', `/tenancies/${tenancyId}/bills`, {
  token: owner,
  body: { description: 'Water — May 2026', amount: 120, dueDate: '2026-06-10' },
});
check('past-due charge derives OVERDUE', overdueCharge.data.status === 'OVERDUE');

const myBills = await api('GET', '/bills/me', { token: tenant });
check('tenant sees bills', myBills.status === 200 && myBills.data.some((b) => b.id === billId));

// --- payment submission + decisions ---
const pay1 = await api('POST', `/bills/${billId}/payments`, { token: tenant, form: proofForm(200) });
check('tenant submits payment', pay1.status === 201 && pay1.data.status === 'PENDING', JSON.stringify(pay1.data));

const pending = await api('GET', '/payments?status=PENDING', { token: owner });
check('owner sees pending payment', pending.data.some?.((p) => p.id === pay1.data.id));
const review = pending.data.find((p) => p.id === pay1.data.id);
check('pending row carries bill+tenant context',
  review?.bill?.description === 'Electricity — May 2026' &&
  review?.bill?.tenancy?.tenantName === 'Smoke Tenant' &&
  Boolean(review?.bill?.tenancy?.room?.house?.name));

const accept = await api('POST', `/payments/${pay1.data.id}/accept`, { token: owner });
check('owner accepts payment', accept.status === 201 && accept.data.status === 'ACCEPTED');

const afterAccept = await api('GET', `/bills/${billId}`, { token: owner });
check('bill is PARTIAL after partial accept',
  afterAccept.data.status === 'PARTIAL' && Number(afterAccept.data.approvedTotal) === 200,
  JSON.stringify({ status: afterAccept.data.status, approvedTotal: afterAccept.data.approvedTotal }));

const acceptTwice = await api('POST', `/payments/${pay1.data.id}/accept`, { token: owner });
check('double-decide is rejected (409)', acceptTwice.status === 409);

const pay2 = await api('POST', `/bills/${billId}/payments`, { token: tenant, form: proofForm(250) });
const rejectNoReason = await api('POST', `/payments/${pay2.data.id}/reject`, { token: owner, body: {} });
check('reject without reason is 400', rejectNoReason.status === 400);
const reject = await api('POST', `/payments/${pay2.data.id}/reject`, {
  token: owner,
  body: { reason: 'Blurry photo, please retake' },
});
check('owner rejects with reason', reject.status === 201 && reject.data.rejectReason === 'Blurry photo, please retake');

const afterReject = await api('GET', `/bills/${billId}`, { token: tenant });
check('rejected payment does not pay the bill',
  afterReject.data.status === 'PARTIAL' &&
  afterReject.data.payments.some((p) => p.status === 'REJECTED' && p.rejectReason));

const pay3 = await api('POST', `/bills/${billId}/payments`, { token: tenant, form: proofForm(250) });
await api('POST', `/payments/${pay3.data.id}/accept`, { token: owner });
const afterPaid = await api('GET', `/bills/${billId}`, { token: tenant });
check('bill becomes PAID when covered', afterPaid.data.status === 'PAID');

const payOnPaid = await api('POST', `/bills/${billId}/payments`, { token: tenant, form: proofForm(50) });
check('submitting on a paid bill is 409', payOnPaid.status === 409);

// --- file access control ---
const filename = pay1.data.proofPath.split('/').pop();
const asOwner = await api('GET', `/files/proofs/${filename}`, { token: owner });
const asTenant = await api('GET', `/files/proofs/${filename}`, { token: tenant });
const asNobody = await api('GET', `/files/proofs/${filename}`, {});
check('owner can fetch proof image', asOwner.status === 200 && asOwner.type === 'image/png');
check('tenant can fetch proof image', asTenant.status === 200);
check('anonymous proof fetch is 401', asNobody.status === 401);
const missing = await api('GET', '/files/proofs/deadbeef.png', { token: owner });
check('unknown proof is 404', missing.status === 404);

// --- validation guards ---
const badAmount = await api('POST', `/bills/${overdueCharge.data.id}/payments`, { token: tenant, form: proofForm(-5) });
check('negative amount is 400', badAmount.status === 400);
const noProofForm = new FormData();
noProofForm.append('amount', '100');
const noProof = await api('POST', `/bills/${overdueCharge.data.id}/payments`, { token: tenant, form: noProofForm });
check('missing proof photo is 400', noProof.status === 400);
const txt = new FormData();
txt.append('amount', '100');
txt.append('proof', new Blob([Buffer.from('hello')], { type: 'text/plain' }), 'x.txt');
const wrongType = await api('POST', `/bills/${overdueCharge.data.id}/payments`, { token: tenant, form: txt });
check('non-image proof is 415', wrongType.status === 415);

// tenant cannot decide payments; other parties cannot see the bill
const tenantAccept = await api('POST', `/payments/${pay1.data.id}/accept`, { token: tenant });
check('tenant cannot accept payments (403)', tenantAccept.status === 403);

console.log(failures === 0 ? '\nAll smoke checks passed.' : `\n${failures} CHECK(S) FAILED`);
process.exit(failures === 0 ? 0 : 1);
