# MesaTrack – Part 1: how to run

You already imported the MySQL database. Good. **You do NOT need to edit the .env file**:
`backend/.env` is already filled with XAMPP's defaults (user `root`, no password,
database `mesatrack`). Only change it if you set a MySQL password in XAMPP.

## 1. Start the backend
1. XAMPP Control Panel: MySQL must show **Running**.
2. Open a terminal in the `backend` folder and run:
   ```
   npm install
   npm start
   ```
   You should see: `MesaTrack API running on http://localhost:3000`
3. Check http://localhost:3000/api/health in a browser -> `{"ok":true}`

## 2. Run the Flutter app
```
flutter pub get
flutter run
```
- Android emulator: works as is (`lib/app/config.dart` uses 10.0.2.2).
- Real phone: set `baseUrl` in `lib/app/config.dart` to `http://<your PC IPv4>:3000`
  (run `ipconfig`), same Wi-Fi, and allow Node through Windows Firewall.

## Already done for you in this project
- pubspec.yaml: added http, provider, shared_preferences
- AndroidManifest.xml: internet permission + http allowed
- Removed the default test/widget_test.dart (it referenced the old demo app)
