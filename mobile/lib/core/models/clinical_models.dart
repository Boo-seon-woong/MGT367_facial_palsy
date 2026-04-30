// 임상 평가/트리아지 결과 모델. 백엔드 clinical/triage 응답과 호환.

class HouseBrackmannGrade {
  const HouseBrackmannGrade({
    required this.grade,
    required this.label,
    required this.description,
  });

  final int grade;
  final String label;
  final String description;
}

const List<HouseBrackmannGrade> houseBrackmannGrades = <HouseBrackmannGrade>[
  HouseBrackmannGrade(
    grade: 1,
    label: 'Grade I (정상)',
    description: '정상 안면 기능. 좌우 대칭이며 모든 운동이 자연스럽고 동기운동 없음.',
  ),
  HouseBrackmannGrade(
    grade: 2,
    label: 'Grade II (경도)',
    description:
        '주의 깊게 봐야 알 수 있는 경미한 약화. 휴지기 정상 대칭. 모든 표정 가능. 약간의 동기운동 가능.',
  ),
  HouseBrackmannGrade(
    grade: 3,
    label: 'Grade III (중등도)',
    description:
        '명백하지만 흉한 정도는 아닌 약화. 노력하면 눈을 완전히 감을 수 있음. 동기운동/연합운동 관찰됨.',
  ),
  HouseBrackmannGrade(
    grade: 4,
    label: 'Grade IV (중증)',
    description: '명백하고 비대칭적인 약화. 눈을 완전히 감지 못함. 이마 운동 거의 없음.',
  ),
  HouseBrackmannGrade(
    grade: 5,
    label: 'Grade V (고도)',
    description: '거의 인지하기 어려운 미세한 운동만 관찰됨. 휴지기 비대칭 뚜렷.',
  ),
  HouseBrackmannGrade(
    grade: 6,
    label: 'Grade VI (완전마비)',
    description: '운동이 전혀 관찰되지 않는 완전 마비.',
  ),
];

HouseBrackmannGrade hbGradeFor(int grade) {
  for (final g in houseBrackmannGrades) {
    if (g.grade == grade) return g;
  }
  return houseBrackmannGrades.last;
}

class RedFlagDetail {
  const RedFlagDetail({
    required this.code,
    required this.label,
    required this.severity,
    required this.explanation,
    required this.action,
  });

  final String code;
  final String label;
  final String severity; // 'critical' | 'high' | 'medium' | 'time_sensitive'
  final String explanation;
  final String action;

  factory RedFlagDetail.fromJson(Map<String, dynamic> json) {
    return RedFlagDetail(
      code: json['code']?.toString() ?? '',
      label: json['label']?.toString() ?? json['code']?.toString() ?? '',
      severity: json['severity']?.toString() ?? 'medium',
      explanation: json['explanation']?.toString() ?? '',
      action: json['action']?.toString() ?? 'monitor',
    );
  }
}

class ClinicalAssessment {
  const ClinicalAssessment({
    required this.id,
    required this.createdAtMs,
    required this.restingSymmetryScore,
    required this.voluntaryMovementScore,
    required this.synkinesisScore,
    required this.compositeScore,
    required this.hbGrade,
    required this.foreheadMovementScore,
    required this.foreheadSpared,
    required this.affectedSide,
    required this.redFlags,
    required this.recommendation,
    required this.recommendationLabel,
  });

  final String id;
  final int createdAtMs;
  final double restingSymmetryScore; // 0..20
  final double voluntaryMovementScore; // 20..100
  final double synkinesisScore; // 0..15
  final double compositeScore; // 0..100
  final int hbGrade; // 1..6
  final double foreheadMovementScore; // 0..1
  final bool foreheadSpared;
  final String affectedSide; // 'left' | 'right' | 'bilateral' | 'none'
  final List<RedFlagDetail> redFlags;
  final String recommendation;
  final String recommendationLabel;

  factory ClinicalAssessment.fromJson(Map<String, dynamic> json) {
    final rawFlags = json['red_flag_details'];
    final flags = <RedFlagDetail>[];
    if (rawFlags is List) {
      for (final item in rawFlags) {
        if (item is Map) {
          flags.add(RedFlagDetail.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return ClinicalAssessment(
      id: json['id']?.toString() ?? '',
      createdAtMs: _asInt(json['created_at_ms']),
      restingSymmetryScore: _asDouble(json['resting_symmetry_score']),
      voluntaryMovementScore: _asDouble(json['voluntary_movement_score']),
      synkinesisScore: _asDouble(json['synkinesis_score']),
      compositeScore: _asDouble(json['composite_score']),
      hbGrade: _asInt(json['hb_grade']),
      foreheadMovementScore: _asDouble(json['forehead_movement_score']),
      foreheadSpared: json['forehead_spared'] == true,
      affectedSide: json['affected_side']?.toString() ?? 'none',
      redFlags: flags,
      recommendation: json['recommendation']?.toString() ?? 'monitor',
      recommendationLabel: json['recommendation_label']?.toString() ?? '',
    );
  }
}

class TriageEvaluation {
  const TriageEvaluation({
    required this.onsetAt,
    required this.hoursSinceOnset,
    required this.within72h,
    required this.flags,
    required this.redFlags,
    required this.recommendation,
    required this.recommendationLabel,
  });

  final String? onsetAt;
  final double? hoursSinceOnset;
  final bool within72h;
  final Map<String, bool> flags;
  final List<RedFlagDetail> redFlags;
  final String recommendation;
  final String recommendationLabel;

  factory TriageEvaluation.fromJson(Map<String, dynamic> json) {
    final rawFlags = json['flags'];
    final flagsMap = <String, bool>{};
    if (rawFlags is Map) {
      for (final entry in rawFlags.entries) {
        flagsMap[entry.key.toString()] = entry.value == true;
      }
    }
    final rawDetails = json['red_flag_details'];
    final details = <RedFlagDetail>[];
    if (rawDetails is List) {
      for (final item in rawDetails) {
        if (item is Map) {
          details.add(RedFlagDetail.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return TriageEvaluation(
      onsetAt: json['onset_at']?.toString(),
      hoursSinceOnset:
          json['hours_since_onset'] == null ? null : _asDouble(json['hours_since_onset']),
      within72h: json['within_72h'] == true,
      flags: flagsMap,
      redFlags: details,
      recommendation: json['recommendation']?.toString() ?? 'monitor',
      recommendationLabel: json['recommendation_label']?.toString() ?? '',
    );
  }
}

int _asInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

double _asDouble(dynamic v) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? 0.0;
  return 0.0;
}
