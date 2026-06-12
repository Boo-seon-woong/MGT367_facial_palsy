// 백엔드 이진 선별(EfficientNet-B0) 응답 모델.
// 모델 미배포 시 백엔드는 available=false 와 누락 항목(missing)을 반환한다.

double _toDouble(Object? value, {double fallback = 0.0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

class ScreeningResult {
  const ScreeningResult({
    required this.available,
    required this.isStub,
    required this.label,
    required this.labelKo,
    required this.probPatient,
    required this.probNormal,
    required this.confidence,
    required this.threshold,
    required this.modelVersion,
    required this.advice,
    required this.disclaimer,
    required this.message,
    required this.missing,
    required this.id,
    required this.createdAtMs,
  });

  final bool available;
  final bool isStub;
  final String? label; // 'patient' | 'normal' | null
  final String? labelKo;
  final double probPatient;
  final double probNormal;
  final double confidence;
  final double threshold;
  final String modelVersion;
  final String advice;
  final String disclaimer;
  final String? message; // 미배포 안내 메시지
  final List<String> missing; // 누락된 의존성/모델
  final String? id; // 저장된 경우
  final int? createdAtMs;

  bool get isPatient => label == 'patient';

  factory ScreeningResult.fromJson(Map<String, dynamic> json) {
    final missingRaw = json['missing'];
    return ScreeningResult(
      available: json['available'] == true,
      isStub: json['is_stub'] == true,
      label: json['label'] as String?,
      labelKo: json['label_ko'] as String?,
      probPatient: _toDouble(json['prob_patient']),
      probNormal: _toDouble(json['prob_normal']),
      confidence: _toDouble(json['confidence']),
      threshold: _toDouble(json['threshold'], fallback: 0.5),
      modelVersion: (json['model_version'] as String?) ?? 'unknown',
      advice: (json['advice'] as String?) ?? '',
      disclaimer: (json['disclaimer'] as String?) ?? '',
      message: json['message'] as String?,
      missing: missingRaw is List
          ? missingRaw.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
      id: json['id'] as String?,
      createdAtMs: json['created_at_ms'] is num
          ? (json['created_at_ms'] as num).toInt()
          : null,
    );
  }
}
