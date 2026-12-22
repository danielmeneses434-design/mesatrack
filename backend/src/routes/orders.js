const express = require('express');
const db = require('../db');
const { requireAuth, requireRole } = require('../auth');

const router = express.Router();
router.use(requireAuth);

async function hydrateOrders(orderRows) {
  if (orderRows.length === 0) return [];
  const ids = orderRows.map((o) => o.id);
  const placeholders = ids.map(() => '?').join(',');
  const [itemRows] = await db.query(
    `SELECT * FROM order_items WHERE order_id IN (${placeholders}) ORDER BY id ASC`,
    ids
  );
  const [paymentRows] = await db.query(
    `SELECT * FROM payments WHERE order_id IN (${placeholders})`,
    ids
  );
  const userIds = [...new Set(orderRows.map((o) => o.created_by))];
  const [userRows] = await db.query('SELECT id, name FROM users WHERE id IN (?)', [userIds]);
  const creatorMap = new Map(userRows.map((u) => [u.id, u.name]));
  const paymentMap = new Map(paymentRows.map((p) => [p.order_id, p]));

  const itemsByOrder = new Map();
  for (const row of itemRows) {
    const list = itemsByOrder.get(row.order_id) || [];
    list.push({
      id: row.id,
      orderId: row.order_id,
      menuItemId: row.menu_item_id,
      name: row.item_name,
      unitPrice: Number(row.unit_price),
      quantity: Number(row.quantity),
      notes: row.notes || '',
    });
    itemsByOrder.set(row.order_id, list);
  }

  return orderRows.map((o) => {
    const items = itemsByOrder.get(o.id) || [];
    const total = items.reduce((sum, it) => sum + it.unitPrice * it.quantity, 0);
    const pay = paymentMap.get(o.id);
    return {
      id: o.id,
      tableNumber: o.table_number,
      notes: o.notes || '',
      status: o.status,
      readyNotified: !!o.ready_notified,
      createdBy: o.created_by,
      createdByName: creatorMap.get(o.created_by) || 'Staff',
      createdAt: o.created_at,
      // Seconds since the order was placed, measured by the database clock so a
      // wrong phone clock cannot make tickets look late (or fresh).
      ageSeconds: o.age_seconds != null ? Number(o.age_seconds) : null,
      total: Math.round(total * 100) / 100,
      items,
      payment: pay
        ? {
            id: pay.id,
            totalAmount: Number(pay.total_amount),
            amountTendered: Number(pay.amount_tendered),
            changeAmount: Number(pay.change_amount),
            paymentMethod: pay.payment_method,
            paidAt: pay.paid_at,
          }
        : null,
    };
  });
}

const ORDER_STATUSES = ['placed', 'preparing', 'ready', 'served', 'paid', 'cancelled'];
const PAYMENT_METHODS = ['Cash', 'GCash', 'Card'];

// Service, kitchen, and owner view current unclosed day's orders.
// Optional ?status=placed,preparing,ready limits the result (the kitchen board
// uses this so it does not download paid/cancelled orders every 3 seconds).
// Active orders (placed/preparing/ready) are oldest-first so the kitchen works
// in the order tickets arrived; finished orders are newest-first.
router.get('/', requireRole('service', 'kitchen', 'owner'), async (req, res) => {
  const wanted = String(req.query.status || '')
    .split(',')
    .map((s) => s.trim().toLowerCase())
    .filter((s) => ORDER_STATUSES.includes(s));

  const where = ['day_closing_id IS NULL'];
  const params = [];
  if (wanted.length > 0) {
    where.push(`status IN (${wanted.map(() => '?').join(',')})`);
    params.push(...wanted);
  }

  const [rows] = await db.query(
    `SELECT *, TIMESTAMPDIFF(SECOND, created_at, NOW()) AS age_seconds FROM orders
     WHERE ${where.join(' AND ')}
     ORDER BY
       CASE status
         WHEN 'placed' THEN 1
         WHEN 'preparing' THEN 2
         WHEN 'ready' THEN 3
         WHEN 'served' THEN 4
         WHEN 'paid' THEN 5
         WHEN 'cancelled' THEN 6
       END,
       CASE WHEN status IN ('placed','preparing','ready')
            THEN UNIX_TIMESTAMP(created_at)
            ELSE -UNIX_TIMESTAMP(created_at) END ASC,
       id ASC`,
    params
  );
  const orders = await hydrateOrders(rows);
  res.json({ orders });
});

// Service (or owner) creates a table order with items and optional notes.
router.post('/', requireRole('service', 'owner'), async (req, res) => {
  const { tableNumber, notes, items } = req.body || {};
  const cleanTable = String(tableNumber || '').trim();
  if (!cleanTable) {
    return res.status(400).json({ error: 'Table number or label is required.' });
  }
  if (!Array.isArray(items) || items.length === 0) {
    return res.status(400).json({ error: 'Select at least one menu item.' });
  }

  const normalized = [];
  for (const raw of items) {
    const menuItemId = Number(raw.menuItemId);
    const qty = Number(raw.quantity || 1);
    const itemNotes = raw.notes ? String(raw.notes).trim().slice(0, 255) : null;
    if (!Number.isInteger(menuItemId) || menuItemId <= 0 || !Number.isInteger(qty) || qty <= 0) {
      return res.status(400).json({ error: 'Invalid item selection or quantity.' });
    }
    normalized.push({ menuItemId, qty, itemNotes });
  }

  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();

    const menuIds = [...new Set(normalized.map((i) => i.menuItemId))];
    const placeholders = menuIds.map(() => '?').join(',');
    const [menuRows] = await conn.query(
      `SELECT id, name, price, sold_out, active FROM menu_items WHERE id IN (${placeholders})`,
      menuIds
    );
    const menuMap = new Map(menuRows.map((m) => [m.id, m]));

    for (const entry of normalized) {
      const m = menuMap.get(entry.menuItemId);
      if (!m || !m.active) {
        await conn.rollback();
        return res.status(400).json({ error: 'One or more selected menu items are no longer available.' });
      }
      if (m.sold_out) {
        await conn.rollback();
        return res.status(409).json({ error: `"${m.name}" is currently sold out.` });
      }
    }

    // Snapshot each dish's recipe cost now, so later ingredient price changes
    // never rewrite what past orders actually cost.
    const [costRows] = await conn.query(
      `SELECT di.menu_item_id, SUM(di.quantity_used * i.unit_cost) AS cost
       FROM dish_ingredients di
       JOIN ingredients i ON i.id = di.ingredient_id AND i.active = 1
       WHERE di.menu_item_id IN (${placeholders})
       GROUP BY di.menu_item_id`,
      menuIds
    );
    const costMap = new Map(costRows.map((r) => [r.menu_item_id, Math.round(Number(r.cost) * 100) / 100]));

    const cleanNotes = notes ? String(notes).trim().slice(0, 255) : null;
    const [orderRes] = await conn.query(
      "INSERT INTO orders (table_number, notes, status, ready_notified, created_by) VALUES (?, ?, 'placed', 0, ?)",
      [cleanTable, cleanNotes, req.user.id]
    );
    const orderId = orderRes.insertId;

    for (const entry of normalized) {
      const m = menuMap.get(entry.menuItemId);
      await conn.query(
        'INSERT INTO order_items (order_id, menu_item_id, item_name, unit_price, quantity, unit_cost, notes) VALUES (?, ?, ?, ?, ?, ?, ?)',
        [orderId, m.id, m.name, m.price, entry.qty, costMap.get(m.id) || 0, entry.itemNotes]
      );
    }

    await conn.commit();
    const [createdRows] = await conn.query('SELECT * FROM orders WHERE id = ?', [orderId]);
    const [hydrated] = await hydrateOrders(createdRows);
    res.status(201).json({ order: hydrated });
  } catch (e) {
    await conn.rollback();
    throw e;
  } finally {
    conn.release();
  }
});

// Service (or owner) cancels an order ONLY while its status is still 'placed'.
router.patch('/:id/cancel', requireRole('service', 'owner'), async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    return res.status(400).json({ error: 'Invalid order ID.' });
  }

  const [rows] = await db.query('SELECT * FROM orders WHERE id = ?', [id]);
  if (rows.length === 0) return res.status(404).json({ error: 'Order not found.' });
  const order = rows[0];
  if (order.status !== 'placed') {
    return res.status(409).json({
      error: `Cannot cancel order because it is already "${order.status}". Only Placed orders can be cancelled.`,
    });
  }

  const [upd] = await db.query(
    "UPDATE orders SET status = 'cancelled' WHERE id = ? AND status = 'placed'",
    [id]
  );
  if (upd.affectedRows === 0) {
    // The kitchen moved it between our check and the update.
    return res.status(409).json({
      error: 'The kitchen just started this order, so it can no longer be cancelled.',
    });
  }
  const [updatedRows] = await db.query('SELECT * FROM orders WHERE id = ?', [id]);
  const [hydrated] = await hydrateOrders(updatedRows);
  res.json({ order: hydrated });
});

// Part 4: Kitchen / Service / Owner order status progression
router.patch('/:id/status', requireRole('kitchen', 'service', 'owner'), async (req, res) => {
  const id = Number(req.params.id);
  const nextStatus = String((req.body || {}).status || '').trim().toLowerCase();
  if (!Number.isInteger(id) || id <= 0) {
    return res.status(400).json({ error: 'Invalid order ID.' });
  }

  const [rows] = await db.query('SELECT * FROM orders WHERE id = ?', [id]);
  if (rows.length === 0) return res.status(404).json({ error: 'Order not found.' });
  const current = rows[0].status;

  const allowedByRole = {
    kitchen: { placed: ['preparing'], preparing: ['ready'] },
    service: { ready: ['served'] },
    owner: { placed: ['preparing'], preparing: ['ready'], ready: ['served'] },
  };
  const validTargets = (allowedByRole[req.user.role] || {})[current] || [];
  if (!validTargets.includes(nextStatus)) {
    return res.status(409).json({
      error: `Cannot move order from "${current}" to "${nextStatus}" as ${req.user.role}.`,
    });
  }

  const resetNotified = nextStatus === 'ready' ? 0 : rows[0].ready_notified;
  const [upd] = await db.query(
    'UPDATE orders SET status = ?, ready_notified = ? WHERE id = ? AND status = ?',
    [nextStatus, resetNotified, id, current]
  );
  if (upd.affectedRows === 0) {
    return res.status(409).json({
      error: 'This order was just updated by someone else. The list has been refreshed.',
    });
  }
  const [updatedRows] = await db.query('SELECT * FROM orders WHERE id = ?', [id]);
  const [hydrated] = await hydrateOrders(updatedRows);
  res.json({ order: hydrated });
});

// Part 4: Service/owner acknowledges Ready alert
router.patch('/:id/ack-ready', requireRole('service', 'owner'), async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id) || id <= 0) {
    return res.status(400).json({ error: 'Invalid order ID.' });
  }
  const [found] = await db.query('SELECT created_by FROM orders WHERE id = ?', [id]);
  if (found.length === 0) return res.status(404).json({ error: 'Order not found.' });
  if (req.user.role !== 'owner' && found[0].created_by !== req.user.id) {
    return res.status(403).json({ error: 'Only the waiter who took this order can acknowledge it.' });
  }
  await db.query('UPDATE orders SET ready_notified = 1 WHERE id = ?', [id]);
  const [updatedRows] = await db.query('SELECT * FROM orders WHERE id = ?', [id]);
  const [hydrated] = await hydrateOrders(updatedRows);
  res.json({ order: hydrated });
});

// Part 5: Billing & payment recording
router.post('/:id/pay', requireRole('service', 'owner'), async (req, res) => {
  const id = Number(req.params.id);
  const amountTendered = Number((req.body || {}).amountTendered);
  const paymentMethod = String((req.body || {}).paymentMethod || 'Cash').trim() || 'Cash';
  if (!PAYMENT_METHODS.includes(paymentMethod)) {
    return res.status(400).json({ error: `Payment method must be one of: ${PAYMENT_METHODS.join(', ')}.` });
  }

  if (!Number.isInteger(id) || id <= 0) {
    return res.status(400).json({ error: 'Invalid order ID.' });
  }
  if (!Number.isFinite(amountTendered) || amountTendered < 0) {
    return res.status(400).json({ error: 'Enter a valid amount tendered.' });
  }

  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();
    const [orderRows] = await conn.query('SELECT * FROM orders WHERE id = ? FOR UPDATE', [id]);
    if (orderRows.length === 0) {
      await conn.rollback();
      return res.status(404).json({ error: 'Order not found.' });
    }
    const order = orderRows[0];
    if (order.status === 'cancelled') {
      await conn.rollback();
      return res.status(409).json({ error: 'Cancelled orders cannot be paid.' });
    }
    if (order.status === 'paid') {
      await conn.rollback();
      return res.status(409).json({ error: 'This order is already paid.' });
    }

    if (order.status !== 'served') {
      await conn.rollback();
      return res.status(409).json({
        error: `Only served orders can be paid. This order is "${order.status}".`,
      });
    }

    const [itemRows] = await conn.query('SELECT unit_price, quantity FROM order_items WHERE order_id = ?', [id]);
    const totalAmount =
      Math.round(
        itemRows.reduce((sum, r) => sum + Number(r.unit_price) * Number(r.quantity), 0) * 100
      ) / 100;

    const tenderedRounded = Math.round(amountTendered * 100) / 100;
    if (tenderedRounded + 1e-9 < totalAmount) {
      await conn.rollback();
      return res.status(400).json({
        error: `Amount tendered (${tenderedRounded.toFixed(2)}) is less than total (${totalAmount.toFixed(2)}).`,
      });
    }

    const changeAmount = Math.round((tenderedRounded - totalAmount) * 100) / 100;

    await conn.query(
      'INSERT INTO payments (order_id, total_amount, amount_tendered, change_amount, payment_method, paid_by) VALUES (?, ?, ?, ?, ?, ?)',
      [id, totalAmount, tenderedRounded, changeAmount, paymentMethod, req.user.id]
    );
    await conn.query("UPDATE orders SET status = 'paid' WHERE id = ?", [id]);

    await conn.commit();
    const [updatedRows] = await conn.query('SELECT * FROM orders WHERE id = ?', [id]);
    const [hydrated] = await hydrateOrders(updatedRows);
    res.status(201).json({ order: hydrated });
  } catch (e) {
    await conn.rollback();
    throw e;
  } finally {
    conn.release();
  }
});

module.exports = router;
