# MesaTrack – Part 2: staff accounts, menu, prices, sold-out

## What's new
- Owner screen has two tabs: **Menu** (add / edit / remove dishes, price, category, sold-out switch)
  and **Staff** (create service/kitchen accounts, disable, reset password).
- Kitchen screen: switch a dish to **sold out** (full order board comes in Part 4).
- Fix: `role_scaffold.dart` now imports `app_user.dart` (the `UserRole.label` error).
- `config.dart` picks the right API address automatically (Chrome/Windows = localhost, Android emulator = 10.0.2.2).

## Update steps
1. **Database:** phpMyAdmin -> Import -> `backend/schema.sql` again (safe: it only adds the new `menu_items` table).
2. **Backend:** copy the new `backend/` files over yours (keep your `.env`), then in `backend/`:
   ```
   npm install
   npm start
   ```
3. **Flutter:** copy this zip's `lib/` over your project's `lib/` (no new packages needed). Then `flutter run -d chrome`.

## Test it
1. Log in as owner -> Staff tab -> add a waiter and a cook.
2. Menu tab -> add a few dishes. Flip a sold-out switch; edit a price; remove a dish.
3. Sign out, log in as the cook -> flip sold-out. Log in as the waiter -> sees the Part 1 placeholder (orders come in Part 3).
4. Waiter/kitchen calling owner-only routes gets 403 (enforced on the server).

## Next (Part 3): Service - table orders with notes, cancel while Placed.
