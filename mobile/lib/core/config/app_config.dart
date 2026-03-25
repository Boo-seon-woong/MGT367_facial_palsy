import 'package:flutter/foundation.dart';

class AppConfig {
  static const String _serverBaseUrl = 'http://103.125.219.36:3000';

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
}
