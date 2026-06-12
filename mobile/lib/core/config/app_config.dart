import 'package:flutter/foundation.dart';

class AppConfig {
  static const String _serverBaseUrl = 'http://103.125.219.36:3000';
  static const String _serverMode =
      String.fromEnvironment('SERVER_MODE', defaultValue: 'off');

  static bool get serverModeEnabled {
    switch (_serverMode.toLowerCase()) {
      case 'on':
      case 'true':
      case '1':
        return true;
      default:
        return false;
    }
  }

  static bool get authEnabled => serverModeEnabled;

  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (override.isNotEmpty) {
      return override;
    }

    if (kIsWeb) {
      return 'http://127.0.0.1:3000';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return _serverBaseUrl;
      default:
        return 'http://127.0.0.1:3000';
    }
  }

  static List<String> get fallbackBaseUrls {
    if (kIsWeb) {
      return const <String>[];
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return const <String>[
          'http://127.0.0.1:3000', // Physical device with adb reverse.
          'http://10.0.2.2:3000', // Android emulator -> host machine.
        ];
      default:
        return const <String>[];
    }
  }
}
