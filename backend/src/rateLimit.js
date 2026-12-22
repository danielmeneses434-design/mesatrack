/**
 * Tiny in-memory failed-login limiter (no extra dependency).
 * Blocks a key (IP + email) after MAX_FAILS failures within WINDOW_MS.
 * State resets when the server restarts, which is fine for a single-node cafe app.
 */
const WINDOW_MS = 15 * 60 * 1000;
const MAX_FAILS = 8;

const hits = new Map(); // key -> { count, first }

function keyFor(req, email) {
  return `${req.ip}|${String(email || '').trim().toLowerCase()}`;
}

function check(key, now = Date.now()) {
  const h = hits.get(key);
  if (!h) return { blocked: false };
  if (now - h.first > WINDOW_MS) {
    hits.delete(key);
    return { blocked: false };
  }
  if (h.count >= MAX_FAILS) {
    return { blocked: true, retryAfterSec: Math.ceil((WINDOW_MS - (now - h.first)) / 1000) };
  }
  return { blocked: false };
}

function recordFailure(key, now = Date.now()) {
  const h = hits.get(key);
  if (!h || now - h.first > WINDOW_MS) hits.set(key, { count: 1, first: now });
  else h.count += 1;
}

function clear(key) {
  hits.delete(key);
}

// Keep the map from growing forever.
setInterval(() => {
  const now = Date.now();
  for (const [k, h] of hits) if (now - h.first > WINDOW_MS) hits.delete(k);
}, WINDOW_MS).unref();

module.exports = { keyFor, check, recordFailure, clear, MAX_FAILS, WINDOW_MS };
