import 'dart:io';

import 'package:flutter/services.dart';

class LocalScreeningModel {
  LocalScreeningModel({
    MethodChannel channel =
        const MethodChannel('face_rehab_mobile/screening_model'),
  }) : _channel = channel;

  final MethodChannel _channel;

  bool get isSupported => Platform.isAndroid;

  Future<Map<String, dynamic>?> analyze(Uint8List jpegBytes) async {
    if (!isSupported) {
      return null;
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'analyze',
        <String, dynamic>{'image': jpegBytes},
      );
      return result == null ? null : Map<String, dynamic>.from(result);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
