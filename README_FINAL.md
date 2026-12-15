# MesaTrack – Complete Core System (Parts 1–8, MySQL + Node.js + Flutter)

## Fixes & Final Features Included
1. **Server Error Fix (`db.js` + `schema.sql`):**
   - Backend now automatically creates/migrates missing tables (`expenses`, `day_closings`, `ingredients`, `dish_ingredients`, `payments`) and missing columns (`ready_notified`, `day_closing_id`) on startup so `Menu`, `Costs`, `Orders`, and `Sales` never crash with `Server error.`.
2. **Flutter Compile Fixes Locked In:**
   - `lib/app/config.dart` imports `kIsWeb`, `defaultTargetPlatform`, and `TargetPlatform`.
   - `lib/services/menu_store.dart` supports optional `{bool silent = false}` on `load()`.
3. **Part 7 – Daily Sales Summary, Expenses & Day Closing Archive (`Sales` tab):**
   - Track daily gross sales, payment method breakdown (`Cash`, `GCash`, `Card`), operating expenses, and net profit.
   - Close and archive completed days (`POST /api/sales/close-day`) once all open orders are settled.
4. **Part 8 – End-to-End Group Polish Checklist:**
   - Verify Owner (`Menu`, `Staff`, `Costs`, `Sales`), Service (`New order`, `Cancel while Placed`, `Ready alert`, `Mark Served`, `Pay Bill`), and Kitchen (`Order Board` 3s auto-refresh, `Preparing`/`Ready`, `Sold Out`).

## Update Steps
1. **MySQL (XAMPP):** Ensure **MySQL** is running in XAMPP Control Panel. (Optional: re-import `backend/schema.sql` in `http://localhost/phpmyadmin`.)
2. **Backend:** Copy `backend/` files over your backend folder (keep your `.env`), then restart the server:
   ```powershell
   cd backend
   npm install
   npm start
   ```
3. **Flutter:** Copy `lib/` files over your Flutter project's `lib/` folder, then run:
   ```powershell
   flutter run -d chrome
   ```
