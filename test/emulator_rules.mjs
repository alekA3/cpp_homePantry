// Перевірки ізоляції двох UID в емуляторах, адреси завжди локальні.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';

const project = 'demo-home-pantry';
const database = `projects/${project}/databases/(default)/documents`;
const root = `http://127.0.0.1:8080/v1/${database}`;
const storage = `http://127.0.0.1:9199/v0/b/${project}.appspot.com/o`;
const date = new Date().toISOString();

async function expectStatus(response, status) {
  const body = await response.text();
  assert.equal(response.status, status, body);
  return body ? JSON.parse(body) : null;
}

async function createUser() {
  const action = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo';
  return expectStatus(await fetch(action, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      email: `test-${randomUUID()}@example.org`,
      password: randomUUID(),
      returnSecureToken: true,
    }),
  }), 200);
}

const owner = await createUser();
const stranger = await createUser();
const uid = owner.localId;
const userPath = `users/${uid}`;

function value(input) {
  if (input === null) return { nullValue: null };
  if (typeof input === 'boolean') return { booleanValue: input };
  if (typeof input === 'number') return Number.isInteger(input)
    ? { integerValue: String(input) } : { doubleValue: input };
  if (typeof input === 'object') return { mapValue: { fields: fields(input) } };
  if (input === date) return { timestampValue: input };
  return { stringValue: input };
}

const fields = (data) => Object.fromEntries(
  Object.entries(data).map(([key, entry]) => [key, value(entry)]),
);

function firestore(path, { actor = owner, method = 'GET', body } = {}) {
  return fetch(`${root}${path.startsWith(':') ? '' : '/'}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      ...(actor ? { Authorization: `Bearer ${actor.idToken}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
}

const put = (path, data, actor = owner) =>
  firestore(path, { actor, method: 'PATCH', body: { fields: fields(data) } });
const dated = { createdAt: date, updatedAt: date };
const profile = {
  uid, name: 'Тест', email: owner.email, photoUrl: null, photoStoragePath: null,
  reminderSettings: { expiration: true, lowStock: true }, ...dated,
};

await expectStatus(await put(userPath, profile, null), 403);
await expectStatus(await put(userPath, profile, stranger), 403);
await expectStatus(await put(userPath, profile), 200);
await expectStatus(await firestore(userPath), 200);
await expectStatus(await firestore(userPath, { actor: null }), 403);
await expectStatus(await firestore(userPath, { actor: stranger }), 403);
await expectStatus(await firestore('users'), 403);
await expectStatus(await put(userPath, { ...profile, password: 'forbidden' }), 403);
await expectStatus(await put(`${userPath}/unknown/record`, { value: true }), 403);

const pantryPath = `${userPath}/pantries/pantry`;
const categoryPath = `${userPath}/categories/category`;
const stockPath = `${userPath}/stock_items/stock`;
await expectStatus(await put(pantryPath, { id: 'pantry', name: 'Кухня', description: '', ...dated }), 200);
await expectStatus(await put(categoryPath, { id: 'category', name: 'Продукти', ...dated }), 200);

const stock = {
  id: 'stock', name: 'Рис', pantryId: 'pantry', categoryId: 'category',
  brand: '', quantity: 1, unit: 'кг', minimumQuantity: 2, notes: '',
  expirationDate: null, photoUrl: null, photoStoragePath: null, shopping: false, ...dated,
};
const update = (path, data) => ({ name: `${database}/${path}`, fields: fields(data) });
const revision = (path) => ({
  update: update(path, { revision: 1 }),
  updateMask: { fieldPaths: ['revision'] },
});
await expectStatus(await put(stockPath, stock), 403);
await expectStatus(await firestore(':commit', {
  method: 'POST',
  body: { writes: [
    revision(pantryPath), revision(categoryPath), { update: update(stockPath, stock) },
  ] },
}), 200);
await expectStatus(await put(stockPath, { ...stock, quantity: -1 }), 403);
await expectStatus(await put(stockPath, { ...stock, minimumQuantity: -1 }), 403);
await expectStatus(await put(stockPath, { ...stock, pantryId: 'missing' }), 403);
await expectStatus(await put(stockPath, { ...stock, quantity: 4 }), 200);

const reminder = {
  id: 'stock_lowStock', stockItemId: 'stock', type: 'lowStock',
  status: 'active', scheduledAt: date, ...dated,
};
await expectStatus(await put(`${userPath}/reminders/${reminder.id}`, reminder), 200);
await expectStatus(await put(`${userPath}/reminders/duplicate`, { ...reminder, id: 'duplicate' }), 403);
const filePath = `users/${uid}/stock_items/stock/photo`;
const metadata = {
  id: 'photo', fileName: 'photo.png', contentType: 'image/png', size: 8,
  downloadUrl: 'https://example.org/photo', storagePath: filePath, entityType: 'stock',
  entityId: 'stock', uploadedAt: date, pendingDelete: false,
};
await expectStatus(await put(`${userPath}/media/photo`, metadata), 200);
await expectStatus(await put(`${userPath}/media/photo`,
  { ...metadata, storagePath: 'users/other/profile/photo' }), 403);
for (const collection of ['pantries', 'categories', 'stock_items', 'reminders', 'media']) {
  await expectStatus(await firestore(`${userPath}/${collection}`), 200);
  await expectStatus(await firestore(`${userPath}/${collection}`, { actor: null }), 403);
  await expectStatus(await firestore(`${userPath}/${collection}`, { actor: stranger }), 403);
}
await expectStatus(await firestore(stockPath, { actor: stranger, method: 'DELETE' }), 403);

const png = Uint8Array.of(137, 80, 78, 71, 13, 10, 26, 10);
function photo(path, { actor = owner, method = 'POST', type = 'image/png', bytes = png } = {}) {
  const encoded = encodeURIComponent(path);
  const url = method === 'POST' ? `${storage}?name=${encoded}` : `${storage}/${encoded}`;
  return fetch(url, {
    method,
    headers: {
      'Content-Type': type,
      ...(actor ? { Authorization: `Firebase ${actor.idToken}` } : {}),
    },
    body: method === 'POST' ? bytes : undefined,
  });
}

for (const path of [filePath, `users/${uid}/profile/avatar`]) {
  await expectStatus(await photo(path, { actor: null }), 403);
  await expectStatus(await photo(path, { actor: stranger }), 403);
  await expectStatus(await photo(path, { type: 'text/plain' }), 403);
  await expectStatus(await photo(path, { bytes: new Uint8Array(5 * 1024 * 1024 + 1) }), 403);
  await expectStatus(await photo(path), 200);
  await expectStatus(await photo(path, { method: 'GET' }), 200);
  await expectStatus(await photo(path, { actor: stranger, method: 'GET' }), 403);
  await expectStatus(await photo(path, { actor: stranger, method: 'DELETE' }), 403);
  await expectStatus(await photo(path, { method: 'DELETE' }), 204);
}
console.log('Firestore and Storage rules passed for anonymous users, owners and other accounts.');

