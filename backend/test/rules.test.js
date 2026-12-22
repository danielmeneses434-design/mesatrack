// Backend rule tests. They run the real Express routes against a stubbed
// database, so no MySQL is needed:  npm test
const test = require('node:test');
const assert = require('node:assert/strict');
const path = require('node:path');
const http = require('node:http');

process.env.JWT_SECRET = 'test-secret-test-secret-123456';

// ---- fake db ---------------------------------------------------------------
const users = {
  1: { id: 1, name: 'Olivia', email: 'o@x', role: 'owner', active: 1 },
  2: { id: 2, name: 'Maria', email: 'm@x', role: 'service', active: 1 },
  3: { id: 3, name: 'Ken', email: 'k@x', role: 'kitchen', active: 1 },
};
let handler = async () => [[]];
const calls = [];
const fakeDb = {
  query: async (sql, params) => {
    calls.push({ sql, params });
    if (/FROM users WHERE id = \?/.test(sql) && /SELECT \*/.test(sql)) return [[users[params[0]]].filter(Boolean)];
    return handler(sql, params);
  },
  getConnection: async () => ({
    beginTransaction: async () => {},
    commit: async () => {},
    rollback: async () => {},
    release: () => {},
    query: fakeDb.query,
  }),
};
require.cache[require.resolve('../src/db')] = {
  id: require.resolve('../src/db'),
  filename: require.resolve('../src/db'),
  loaded: true,
  exports: fakeDb,
};

require('express-async-errors');
const express = require('express');
const { signToken } = require('../src/auth');

const app = express();
app.use(express.json());
app.use('/api/orders', require('../src/routes/orders'));
app.use('/api/costs', require('../src/routes/costs'));
app.use('/api/sales', require('../src/routes/sales'));
app.use((err, req, res, next) => res.status(500).json({ error: err.message }));

let server, base;
test.before(async () => {
  server = http.createServer(app);
  await new Promise((r) => server.listen(0, r));
  base = `http://127.0.0.1:${server.address().port}`;
});
test.after(() => server.close());

const tok = (id) => signToken({ id });
async function call(method, url, who, body) {
  const res = await fetch(base + url, {
    method,
    headers: {
      'content-type': 'application/json',
      ...(who ? { authorization: `Bearer ${tok(who)}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  return { status: res.status, body: await res.json().catch(() => ({})) };
}
const orderRow = (status, extra = {}) => ({
  id: 10, table_number: 'T1', notes: '', status, ready_notified: 0,
  created_by: 2, created_at: new Date(), ...extra,
});

// ---- role matrix -----------------------------------------------------------
test('no token -> 401 on every area', async () => {
  for (const [m, u] of [['GET', '/api/orders'], ['GET', '/api/costs/dishes'], ['GET', '/api/sales/summary']]) {
    assert.equal((await call(m, u)).status, 401, u);
  }
});

test('kitchen cannot pay or cancel', async () => {
  assert.equal((await call('POST', '/api/orders/10/pay', 3, { amountTendered: 999 })).status, 403);
  assert.equal((await call('PATCH', '/api/orders/10/cancel', 3)).status, 403);
});

test('service cannot read costs or sales', async () => {
  assert.equal((await call('GET', '/api/costs/dishes', 2)).status, 403);
  assert.equal((await call('GET', '/api/sales/summary', 2)).status, 403);
  assert.equal((await call('DELETE', '/api/costs/ingredients/1', 2)).status, 403);
  assert.equal((await call('GET', '/api/sales/closings/1', 2)).status, 403);
});

// ---- payments --------------------------------------------------------------
for (const st of ['placed', 'preparing', 'ready', 'cancelled', 'paid']) {
  test(`cannot pay a ${st} order`, async () => {
    handler = async (sql) => (/FROM orders WHERE id = \? FOR UPDATE/.test(sql) ? [[orderRow(st)]] : [[]]);
    const r = await call('POST', '/api/orders/10/pay', 2, { amountTendered: 1000, paymentMethod: 'Cash' });
    assert.equal(r.status, 409);
  });
}

test('rejects unknown payment method', async () => {
  const r = await call('POST', '/api/orders/10/pay', 2, { amountTendered: 1000, paymentMethod: 'Bitcoin' });
  assert.equal(r.status, 400);
});

test('served order can be paid; short tender is rejected', async () => {
  let inserted = false;
  handler = async (sql) => {
    if (/FOR UPDATE/.test(sql)) return [[orderRow('served')]];
    if (/FROM order_items WHERE order_id/.test(sql) && /unit_price, quantity/.test(sql)) return [[{ unit_price: 100, quantity: 2 }]];
    if (/INSERT INTO payments/.test(sql)) { inserted = true; return [{ insertId: 1 }]; }
    if (/UPDATE orders SET status = 'paid'/.test(sql)) return [{ affectedRows: 1 }];
    if (/SELECT \* FROM orders WHERE id/.test(sql)) return [[orderRow('paid')]];
    return [[]];
  };
  const short = await call('POST', '/api/orders/10/pay', 2, { amountTendered: 150, paymentMethod: 'GCash' });
  assert.equal(short.status, 400);
  assert.equal(inserted, false);
  const ok = await call('POST', '/api/orders/10/pay', 2, { amountTendered: 250, paymentMethod: 'GCash' });
  assert.equal(ok.status, 201);
  assert.equal(inserted, true);
});

// ---- status transitions & races --------------------------------------------
test('illegal transitions are 409', async () => {
  const cases = [
    [3, 'served', 'preparing'], // kitchen cannot go backwards
    [3, 'placed', 'ready'],     // kitchen cannot skip
    [2, 'placed', 'preparing'], // service cannot cook
    [2, 'served', 'preparing'],
  ];
  for (const [who, from, to] of cases) {
    handler = async (sql) => (/SELECT \* FROM orders WHERE id/.test(sql) ? [[orderRow(from)]] : [[]]);
    const r = await call('PATCH', '/api/orders/10/status', who, { status: to });
    assert.equal(r.status, 409, `${from}->${to}`);
  }
});

test('status update that loses a race returns 409', async () => {
  handler = async (sql) => {
    if (/SELECT \* FROM orders WHERE id/.test(sql)) return [[orderRow('placed')]];
    if (/UPDATE orders SET status/.test(sql)) return [{ affectedRows: 0 }];
    return [[]];
  };
  assert.equal((await call('PATCH', '/api/orders/10/status', 3, { status: 'preparing' })).status, 409);
});

test('cancel that loses a race returns 409 (not a false success)', async () => {
  handler = async (sql) => {
    if (/SELECT \* FROM orders WHERE id/.test(sql)) return [[orderRow('placed')]];
    if (/UPDATE orders SET status = 'cancelled'/.test(sql)) return [{ affectedRows: 0 }];
    return [[]];
  };
  assert.equal((await call('PATCH', '/api/orders/10/cancel', 2)).status, 409);
});

test('only the waiter who took the order may acknowledge Ready', async () => {
  handler = async (sql) => (/SELECT created_by FROM orders/.test(sql) ? [[{ created_by: 99 }]] : [[]]);
  assert.equal((await call('PATCH', '/api/orders/10/ack-ready', 2)).status, 403);
});

// ---- list: status filter & server-side age ----------------------------------
test('GET /orders?status= filters and returns ageSeconds', async () => {
  calls.length = 0;
  handler = async (sql) => {
    if (/FROM orders/.test(sql) && /age_seconds/.test(sql)) return [[orderRow('placed', { age_seconds: 125 })]];
    return [[]];
  };
  const r = await call('GET', '/api/orders?status=placed,preparing,bogus', 3);
  assert.equal(r.status, 200);
  assert.equal(r.body.orders[0].ageSeconds, 125);
  const q = calls.find((c) => /age_seconds/.test(c.sql));
  assert.match(q.sql, /status IN \(\?,\?\)/);
  assert.deepEqual(q.params, ['placed', 'preparing']);
});

// ---- closing the day ---------------------------------------------------------
function closeHandler({ open = 0, paid = [], expenses = [], cancelled = 0 }) {
  const seen = { insert: null };
  return {
    seen,
    fn: async (sql, params) => {
      if (/status IN \('placed', 'preparing', 'ready', 'served'\)/.test(sql)) return [[{ cnt: open }]];
      if (/JOIN payments p/.test(sql)) return [paid];
      if (/FROM expenses WHERE day_closing_id IS NULL/.test(sql)) return [expenses];
      if (/status = 'cancelled'/.test(sql) && /COUNT/.test(sql)) return [[{ cnt: cancelled }]];
      if (/SUM\(oi\.unit_cost/.test(sql)) return [[{ cost: 40 }]];
      if (/INSERT INTO day_closings/.test(sql)) { seen.insert = { sql, params }; return [{ insertId: 5 }]; }
      return [{ affectedRows: 1 }];
    },
  };
}

test('close-day: blocked while orders are open', async () => {
  handler = closeHandler({ open: 2 }).fn;
  assert.equal((await call('POST', '/api/sales/close-day', 1, {})).status, 409);
});

test('close-day: nothing at all -> 400', async () => {
  handler = closeHandler({}).fn;
  assert.equal((await call('POST', '/api/sales/close-day', 1, {})).status, 400);
});

test('close-day: only cancelled orders now archives them', async () => {
  const h = closeHandler({ cancelled: 3 });
  handler = h.fn;
  assert.equal((await call('POST', '/api/sales/close-day', 1, {})).status, 201);
  assert.ok(h.seen.insert);
});

test('close-day: uses restaurant date and stores food cost', async () => {
  const h = closeHandler({ paid: [{ id: 1, total_amount: 300 }], expenses: [{ id: 1, amount: 50 }] });
  handler = h.fn;
  assert.equal((await call('POST', '/api/sales/close-day', 1, {})).status, 201);
  const [date, sales, exp, net, count, food] = h.seen.insert.params;
  assert.match(date, /^\d{4}-\d{2}-\d{2}$/);
  assert.deepEqual([sales, exp, net, count, food], [300, 50, 250, 1, 40]);
  assert.ok(!/CURDATE/.test(h.seen.insert.sql));
});

// ---- small modules -------------------------------------------------------------
test('businessDate follows APP_TIMEZONE, not UTC', () => {
  const { businessDate } = require('../src/time');
  // 2026-12-15 20:00 UTC is already 16 Dec in Manila (UTC+8).
  assert.equal(businessDate(new Date('2026-12-15T20:00:00Z')), '2026-12-16');
  assert.equal(businessDate(new Date('2026-12-15T10:00:00Z')), '2026-12-15');
});

test('login limiter blocks after repeated failures and expires', () => {
  const rl = require('../src/rateLimit');
  const key = 'ip|a@b';
  const t0 = 1_000_000;
  for (let i = 0; i < rl.MAX_FAILS; i++) rl.recordFailure(key, t0 + i);
  assert.equal(rl.check(key, t0 + 100).blocked, true);
  assert.equal(rl.check(key, t0 + rl.WINDOW_MS + 1000).blocked, false);
  rl.recordFailure(key, t0);
  rl.clear(key);
  assert.equal(rl.check(key, t0).blocked, false);
});

test('schema.sql splits into 9 CREATE TABLE statements, FKs and new columns included', () => {
  const { schemaStatements } = require('../src/schemaSql');
  const st = schemaStatements();
  assert.equal(st.length, 9);
  assert.ok(st.every((s) => /^CREATE TABLE IF NOT EXISTS/.test(s)));
  const all = st.join('\n');
  assert.match(all, /FOREIGN KEY \(created_by\) REFERENCES users/);
  assert.match(all, /unit_cost\s+DECIMAL/);
  assert.match(all, /food_cost\s+DECIMAL/);
  assert.ok(!/--/.test(all), 'comments stripped');
});
