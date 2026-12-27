import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

/// Where the MesaTrack Node.js API lives.
///
/// - Chrome / Edge / Windows desktop: http://localhost:3000   (automatic)
/// - Android emulator:                http://10.0.2.2:3000    (automatic)
/// - Real phone (same Wi-Fi as PC):   set [phoneUrl] below to
///   `http://<your PC's IPv4>:3000` (find it with `ipconfig`) and set
///   [usePhoneUrl] to true.
class AppConfig {
  AppConfig._();

  static const bool usePhoneUrl = false;
  static const String phoneUrl = 'http://192.168.1.10:3000';

  static String get baseUrl {
    if (usePhoneUrl) return phoneUrl;
    if (kIsWeb) return 'http://localhost:3000';
    return defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://localhost:3000';
  }
}
