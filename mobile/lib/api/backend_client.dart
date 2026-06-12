import 'dart:convert';

import 'package:http/http.dart' as http;

class BackendClient {
  BackendClient({
    required String baseUrl,
    List<String> fallbackBaseUrls = const <String>[],
  })  : baseUrl = _normalizeBaseUrl(baseUrl),
        _candidateBaseUrls = _uniqueBaseUrls(
          <String>[baseUrl, ...fallbackBaseUrls],
        );

  final String baseUrl;
  final List<String> _candidateBaseUrls;
  String? _jwt;
  String? _activeBaseUrl;

  static String _normalizeBaseUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static List<String> _uniqueBaseUrls(List<String> values) {
    final urls = <String>[];
    final seen = <String>{};
    for (final value in values) {
      final normalized = _normalizeBaseUrl(value);
      if (normalized.isEmpty || seen.contains(normalized)) {
        continue;
      }
      urls.add(normalized);
      seen.add(normalized);
    }
    return urls;
  }

  Iterable<String> get _orderedBaseUrls sync* {
    if (_activeBaseUrl != null && _candidateBaseUrls.contains(_activeBaseUrl)) {
      yield _activeBaseUrl!;
    }
    for (final candidate in _candidateBaseUrls) {
      if (candidate != _activeBaseUrl) {
        yield candidate;
      }
    }
  }

  Duration _attemptTimeout(Duration timeout) {
    if (_candidateBaseUrls.length <= 1 || timeout.inSeconds <= 8) {
      return timeout;
    }
    return const Duration(seconds: 8);
  }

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

  Future<Map<String, dynamic>?> resendVerification(
      {required String email}) async {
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

  Future<Map<String, dynamic>?> previewTriage(
      Map<String, dynamic> payload) async {
    return _post('/triage/preview', payload);
  }

  Future<Map<String, dynamic>?> submitTriageIntake(
    Map<String, dynamic> payload,
  ) async {
    return _post('/triage/intake', payload);
  }

  Future<Map<String, dynamic>?> fetchScreeningStatus() async {
    return _get('/screening/status');
  }

  // 비로그인: 분류만(저장 X). 모델 추론 + 콜드스타트를 고려해 timeout 을 늘림.
  Future<Map<String, dynamic>?> analyzeScreening({
    required String imageBase64,
    String? notes,
  }) async {
    return _post(
      '/screening/analyze',
      <String, dynamic>{'image': imageBase64, 'notes': notes},
      timeout: const Duration(seconds: 40),
    );
  }

  // 로그인: 분류 + 결과 저장.
  Future<Map<String, dynamic>?> submitScreening({
    required String imageBase64,
    String? notes,
  }) async {
    return _post(
      '/screening/intake',
      <String, dynamic>{'image': imageBase64, 'notes': notes},
      timeout: const Duration(seconds: 40),
    );
  }

  Future<Map<String, dynamic>?> fetchScreeningHistory({int limit = 30}) async {
    return _get('/screening/history?limit=$limit');
  }

  Future<Map<String, dynamic>?> _get(
    String path, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final perAttemptTimeout = _attemptTimeout(timeout);
    for (final candidate in _orderedBaseUrls) {
      try {
        final response = await http
            .get(
              Uri.parse('$candidate$path'),
              headers: _headers,
            )
            .timeout(perAttemptTimeout);
        if (response.statusCode ~/ 100 != 2) {
          continue;
        }
        _activeBaseUrl = candidate;
        return jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<Map<String, dynamic>?> _post(
    String path,
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final perAttemptTimeout = _attemptTimeout(timeout);
    for (final candidate in _orderedBaseUrls) {
      try {
        final response = await http
            .post(
              Uri.parse('$candidate$path'),
              headers: _headers,
              body: jsonEncode(payload),
            )
            .timeout(perAttemptTimeout);
        if (response.statusCode ~/ 100 != 2) {
          continue;
        }
        _activeBaseUrl = candidate;
        return jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (_jwt != null && _jwt!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_jwt';
    }
    return headers;
  }
}
