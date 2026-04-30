import 'dart:convert';

import 'package:http/http.dart' as http;

class BackendClient {
  BackendClient({required this.baseUrl});

  final String baseUrl;
  String? _jwt;

  void setToken(String? token) {
    _jwt = token;
  }

  Future<Map<String, dynamic>?> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    return _post('/auth/register', <String, dynamic>{
      'email': email,
      'password': password,
      'display_name': displayName,
    });
  }

  Future<Map<String, dynamic>?> login({
    required String email,
    required String password,
  }) async {
    return _post('/auth/login', <String, dynamic>{
      'email': email,
      'password': password,
    });
  }

  Future<Map<String, dynamic>?> verifyEmail({
    required String email,
    required String code,
  }) async {
    return _post('/auth/verify-email', <String, dynamic>{
      'email': email,
      'code': code,
    });
  }

  Future<Map<String, dynamic>?> resendVerification({required String email}) async {
    return _post('/auth/resend-verification', <String, dynamic>{
      'email': email,
    });
  }

  Future<Map<String, dynamic>?> fetchMe() async {
    return _get('/auth/me');
  }

  Future<String?> startSession({String? deviceId}) async {
    final json = await _post('/session/start', <String, dynamic>{
      'device_id': deviceId ?? 'flutter-proto',
    });
    return json == null ? null : json['session_id'] as String?;
  }

  Future<bool> submitResult(Map<String, dynamic> payload) async {
    final json = await _post('/session/result', payload);
    return json != null;
  }

  Future<Map<String, dynamic>?> submitSelfAssessment({
    required List<Map<String, dynamic>> answers,
    String? notes,
    int? timestamp,
  }) async {
    return _post('/self-record', <String, dynamic>{
      'answers': answers,
      'notes': notes,
      'timestamp': timestamp ?? DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<Map<String, dynamic>?> fetchRecordOverview({int days = 30}) async {
    return _get('/records/overview?days=$days');
  }

  Future<Map<String, dynamic>?> fetchProgress({int days = 30}) async {
    return _get('/progress?days=$days');
  }

  Future<Map<String, dynamic>?> fetchClinicalProtocol() async {
    return _get('/clinical/protocol');
  }

  Future<Map<String, dynamic>?> submitClinicalAssessment(
    Map<String, dynamic> payload,
  ) async {
    return _post('/clinical/assessment', payload);
  }

  Future<Map<String, dynamic>?> fetchClinicalLatest() async {
    return _get('/clinical/assessment/latest');
  }

  Future<Map<String, dynamic>?> fetchClinicalHistory({int limit = 30}) async {
    return _get('/clinical/assessment?limit=$limit');
  }

  Future<Map<String, dynamic>?> previewTriage(Map<String, dynamic> payload) async {
    return _post('/triage/preview', payload);
  }

  Future<Map<String, dynamic>?> submitTriageIntake(
    Map<String, dynamic> payload,
  ) async {
    return _post('/triage/intake', payload);
  }

  Future<Map<String, dynamic>?> _get(String path) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl$path'),
        headers: _headers,
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode ~/ 100 != 2) {
        return null;
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> _post(
    String path,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$path'),
        headers: _headers,
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode ~/ 100 != 2) {
        return null;
      }
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_jwt != null && _jwt!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_jwt';
    }
    return headers;
  }
}
