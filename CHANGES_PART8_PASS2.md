# MesaTrack – Part 8, pass 2 (correctness, security, polish)

Builds on pass 1. **Restart the backend** after updating: on first start it adds two columns
(`order_items.unit_cost`, `day_closings.food_cost`) to an existing database automatically.

## Backend
- **Day close:** a day with only cancelled orders now closes (and archives them). Closing date uses
  `APP_TIMEZONE` (default Asia/Manila) instead of the server's `CURDATE()`.
  Closing more than once per date is still allowed on purpose (two shifts in one day).
- **Cost snapshot:** each order line stores the dish's recipe cost at order time. Changing an
  ingredient price no longer rewrites past profit. New `foodCost` and `grossProfit` on the sales summary.
  *Net profit is unchanged (sales - expenses)*, so ingredient purchases logged as expenses are not double counted.
- **Closed-day drill-down:** `GET /api/sales/closings/:id` (orders, items, expenses).
- **Ingredients:** `DELETE /api/costs/ingredients/:id` deactivates (never deletes); re-adding the same name reactivates it.
- **Ticket age from the server clock:** `ageSeconds` on `GET /orders`, so a wrong phone clock can't fake "late".
- **Schema parity:** `db.js` now builds tables from `schema.sql`, so a fresh install has the same foreign keys
  as a manual phpMyAdmin import.
- **Security:** weak/default `JWT_SECRET` warns in dev and refuses to start with `NODE_ENV=production`;
  `CORS_ORIGINS` allow-list (empty = allow all); login is limited to 8 failed attempts / 15 min per IP + email (429).
- **Tests:** `cd backend && npm install && npm test` (22 tests, no MySQL needed): role matrix, illegal
  transitions, pay rules, race 409s, close-day cases, timezone date, rate limiter, schema parsing.

## Flutter
- Service: Active / To pay / Done / All filters with counts; quick-amount buttons (Exact, ₱500, ₱1,000)
  and an on-screen receipt after payment; shared empty states (service, kitchen, menu).
- Kitchen: late highlight uses server age (`ageMinutes`); local variable renamed `isLate`.
- Owner: Sales shows food cost and gross profit; tap a closed day to see its orders and expenses;
  Costs can remove an ingredient.
- New tests for ticket age and the sales models.

## Not verified
Dart/Flutter were not available, so the Flutter changes are **not compiled**. Run
`flutter pub get && flutter analyze && flutter test`. Backend logic is covered by `npm test`, but nothing
was run against a real MySQL server, so try a fresh-database start once.

## Still open
- Ready alert reaches only the waiter who took the order (others get a one-time snackbar).
- Per-device receipt printing / sharing, and an owner view of per-dish units sold.
