import '../../api/backend_client.dart';
import '../../core/models/app_models.dart';
import '../../core/models/vision_models.dart';
import '../../data/local/local_store.dart';

class RecordsCoordinator {
  RecordsCoordinator({
    required BackendClient backendClient,
    required LocalStore localStore,
    required List<ChecklistQuestion> checklist,
    required void Function() onChanged,
  })  : _backendClient = backendClient,
        _localStore = localStore,
        _checklist = checklist,
        _onChanged = onChanged;

  final BackendClient _backendClient;
  final LocalStore _localStore;
  final List<ChecklistQuestion> _checklist;
  final void Function() _onChanged;

  final List<DiagnosisRecord> diagnosisRecords = <DiagnosisRecord>[];
  final List<SelfAssessmentRecord> selfRecords = <SelfAssessmentRecord>[];
  final Map<String, int> checklistAnswers = <String, int>{};
  String selfRecordMessage = '';

  List<ChecklistQuestion> get checklist => _checklist;

  List<TrendPoint> get trendPoints {
    final map = <String, _TrendAggregate>{};

    for (final record in diagnosisRecords) {
      final dayKey = _dayKey(record.createdAtMs);
      final current = map.putIfAbsent(dayKey, _TrendAggregate.new);
      current.diagnosisScores.add(record.avgScore);
    }

    for (final record in selfRecords) {
      final dayKey = _dayKey(record.createdAtMs);
      final current = map.putIfAbsent(dayKey, _TrendAggregate.new);
      // FaCE Scale 자가보고: 8 문항 × 0..3 = 24 max. 점수 낮을수록 양호 → 반전.
      final normalized = (1.0 - (record.totalScore / 24.0)).clamp(0.0, 1.0).toDouble();
      current.selfScores.add(normalized);
    }

    final keys = map.keys.toList()..sort();
    return keys.map((key) {
      final aggregate = map[key]!;
      return TrendPoint(
        dateKey: key,
        diagnosisScore: aggregate.avgDiagnosis,
        selfCareScore: aggregate.avgSelfScore,
      );
    }).toList(growable: false);
  }

  Future<void> initialize() async {
    diagnosisRecords
      ..clear()
      ..addAll(await _localStore.loadDiagnosisRecords());

    selfRecords
      ..clear()
      ..addAll(await _localStore.loadSelfRecords());

    _onChanged();
  }

  Future<void> saveDiagnosisSummary(
    List<PipelineOutput> outputs,
    List<DiagnosisStageCapture> stages,
  ) async {
    if (outputs.isEmpty) {
      return;
    }

    final totalScore = outputs.fold<double>(0.0, (sum, item) => sum + item.feedback.correctness);
    final totalSymmetry = outputs.fold<double>(0.0, (sum, item) => sum + item.feedback.symmetry);
    final latest = outputs.last;
    final stageScores = stages
        .where((stage) => stage.outputs.isNotEmpty)
        .map((stage) {
          final stageTotalScore = stage.outputs.fold<double>(
            0.0,
            (sum, item) => sum + item.feedback.correctness,
          );
          final stageTotalSymmetry = stage.outputs.fold<double>(
            0.0,
            (sum, item) => sum + item.feedback.symmetry,
          );
          return DiagnosisStageScore(
            id: stage.id,
            label: stage.label,
            avgScore: stageTotalScore / stage.outputs.length,
            avgSymmetry: stageTotalSymmetry / stage.outputs.length,
            sampleCount: stage.outputs.length,
          );
        })
        .toList(growable: false);

    final record = DiagnosisRecord(
      id: 'diag-${DateTime.now().millisecondsSinceEpoch}',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      exercise: latest.classification.exercise,
      avgScore: totalScore / outputs.length,
      avgSymmetry: totalSymmetry / outputs.length,
      sampleCount: outputs.length,
      stageScores: stageScores,
    );

    diagnosisRecords.insert(0, record);
    await _localStore.saveDiagnosisRecords(diagnosisRecords);
    _onChanged();
  }

  Future<void> updateChecklistAnswer(String questionId, int score) async {
    checklistAnswers[questionId] = score;
    _onChanged();
  }

  Future<void> submitSelfRecord({required bool canSyncRemote, String? notes}) async {
    if (checklistAnswers.length < checklist.length) {
      selfRecordMessage = '모든 체크리스트 항목에 응답해주세요.';
      _onChanged();
      return;
    }

    final totalScore = checklistAnswers.values.fold<int>(0, (sum, item) => sum + item);
    final severity = _severityLabel(totalScore);
    final record = SelfAssessmentRecord(
      id: 'self-${DateTime.now().millisecondsSinceEpoch}',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      totalScore: totalScore,
      severityLabel: severity,
      answers: Map<String, int>.from(checklistAnswers),
      notes: notes,
    );

    selfRecords.insert(0, record);
    await _localStore.saveSelfRecords(selfRecords);

    if (canSyncRemote) {
      await _backendClient.submitSelfAssessment(
        answers: record.answers.entries
            .map((entry) => <String, dynamic>{
                  'question_id': entry.key,
                  'score': entry.value,
                })
            .toList(growable: false),
        notes: notes,
        timestamp: record.createdAtMs,
      );
    }

    selfRecordMessage = '자가기록이 저장되었습니다. 현재 단계: $severity';
    _onChanged();
  }

  Future<void> syncOverview({required bool canSyncRemote}) async {
    if (!canSyncRemote) {
      return;
    }

    final overview = await _backendClient.fetchRecordOverview(days: 30);
    if (overview == null) {
      return;
    }

    final diagnosis = overview['diagnosis_records'];
    if (diagnosis is List) {
      final remoteDiagnosis = diagnosis
          .whereType<Map>()
          .map((item) => DiagnosisRecord.fromJson(Map<String, dynamic>.from(item)))
          .toList(growable: false);
      if (remoteDiagnosis.isNotEmpty) {
        diagnosisRecords
          ..clear()
          ..addAll(remoteDiagnosis);
        await _localStore.saveDiagnosisRecords(diagnosisRecords);
      }
    }

    final self = overview['self_records'];
    if (self is List) {
      final remoteSelf = self
          .whereType<Map>()
          .map((item) => SelfAssessmentRecord.fromJson(Map<String, dynamic>.from(item)))
          .toList(growable: false);
      if (remoteSelf.isNotEmpty) {
        selfRecords
          ..clear()
          ..addAll(remoteSelf);
        await _localStore.saveSelfRecords(selfRecords);
      }
    }

    _onChanged();
  }

  // 8 문항 × 0..3 = 24 max (FaCE Scale 자가보고).
  String _severityLabel(int totalScore) {
    if (totalScore <= 4) {
      return '낮음';
    }
    if (totalScore <= 9) {
      return '경도';
    }
    if (totalScore <= 16) {
      return '중등도';
    }
    return '고위험';
  }

  String _dayKey(int timestampMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}

class _TrendAggregate {
  final List<double> diagnosisScores = <double>[];
  final List<double> selfScores = <double>[];

  double get avgDiagnosis {
    if (diagnosisScores.isEmpty) {
      return 0.0;
    }
    return diagnosisScores.reduce((left, right) => left + right) / diagnosisScores.length;
  }

  double get avgSelfScore {
    if (selfScores.isEmpty) {
      return 0.0;
    }
    return selfScores.reduce((left, right) => left + right) / selfScores.length;
  }
}
