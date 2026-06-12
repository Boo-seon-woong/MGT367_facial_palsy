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
  String recordsMessage = '';
  bool recordsSyncing = false;
  int? recordsLastSyncedAtMs;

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
      final normalized =
          (1.0 - (record.totalScore / 24.0)).clamp(0.0, 1.0).toDouble();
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
      ..addAll(_sortDiagnosis(await _localStore.loadDiagnosisRecords()));

    selfRecords
      ..clear()
      ..addAll(_sortSelfRecords(await _localStore.loadSelfRecords()));

    _onChanged();
  }

  Future<void> saveDiagnosisSummary(
    List<PipelineOutput> outputs,
    List<DiagnosisStageCapture> stages,
  ) async {
    if (outputs.isEmpty) {
      return;
    }

    final totalScore = outputs.fold<double>(
        0.0, (sum, item) => sum + item.feedback.correctness);
    final totalSymmetry =
        outputs.fold<double>(0.0, (sum, item) => sum + item.feedback.symmetry);
    final latest = outputs.last;
    final stageScores =
        stages.where((stage) => stage.outputs.isNotEmpty).map((stage) {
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
    }).toList(growable: false);

    final record = DiagnosisRecord(
      id: 'diag-${DateTime.now().millisecondsSinceEpoch}',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      exercise: latest.classification.exercise,
      avgScore: totalScore / outputs.length,
      avgSymmetry: totalSymmetry / outputs.length,
      sampleCount: outputs.length,
      stageScores: stageScores,
    );

    final updatedDiagnosisRecords = _sortDiagnosis(
      <DiagnosisRecord>[record, ...diagnosisRecords],
    );
    diagnosisRecords
      ..clear()
      ..addAll(updatedDiagnosisRecords);
    await _localStore.saveDiagnosisRecords(diagnosisRecords);
    _onChanged();
  }

  Future<void> updateChecklistAnswer(String questionId, int score) async {
    checklistAnswers[questionId] = score;
    _onChanged();
  }

  Future<void> submitSelfRecord(
      {required bool canSyncRemote, String? notes}) async {
    if (checklistAnswers.length < checklist.length) {
      selfRecordMessage = '모든 체크리스트 항목에 응답해주세요.';
      _onChanged();
      return;
    }

    final totalScore =
        checklistAnswers.values.fold<int>(0, (sum, item) => sum + item);
    final severity = _severityLabel(totalScore);
    final record = SelfAssessmentRecord(
      id: 'self-${DateTime.now().millisecondsSinceEpoch}',
      createdAtMs: DateTime.now().millisecondsSinceEpoch,
      totalScore: totalScore,
      severityLabel: severity,
      answers: Map<String, int>.from(checklistAnswers),
      notes: notes,
    );

    final updatedSelfRecords = _sortSelfRecords(
      <SelfAssessmentRecord>[record, ...selfRecords],
    );
    selfRecords
      ..clear()
      ..addAll(updatedSelfRecords);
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
      recordsMessage = '서버 동기화는 로그인/서버 모드에서만 사용할 수 있습니다.';
      _onChanged();
      return;
    }

    recordsSyncing = true;
    recordsMessage = '서버 기록을 동기화하는 중입니다.';
    _onChanged();

    try {
      final overview = await _backendClient.fetchRecordOverview(days: 90);
      if (overview == null) {
        recordsMessage = '서버 기록을 불러오지 못했습니다. 로컬 기록을 유지합니다.';
        return;
      }

      final diagnosis = overview['diagnosis_records'];
      if (diagnosis is List) {
        final remoteDiagnosis = diagnosis
            .whereType<Map>()
            .map((item) =>
                DiagnosisRecord.fromJson(Map<String, dynamic>.from(item)))
            .toList(growable: false);
        final mergedDiagnosis = _mergeDiagnosisRecords(
          List<DiagnosisRecord>.from(diagnosisRecords),
          remoteDiagnosis,
        );
        diagnosisRecords
          ..clear()
          ..addAll(mergedDiagnosis);
        await _localStore.saveDiagnosisRecords(diagnosisRecords);
      }

      final self = overview['self_records'];
      if (self is List) {
        final remoteSelf = self
            .whereType<Map>()
            .map((item) =>
                SelfAssessmentRecord.fromJson(Map<String, dynamic>.from(item)))
            .toList(growable: false);
        final mergedSelf = _mergeSelfRecords(
          List<SelfAssessmentRecord>.from(selfRecords),
          remoteSelf,
        );
        selfRecords
          ..clear()
          ..addAll(mergedSelf);
        await _localStore.saveSelfRecords(selfRecords);
      }

      recordsLastSyncedAtMs = DateTime.now().millisecondsSinceEpoch;
      recordsMessage =
          '동기화 완료: 진단 ${diagnosisRecords.length}건, 자가기록 ${selfRecords.length}건';
    } catch (_) {
      recordsMessage = '동기화 중 오류가 발생했습니다. 로컬 기록을 유지합니다.';
    } finally {
      recordsSyncing = false;
      _onChanged();
    }
  }

  Future<void> deleteDiagnosisRecord(String id) async {
    diagnosisRecords.removeWhere((record) => record.id == id);
    await _localStore.saveDiagnosisRecords(diagnosisRecords);
    recordsMessage = '진단 기록 1건을 로컬에서 삭제했습니다.';
    _onChanged();
  }

  Future<void> deleteSelfRecord(String id) async {
    selfRecords.removeWhere((record) => record.id == id);
    await _localStore.saveSelfRecords(selfRecords);
    recordsMessage = '자가기록 1건을 로컬에서 삭제했습니다.';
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

  List<DiagnosisRecord> _mergeDiagnosisRecords(
    List<DiagnosisRecord> local,
    List<DiagnosisRecord> remote,
  ) {
    final byId = <String, DiagnosisRecord>{};
    for (final record in <DiagnosisRecord>[...local, ...remote]) {
      final key = record.id.isEmpty
          ? 'diagnosis-${record.createdAtMs}-${record.sampleCount}'
          : record.id;
      final existing = byId[key];
      if (existing == null || record.createdAtMs >= existing.createdAtMs) {
        byId[key] = record;
      }
    }
    return _sortDiagnosis(byId.values.toList(growable: false));
  }

  List<SelfAssessmentRecord> _mergeSelfRecords(
    List<SelfAssessmentRecord> local,
    List<SelfAssessmentRecord> remote,
  ) {
    final byId = <String, SelfAssessmentRecord>{};
    for (final record in <SelfAssessmentRecord>[...local, ...remote]) {
      final key = record.id.isEmpty
          ? 'self-${record.createdAtMs}-${record.totalScore}'
          : record.id;
      final existing = byId[key];
      if (existing == null || record.createdAtMs >= existing.createdAtMs) {
        byId[key] = record;
      }
    }
    return _sortSelfRecords(byId.values.toList(growable: false));
  }

  List<DiagnosisRecord> _sortDiagnosis(List<DiagnosisRecord> records) {
    final sorted = List<DiagnosisRecord>.from(records)
      ..sort((left, right) => right.createdAtMs.compareTo(left.createdAtMs));
    return sorted;
  }

  List<SelfAssessmentRecord> _sortSelfRecords(
      List<SelfAssessmentRecord> records) {
    final sorted = List<SelfAssessmentRecord>.from(records)
      ..sort((left, right) => right.createdAtMs.compareTo(left.createdAtMs));
    return sorted;
  }
}

class _TrendAggregate {
  final List<double> diagnosisScores = <double>[];
  final List<double> selfScores = <double>[];

  double get avgDiagnosis {
    if (diagnosisScores.isEmpty) {
      return 0.0;
    }
    return diagnosisScores.reduce((left, right) => left + right) /
        diagnosisScores.length;
  }

  double get avgSelfScore {
    if (selfScores.isEmpty) {
      return 0.0;
    }
    return selfScores.reduce((left, right) => left + right) / selfScores.length;
  }
}
