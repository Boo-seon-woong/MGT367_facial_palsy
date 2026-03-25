import 'dart:convert';

import 'vision_models.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    this.displayName,
    required this.emailVerified,
  });

  final String id;
  final String email;
  final String? displayName;
  final bool emailVerified;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      displayName: json['display_name']?.toString(),
      emailVerified: (json['email_verified'] == true),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'display_name': displayName,
      'email_verified': emailVerified,
    };
  }
}

class ChecklistOption {
  const ChecklistOption({required this.label, required this.score});

  final String label;
  final int score;
}

class ChecklistQuestion {
  const ChecklistQuestion({
    required this.id,
    required this.title,
    required this.description,
    required this.options,
  });

  final String id;
  final String title;
  final String description;
  final List<ChecklistOption> options;
}

class SelfAssessmentRecord {
  const SelfAssessmentRecord({
    required this.id,
    required this.createdAtMs,
    required this.totalScore,
    required this.severityLabel,
    required this.answers,
    this.notes,
  });

  final String id;
  final int createdAtMs;
  final int totalScore;
  final String severityLabel;
  final Map<String, int> answers;
  final String? notes;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'created_at_ms': createdAtMs,
      'total_score': totalScore,
      'severity_label': severityLabel,
      'answers': answers,
      'notes': notes,
    };
  }

  factory SelfAssessmentRecord.fromJson(Map<String, dynamic> json) {
    final dynamic rawAnswers = json['answers'];
    final answers = <String, int>{};
    if (rawAnswers is Map<String, dynamic>) {
      for (final entry in rawAnswers.entries) {
        answers[entry.key] = (entry.value as num?)?.toInt() ?? 0;
      }
    }

    return SelfAssessmentRecord(
      id: json['id']?.toString() ?? '',
      createdAtMs: _asInt(json['created_at_ms']),
      totalScore: _asInt(json['total_score']),
      severityLabel: json['severity_label']?.toString() ?? 'Unknown',
      answers: answers,
      notes: json['notes']?.toString(),
    );
  }
}

class DiagnosisRecord {
  const DiagnosisRecord({
    required this.id,
    required this.createdAtMs,
    required this.exercise,
    required this.avgScore,
    required this.avgSymmetry,
    required this.sampleCount,
    this.stageScores = const <DiagnosisStageScore>[],
  });

  final String id;
  final int createdAtMs;
  final ExerciseType exercise;
  final double avgScore;
  final double avgSymmetry;
  final int sampleCount;
  final List<DiagnosisStageScore> stageScores;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'created_at_ms': createdAtMs,
      'exercise': exercise.apiName,
      'avg_score': avgScore,
      'avg_symmetry': avgSymmetry,
      'sample_count': sampleCount,
      'stage_scores': stageScores.map((stage) => stage.toJson()).toList(growable: false),
    };
  }

  factory DiagnosisRecord.fromJson(Map<String, dynamic> json) {
    final rawStages = json['stage_scores'];
    return DiagnosisRecord(
      id: json['id']?.toString() ?? '',
      createdAtMs: _asInt(json['created_at_ms']),
      exercise: _exerciseFromName(json['exercise']?.toString() ?? 'neutral'),
      avgScore: _asDouble(json['avg_score']),
      avgSymmetry: _asDouble(json['avg_symmetry']),
      sampleCount: _asInt(json['sample_count']),
      stageScores: rawStages is List
          ? rawStages
              .whereType<Map>()
              .map((item) => DiagnosisStageScore.fromJson(Map<String, dynamic>.from(item)))
              .toList(growable: false)
          : const <DiagnosisStageScore>[],
    );
  }
}

class DiagnosisStageScore {
  const DiagnosisStageScore({
    required this.id,
    required this.label,
    required this.avgScore,
    required this.avgSymmetry,
    required this.sampleCount,
  });

  final String id;
  final String label;
  final double avgScore;
  final double avgSymmetry;
  final int sampleCount;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'label': label,
      'avg_score': avgScore,
      'avg_symmetry': avgSymmetry,
      'sample_count': sampleCount,
    };
  }

  factory DiagnosisStageScore.fromJson(Map<String, dynamic> json) {
    return DiagnosisStageScore(
      id: json['id']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      avgScore: _asDouble(json['avg_score']),
      avgSymmetry: _asDouble(json['avg_symmetry']),
      sampleCount: _asInt(json['sample_count']),
    );
  }
}

class TrendPoint {
  const TrendPoint({
    required this.dateKey,
    required this.diagnosisScore,
    required this.selfCareScore,
  });

  final String dateKey;
  final double diagnosisScore;
  final double selfCareScore;
}

ExerciseType _exerciseFromName(String value) {
  switch (value) {
    case 'smile':
      return ExerciseType.smile;
    case 'eye_close':
      return ExerciseType.eyeClose;
    case 'eyebrow_raise':
      return ExerciseType.eyebrowRaise;
    case 'cheek_puff':
      return ExerciseType.cheekPuff;
    default:
      return ExerciseType.neutral;
  }
}

String encodeJsonList(List<Map<String, dynamic>> items) => jsonEncode(items);

List<Map<String, dynamic>> decodeJsonList(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    return <Map<String, dynamic>>[];
  }

  return decoded
      .whereType<Map>()
      .map((entry) => Map<String, dynamic>.from(entry))
      .toList(growable: false);
}

int _asInt(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

double _asDouble(dynamic value) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value) ?? 0.0;
  }
  return 0.0;
}
