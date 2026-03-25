import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/app_models.dart';

class LocalStore {
  static const String _keyToken = 'auth_token';
  static const String _keyUser = 'auth_user';
  static const String _keyDiagnosisRecords = 'diagnosis_records';
  static const String _keySelfRecords = 'self_records';

  Future<void> saveAuth({required String token, required UserProfile user}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToken, token);
    await prefs.setString(_keyUser, jsonEncode(user.toJson()));
  }

  Future<(String?, UserProfile?)> loadAuth() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_keyToken);
    final rawUser = prefs.getString(_keyUser);

    if (rawUser == null) {
      return (token, null);
    }

    try {
      final map = jsonDecode(rawUser) as Map<String, dynamic>;
      return (token, UserProfile.fromJson(map));
    } catch (_) {
      return (token, null);
    }
  }

  Future<void> clearAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUser);
  }

  Future<List<DiagnosisRecord>> loadDiagnosisRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyDiagnosisRecords);
    if (raw == null) {
      return <DiagnosisRecord>[];
    }

    try {
      return decodeJsonList(raw)
          .map(DiagnosisRecord.fromJson)
          .toList(growable: false);
    } catch (_) {
      return <DiagnosisRecord>[];
    }
  }

  Future<void> saveDiagnosisRecords(List<DiagnosisRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final serialized = encodeJsonList(
      records.map((record) => record.toJson()).toList(growable: false),
    );
    await prefs.setString(_keyDiagnosisRecords, serialized);
  }

  Future<List<SelfAssessmentRecord>> loadSelfRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keySelfRecords);
    if (raw == null) {
      return <SelfAssessmentRecord>[];
    }

    try {
      return decodeJsonList(raw)
          .map(SelfAssessmentRecord.fromJson)
          .toList(growable: false);
    } catch (_) {
      return <SelfAssessmentRecord>[];
    }
  }

  Future<void> saveSelfRecords(List<SelfAssessmentRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final serialized = encodeJsonList(
      records.map((record) => record.toJson()).toList(growable: false),
    );
    await prefs.setString(_keySelfRecords, serialized);
  }
}
