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
  const [userRows] = await db.query(
    'SELECT id, name FROM users WHERE id IN (?)',
    [[...new Set(orderRows.map((o) => o.created_by))]]
  );
  const creatorMap = new Map(userRows.map((u) => [u.id, u.name]));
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
    return {
      id: o.id,
      tableNumber: o.table_number,
      notes: o.notes || '',
      status: o.status,
      createdBy: o.created_by,
      createdByName: creatorMap.get(o.created_by) || 'Staff',
      createdAt: o.created_at,
      total: Math.round(total * 100) / 100,
      items,
    };
  });
}

// Service, kitchen, and owner can view orders.
router.get('/', requireRole('service', 'kitchen', 'owner'), async (req, res) => {
  const [rows] = await db.query(
    `SELECT * FROM orders
     WHERE status IN ('placed', 'preparing', 'ready', 'served', 'cancelled')
     ORDER BY created_at DESC, id DESC`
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

    const cleanNotes = notes ? String(notes).trim().slice(0, 255) : null;
    const [orderRes] = await conn.query(
      "INSERT INTO orders (table_number, notes, status, created_by) VALUES (?, ?, 'placed', ?)",
      [cleanTable, cleanNotes, req.user.id]
    );
    const orderId = orderRes.insertId;

    for (const entry of normalized) {
      const m = menuMap.get(entry.menuItemId);
      await conn.query(
        'INSERT INTO order_items (order_id, menu_item_id, item_name, unit_price, quantity, notes) VALUES (?, ?, ?, ?, ?, ?)',
        [orderId, m.id, m.name, m.price, entry.qty, entry.itemNotes]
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
  if (rows.length === 0) {
    return res.status(404).json({ error: 'Order not found.' });
  }
  const order = rows[0];
  if (order.status !== 'placed') {
    return res.status(409).json({
      error: `Cannot cancel order because it is already "${order.status}". Only Placed orders can be cancelled.`,
    });
  }

  await db.query("UPDATE orders SET status = 'cancelled' WHERE id = ? AND status = 'placed'", [id]);
  const [updatedRows] = await db.query('SELECT * FROM orders WHERE id = ?', [id]);
  const [hydrated] = await hydrateOrders(updatedRows);
  res.json({ order: hydrated });
});

module.exports = router;
