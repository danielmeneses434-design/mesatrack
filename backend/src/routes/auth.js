const express = require('express');
const bcrypt = require('bcryptjs');
const db = require('../db');
const { signToken, publicUser, requireAuth } = require('../auth');
const limiter = require('../rateLimit');

const router = express.Router();

// One-time setup: only works while no owner exists yet.
router.post('/register-owner', async (req, res) => {
  try {
    const { name, email, password } = req.body || {};
    if (!name || !email || !password || String(password).length < 6) {
      return res.status(400).json({
        error: 'Name, email and a password of at least 6 characters are required.',
      });
    }
    const [owners] = await db.query("SELECT id FROM users WHERE role = 'owner' LIMIT 1");
    if (owners.length > 0) {
      return res.status(409).json({
        error: 'An owner account already exists. Please log in instead.',
      });
    }
    const hash = await bcrypt.hash(String(password), 10);
    const [result] = await db.query(
      "INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, 'owner')",
      [String(name).trim(), String(email).trim().toLowerCase(), hash]
    );
    const [rows] = await db.query('SELECT * FROM users WHERE id = ?', [result.insertId]);
    res.status(201).json({ token: signToken(rows[0]), user: publicUser(rows[0]) });
  } catch (e) {
    if (e.code === 'ER_DUP_ENTRY') {
      return res.status(409).json({ error: 'That email is already registered.' });
    }
    console.error(e);
    res.status(500).json({ error: 'Server error.' });
  }
});

router.post('/login', async (req, res) => {
  try {
    const { email, password } = req.body || {};
    if (!email || !password) {
      return res.status(400).json({ error: 'Email and password are required.' });
    }
    const limitKey = limiter.keyFor(req, email);
    const state = limiter.check(limitKey);
    if (state.blocked) {
      res.set('Retry-After', String(state.retryAfterSec));
      return res.status(429).json({
        error: `Too many failed attempts. Try again in ${Math.ceil(state.retryAfterSec / 60)} minute(s).`,
      });
    }
    const [rows] = await db.query('SELECT * FROM users WHERE email = ?', [
      String(email).trim().toLowerCase(),
    ]);
    const user = rows[0];
    const ok = user && (await bcrypt.compare(String(password), user.password_hash));
    if (!ok) {
      limiter.recordFailure(limitKey);
      return res.status(401).json({ error: 'Wrong email or password.' });
    }
    limiter.clear(limitKey);
    if (!user.active) return res.status(403).json({ error: 'This account has been disabled.' });
    res.json({ token: signToken(user), user: publicUser(user) });
  } catch (e) {
    console.error(e);
    res.status(500).json({ error: 'Server error.' });
  }
});

router.get('/me', requireAuth, (req, res) => {
  res.json({ user: req.user });
});

module.exports = router;
