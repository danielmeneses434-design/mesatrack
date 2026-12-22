require('express-async-errors');
require('dotenv').config();
const express = require('express');
const cors = require('cors');
const db = require('./db');

const app = express();
// CORS only matters for Flutter *web* (mobile/desktop apps ignore it).
// Set CORS_ORIGINS=http://localhost:5000,https://your-site.com to restrict it;
// when unset, every origin is allowed (fine for local development).
const allowedOrigins = (process.env.CORS_ORIGINS || '')
  .split(',')
  .map((o) => o.trim())
  .filter(Boolean);
if (allowedOrigins.length === 0 && process.env.NODE_ENV === 'production') {
  console.warn('[security] CORS_ORIGINS is not set: every web origin is allowed.');
}
app.use(cors(allowedOrigins.length ? { origin: allowedOrigins } : undefined));
app.use(express.json());

app.get('/api/health', async (req, res) => {
  try {
    await db.query('SELECT 1');
    res.json({ ok: true });
  } catch (e) {
    res.status(500).json({ ok: false, error: 'Cannot reach MySQL. Is XAMPP MySQL running?' });
  }
});

app.use('/api/auth', require('./routes/auth'));
app.use('/api/staff', require('./routes/staff'));
app.use('/api/menu', require('./routes/menu'));
app.use('/api/orders', require('./routes/orders'));
app.use('/api/costs', require('./routes/costs'));
app.use('/api/sales', require('./routes/sales'));

app.use((err, req, res, next) => {
  console.error(err);
  if (err && err.code === 'ER_NO_SUCH_TABLE') {
    return res.status(500).json({
      error: 'Database table missing. Import backend/schema.sql in phpMyAdmin or restart the backend.',
    });
  }
  res.status(500).json({ error: err?.message || 'Server error.' });
});

const port = Number(process.env.PORT || 3000);

db.ensureSchema()
  .then(() => {
    app.listen(port, '0.0.0.0', () => {
      console.log(`MesaTrack API running on http://localhost:${port}`);
    });
  })
  .catch((err) => {
    console.error('Failed to verify MySQL schema on startup:', err.message);
    app.listen(port, '0.0.0.0', () => {
      console.log(`MesaTrack API running on http://localhost:${port} (warning: MySQL check failed)`);
    });
  });
