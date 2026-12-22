const jwt = require('jsonwebtoken');
const db = require('./db');

const DEV_SECRET = 'dev-secret-change-me';
const SECRET = process.env.JWT_SECRET || DEV_SECRET;
const WEAK = [DEV_SECRET, 'change-this-to-any-long-random-text'];
if (WEAK.includes(SECRET) || SECRET.length < 16) {
  if (process.env.NODE_ENV === 'production') {
    // Refuse to run a production server with a guessable signing key.
    throw new Error('JWT_SECRET must be set to a long random value (16+ chars) in production.');
  }
  console.warn('[security] JWT_SECRET is missing or weak. Set a long random value in backend/.env before going live.');
}

function signToken(user) {
  return jwt.sign({ id: user.id }, SECRET, { expiresIn: '7d' });
}

function publicUser(row) {
  return {
    id: row.id,
    name: row.name,
    email: row.email,
    role: row.role,
    active: !!row.active,
  };
}

/** Requires a valid token and an active user. Sets req.user. */
async function requireAuth(req, res, next) {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Not signed in.' });
  try {
    const { id } = jwt.verify(token, SECRET);
    const [rows] = await db.query('SELECT * FROM users WHERE id = ?', [id]);
    if (rows.length === 0 || !rows[0].active) {
      return res.status(401).json({ error: 'Account is not available.' });
    }
    req.user = publicUser(rows[0]);
    next();
  } catch (e) {
    return res.status(401).json({ error: 'Session expired. Please log in again.' });
  }
}

/** Use after requireAuth: requireRole('owner'), requireRole('service','owner') */
function requireRole(...roles) {
  return (req, res, next) =>
    roles.includes(req.user.role)
      ? next()
      : res.status(403).json({ error: 'You do not have access to this.' });
}

module.exports = { signToken, publicUser, requireAuth, requireRole };
