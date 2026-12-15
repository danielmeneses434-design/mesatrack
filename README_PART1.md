# MesaTrack – Part 1 (MySQL + Node.js version): login and role routing

Flutter app  ->  Node.js API (Express)  ->  MySQL (XAMPP)

## A. Database (XAMPP)
1. Open the XAMPP Control Panel and **Start** Apache and MySQL.
2. Go to http://localhost/phpmyadmin -> **Import** -> choose `backend/schema.sql` -> Go.
   (This creates the `mesatrack` database and the `users` table.)

## B. Backend (Node.js)
1. Extract the zip somewhere. Open a terminal in the `backend` folder.
2. Copy `.env.example` to `.env` (XAMPP defaults already match: user `root`, empty password).
   Change `JWT_SECRET` to any long random text.
3. Run:
   ```
   npm install
   npm start
   ```
4. Check http://localhost:3000/api/health -> `{"ok":true}`.

## C. Flutter app
1. Copy the `lib/` folder from this zip into your Flutter project (overwrite `lib/main.dart`).
2. If you added Firebase earlier, delete `lib/firebase_options.dart` and, optionally,
   run `flutter pub remove firebase_core firebase_auth cloud_firestore`.
3. Run: `flutter pub add http provider shared_preferences`
4. Open `lib/app/config.dart` and set `baseUrl`:
   - Android emulator: `http://10.0.2.2:3000` (default)
   - Real phone on the same Wi-Fi: `http://<PC IPv4>:3000` (find with `ipconfig`)
     and allow Node (port 3000) through Windows Firewall if asked.
5. Android only: in `android/app/src/main/AndroidManifest.xml`, make sure you have
   `<uses-permission android:name="android.permission.INTERNET"/>` above `<application>`
   and add `android:usesCleartextTraffic="true"` inside the `<application ...>` tag
   (needed because the local API uses http, not https).
6. `flutter run`

## Test it
1. Tap "Create owner account" -> you land on the Owner screen.
2. Sign out, log in again. Close and reopen the app: you stay logged in.
3. Owner sign-up only works once (the API refuses a second owner). Staff accounts come in Part 2.

## Roadmap
1. Login + roles (this part)
2. Owner: staff accounts, menu, prices, sold-out
3. Service: table orders with notes, cancel while Placed
4. Kitchen: live order board (auto-refresh every 3 s), Preparing / Ready, Ready alert to the waiter
5. Billing: totals, change, payment recording
6. Ingredient costs, cost and profit per dish
7. Daily sales summary, expenses, day closing and archive
8. Polish and test checklist
