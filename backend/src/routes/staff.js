const express = require('express');
const bcrypt = require('bcryptjs');
const db = require('../db');
const { requireAuth, requireRole, publicUser } = require('../auth');

const router = express.Router();
router.use(requireAuth, requireRole('owner'));

// List staff (service + kitchen accounts).
router.get('/', async (req, res) => {
  const [rows] = await db.query(
    "SELECT * FROM users WHERE role IN ('service','kitchen') ORDER BY role, name"
  );
  res.json({ staff: rows.map(publicUser) });
});

// Create a staff account.
router.post('/', async (req, res) => {
  try {
    const { name, email, password, role } = req.body || {};
    if (!name || !email || !password || String(password).length < 6) {
      return res.status(400).json({ error: 'Name, email and a password of at least 6 characters are required.' });
    }
    if (!['service', 'kitchen'].includes(role)) {
      return res.status(400).json({ error: 'Role must be service or kitchen.' });
    }
    const hash = await bcrypt.hash(String(password), 10);
    const [r] = await db.query(
      'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
      [String(name).trim(), String(email).trim().toLowerCase(), hash, role]
    );
    const [rows] = await db.query('SELECT * FROM users WHERE id = ?', [r.insertId]);
    res.status(201).json({ user: publicUser(rows[0]) });
  } catch (e) {
    if (e.code === 'ER_DUP_ENTRY') return res.status(409).json({ error: 'That email is already registered.' });
    console.error(e);
    res.status(500).json({ error: 'Server error.' });
  }
});

// Update name, enable/disable, or reset password.
router.patch('/:id', async (req, res) => {
  try {
    const id = Number(req.params.id);
    const [rows] = await db.query("SELECT * FROM users WHERE id = ? AND role IN ('service','kitchen')", [id]);
    if (rows.length === 0) return res.status(404).json({ error: 'Staff account not found.' });

    const { name, active, password } = req.body || {};
    const sets = [];
    const vals = [];
    if (name !== undefined) {
      if (!String(name).trim()) return res.status(400).json({ error: 'Name cannot be empty.' });
      sets.push('name = ?'); vals.push(String(name).trim());
    }
    if (active !== undefined) { sets.push('active = ?'); vals.push(active ? 1 : 0); }
    if (password !== undefined) {
      if (String(password).length < 6) return res.status(400).json({ error: 'Password must be at least 6 characters.' });
      sets.push('password_hash = ?'); vals.push(await bcrypt.hash(String(password), 10));
    }
    if (sets.length === 0) return res.status(400).json({ error: 'Nothing to update.' });
    await db.query(`UPDATE users SET ${sets.join(', ')} WHERE id = ?`, [...vals, id]);
    const [out] = await db.query('SELECT * FROM users WHERE id = ?', [id]);
    res.json({ user: publicUser(out[0]) });
  } catch (e) {
    console.error(e);
    res.status(500).json({ error: 'Server error.' });
  }
});

module.exports = router;
