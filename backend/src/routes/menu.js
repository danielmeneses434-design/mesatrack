const express = require('express');
const db = require('../db');
const { requireAuth, requireRole } = require('../auth');

const router = express.Router();
router.use(requireAuth);

const toJson = (r) => ({
  id: r.id,
  name: r.name,
  category: r.category,
  price: r.price,
  soldOut: !!r.sold_out,
});

function parsePrice(v) {
  const n = Number(v);
  return Number.isFinite(n) && n >= 0 && n < 100000 ? Math.round(n * 100) / 100 : null;
}

// Everyone signed in can read the menu.
router.get('/', async (req, res) => {
  const [rows] = await db.query('SELECT * FROM menu_items WHERE active = 1 ORDER BY category, name');
  res.json({ items: rows.map(toJson) });
});

// Owner: add item.
router.post('/', requireRole('owner'), async (req, res) => {
  const { name, category, price } = req.body || {};
  const p = parsePrice(price);
  if (!name || !String(name).trim() || p === null) {
    return res.status(400).json({ error: 'A name and a valid price are required.' });
  }
  const [r] = await db.query(
    'INSERT INTO menu_items (name, category, price) VALUES (?, ?, ?)',
    [String(name).trim(), String(category || 'Mains').trim() || 'Mains', p]
  );
  const [rows] = await db.query('SELECT * FROM menu_items WHERE id = ?', [r.insertId]);
  res.status(201).json({ item: toJson(rows[0]) });
});

// Owner: edit name / category / price.
router.patch('/:id', requireRole('owner'), async (req, res) => {
  const id = Number(req.params.id);
  const { name, category, price } = req.body || {};
  const sets = [], vals = [];
  if (name !== undefined) {
    if (!String(name).trim()) return res.status(400).json({ error: 'Name cannot be empty.' });
    sets.push('name = ?'); vals.push(String(name).trim());
  }
  if (category !== undefined) { sets.push('category = ?'); vals.push(String(category).trim() || 'Mains'); }
  if (price !== undefined) {
    const p = parsePrice(price);
    if (p === null) return res.status(400).json({ error: 'Invalid price.' });
    sets.push('price = ?'); vals.push(p);
  }
  if (sets.length === 0) return res.status(400).json({ error: 'Nothing to update.' });
  const [u] = await db.query(`UPDATE menu_items SET ${sets.join(', ')} WHERE id = ? AND active = 1`, [...vals, id]);
  if (u.affectedRows === 0) return res.status(404).json({ error: 'Menu item not found.' });
  const [rows] = await db.query('SELECT * FROM menu_items WHERE id = ?', [id]);
  res.json({ item: toJson(rows[0]) });
});

// Owner or kitchen: mark sold out / available again.
router.patch('/:id/sold-out', requireRole('owner', 'kitchen'), async (req, res) => {
  const id = Number(req.params.id);
  const soldOut = !!(req.body || {}).soldOut;
  const [u] = await db.query('UPDATE menu_items SET sold_out = ? WHERE id = ? AND active = 1', [soldOut ? 1 : 0, id]);
  if (u.affectedRows === 0) return res.status(404).json({ error: 'Menu item not found.' });
  const [rows] = await db.query('SELECT * FROM menu_items WHERE id = ?', [id]);
  res.json({ item: toJson(rows[0]) });
});

// Owner: remove from menu (soft delete, so old orders stay valid later).
router.delete('/:id', requireRole('owner'), async (req, res) => {
  const [u] = await db.query('UPDATE menu_items SET active = 0 WHERE id = ?', [Number(req.params.id)]);
  if (u.affectedRows === 0) return res.status(404).json({ error: 'Menu item not found.' });
  res.json({ ok: true });
});

module.exports = router;
