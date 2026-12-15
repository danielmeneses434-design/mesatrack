const express = require('express');
const db = require('../db');
const { requireAuth, requireRole } = require('../auth');

const router = express.Router();
router.use(requireAuth, requireRole('owner'));

// Current open day's sales summary, expenses, and archived day closings
router.get('/summary', async (req, res) => {
  // Paid orders in current open shift (day_closing_id IS NULL)
  const [paidRows] = await db.query(
    `SELECT o.id, o.table_number, p.total_amount, p.payment_method, p.paid_at
     FROM orders o
     JOIN payments p ON p.order_id = o.id
     WHERE o.day_closing_id IS NULL AND o.status = 'paid'
     ORDER BY p.paid_at DESC`
  );

  // Unpaid/open orders count (placed, preparing, ready, served)
  const [openRows] = await db.query(
    `SELECT COUNT(*) AS cnt
     FROM orders
     WHERE day_closing_id IS NULL AND status IN ('placed', 'preparing', 'ready', 'served')`
  );

  // Expenses in current open shift
  const [expenseRows] = await db.query(
    `SELECT e.id, e.description, e.category, e.amount, e.created_at, u.name AS recorded_by_name
     FROM expenses e
     LEFT JOIN users u ON u.id = e.recorded_by
     WHERE e.day_closing_id IS NULL
     ORDER BY e.created_at DESC, e.id DESC`
  );

  // Past closed days (archive)
  const [archiveRows] = await db.query(
    `SELECT dc.*, u.name AS closed_by_name
     FROM day_closings dc
     LEFT JOIN users u ON u.id = dc.closed_by
     ORDER BY dc.closed_at DESC, dc.id DESC
     LIMIT 30`
  );

  const totalSales = Math.round(
    paidRows.reduce((sum, r) => sum + Number(r.total_amount), 0) * 100
  ) / 100;
  const totalExpenses = Math.round(
    expenseRows.reduce((sum, r) => sum + Number(r.amount), 0) * 100
  ) / 100;
  const netProfit = Math.round((totalSales - totalExpenses) * 100) / 100;

  // Payment breakdown by method
  const byMethod = {};
  for (const r of paidRows) {
    const m = r.payment_method || 'Cash';
    byMethod[m] = Math.round(((byMethod[m] || 0) + Number(r.total_amount)) * 100) / 100;
  }

  res.json({
    currentDay: {
      totalSales,
      totalExpenses,
      netProfit,
      paidOrderCount: paidRows.length,
      openOrderCount: Number(openRows[0]?.cnt || 0),
      byMethod,
      expenses: expenseRows.map((e) => ({
        id: e.id,
        description: e.description,
        category: e.category,
        amount: Number(e.amount),
        recordedByName: e.recorded_by_name || 'Owner',
        createdAt: e.created_at,
      })),
    },
    archive: archiveRows.map((a) => ({
      id: a.id,
      closingDate: a.closing_date,
      totalSales: Number(a.total_sales),
      totalExpenses: Number(a.total_expenses),
      netProfit: Number(a.net_profit),
      paidOrderCount: Number(a.paid_order_count),
      notes: a.notes || '',
      closedByName: a.closed_by_name || 'Owner',
      closedAt: a.closed_at,
    })),
  });
});

// Record an expense for the current open day
router.post('/expenses', async (req, res) => {
  const { description, category, amount } = req.body || {};
  const cleanDesc = String(description || '').trim();
  const cleanCat = String(category || 'Supplies').trim() || 'Supplies';
  const amt = Number(amount);

  if (!cleanDesc || !Number.isFinite(amt) || amt <= 0) {
    return res.status(400).json({ error: 'Description and an amount greater than 0 are required.' });
  }

  const [r] = await db.query(
    'INSERT INTO expenses (description, category, amount, recorded_by) VALUES (?, ?, ?, ?)',
    [cleanDesc, cleanCat, Math.round(amt * 100) / 100, req.user.id]
  );
  res.status(201).json({ id: r.insertId });
});

// Delete an unarchived expense
router.delete('/expenses/:id', async (req, res) => {
  const id = Number(req.params.id);
  const [u] = await db.query('DELETE FROM expenses WHERE id = ? AND day_closing_id IS NULL', [id]);
  if (u.affectedRows === 0) {
    return res.status(404).json({ error: 'Open expense not found.' });
  }
  res.json({ ok: true });
});

// Close the current day and archive all paid/cancelled orders & expenses
router.post('/close-day', async (req, res) => {
  const notes = req.body?.notes ? String(req.body.notes).trim().slice(0, 255) : null;

  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();

    const [openOrders] = await conn.query(
      `SELECT COUNT(*) AS cnt FROM orders
       WHERE day_closing_id IS NULL AND status IN ('placed', 'preparing', 'ready', 'served')`
    );
    if (Number(openOrders[0]?.cnt || 0) > 0) {
      await conn.rollback();
      return res.status(409).json({
        error: 'There are still active unpaid orders. Please settle or cancel them before closing the day.',
      });
    }

    const [paidRows] = await conn.query(
      `SELECT o.id, p.total_amount
       FROM orders o
       JOIN payments p ON p.order_id = o.id
       WHERE o.day_closing_id IS NULL AND o.status = 'paid'`
    );
    const [expenseRows] = await conn.query(
      `SELECT id, amount FROM expenses WHERE day_closing_id IS NULL`
    );

    if (paidRows.length === 0 && expenseRows.length === 0) {
      await conn.rollback();
      return res.status(400).json({
        error: 'No paid orders or expenses to close for today.',
      });
    }

    const totalSales = Math.round(
      paidRows.reduce((sum, r) => sum + Number(r.total_amount), 0) * 100
    ) / 100;
    const totalExpenses = Math.round(
      expenseRows.reduce((sum, r) => sum + Number(r.amount), 0) * 100
    ) / 100;
    const netProfit = Math.round((totalSales - totalExpenses) * 100) / 100;

    const [closeRes] = await conn.query(
      `INSERT INTO day_closings
       (closing_date, total_sales, total_expenses, net_profit, paid_order_count, notes, closed_by)
       VALUES (CURDATE(), ?, ?, ?, ?, ?, ?)`,
      [totalSales, totalExpenses, netProfit, paidRows.length, notes, req.user.id]
    );
    const closingId = closeRes.insertId;

    await conn.query(
      `UPDATE orders SET day_closing_id = ? WHERE day_closing_id IS NULL AND status IN ('paid', 'cancelled')`,
      [closingId]
    );
    await conn.query(
      `UPDATE expenses SET day_closing_id = ? WHERE day_closing_id IS NULL`,
      [closingId]
    );

    await conn.commit();
    res.status(201).json({ closingId });
  } catch (e) {
    await conn.rollback();
    throw e;
  } finally {
    conn.release();
  }
});

module.exports = router;
