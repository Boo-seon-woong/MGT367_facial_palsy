import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../api/backend_client.dart';
import '../camera/camera_probe_service.dart';
import '../camera/camera_stream_service.dart';
import '../core/config/app_config.dart';
import '../core/models/app_models.dart';
import '../core/models/clinical_models.dart';
import '../core/models/screening_models.dart';
import '../core/models/vision_models.dart';
import '../data/checklist/checklist_questions.dart';
import '../data/local/local_store.dart';
import '../features/auth/auth_coordinator.dart';
import '../features/clinical/clinical_aggregator.dart';
import '../features/clinical/clinical_coordinator.dart';
import '../features/diagnosis/diagnosis_coordinator.dart';
import '../features/records/records_coordinator.dart';
import '../features/screening/screening_coordinator.dart';
import '../vision/inference/vision_pipeline.dart';
import 'auth_stage.dart';

export 'auth_stage.dart';

class AppController extends ChangeNotifier {
  AppController({
    BackendClient? backendClient,
    LocalStore? localStore,
    VisionPipeline? visionPipeline,
    CameraStreamService? cameraStreamService,
    CameraProbeService? cameraProbeService,
  })  : _backendClient = backendClient ??
            BackendClient(
              baseUrl: AppConfig.baseUrl,
              fallbackBaseUrls: AppConfig.fallbackBaseUrls,
            ),
        _localStore = localStore ?? LocalStore(),
        _visionPipeline = visionPipeline ?? VisionPipeline(),
        _cameraStreamService = cameraStreamService ?? CameraStreamService(),
        _cameraProbeService = cameraProbeService ?? CameraProbeService() {
    _authCoordinator = AuthCoordinator(
      backendClient: _backendClient,
      localStore: _localStore,
      authEnabled: AppConfig.authEnabled,
      onChanged: notifyListeners,
    );

    _recordsCoordinator = RecordsCoordinator(
      backendClient: _backendClient,
      localStore: _localStore,
      checklist: rehabChecklistQuestions,
      onChanged: notifyListeners,
    );

    _clinicalCoordinator = ClinicalCoordinator(
      backendClient: _backendClient,
      onChanged: notifyListeners,
    );

    _screeningCoordinator = ScreeningCoordinator(
      backendClient: _backendClient,
      onChanged: notifyListeners,
    );

    _diagnosisCoordinator = DiagnosisCoordinator(
      visionPipeline: _visionPipeline,
      cameraStreamService: _cameraStreamService,
      cameraProbeService: _cameraProbeService,
      backendClient: _backendClient,
      tokenProvider: () =>
          AppConfig.authEnabled ? _authCoordinator.token : null,
      onSessionClosed: _handleDiagnosisCompleted,
      onChanged: notifyListeners,
    );
  }

  final BackendClient _backendClient;
  final LocalStore _localStore;
  final VisionPipeline _visionPipeline;
  final CameraStreamService _cameraStreamService;
  final CameraProbeService _cameraProbeService;

  late final AuthCoordinator _authCoordinator;
  late final RecordsCoordinator _recordsCoordinator;
  late final ClinicalCoordinator _clinicalCoordinator;
  late final ScreeningCoordinator _screeningCoordinator;
  late final DiagnosisCoordinator _diagnosisCoordinator;

  AuthStage get authStage => _authCoordinator.authStage;
  UserProfile? get user => _authCoordinator.user;
  String? get pendingEmail => _authCoordinator.pendingEmail;
  String get authMessage => _authCoordinator.authMessage;
  bool get authBusy => _authCoordinator.authBusy;
  bool get authEnabled => AppConfig.authEnabled;

  bool get diagnosisPrepared => _diagnosisCoordinator.diagnosisPrepared;
  bool get diagnosisRunning => _diagnosisCoordinator.diagnosisRunning;
  bool get cameraNeedsSelection => _diagnosisCoordinator.cameraNeedsSelection;
  String get diagnosisStatus => _diagnosisCoordinator.diagnosisStatus;
  String get diagnosisStageTitle => _diagnosisCoordinator.diagnosisStageTitle;
  String get diagnosisStageInstruction =>
      _diagnosisCoordinator.diagnosisStageInstruction;
  int get diagnosisStageSecondsRemaining =>
      _diagnosisCoordinator.diagnosisStageSecondsRemaining;
  int get diagnosisStageIntroCountdown =>
      _diagnosisCoordinator.stageIntroCountdown;
  double get diagnosisProgress => _diagnosisCoordinator.diagnosisProgress;
  Set<String> get activeTrackingKeys =>
      _diagnosisCoordinator.activeTrackingKeys;
  String get cameraStatusMessage => _diagnosisCoordinator.cameraStatusMessage;
  CameraDescription? get selectedCamera => _diagnosisCoordinator.selectedCamera;
  String? get selectedCameraName => _diagnosisCoordinator.selectedCameraName;
  List<CameraDescription> get discoveredCameras =>
      _diagnosisCoordinator.discoveredCameras;
  PipelineOutput? get latestOutput => _diagnosisCoordinator.latestOutput;

  List<DiagnosisRecord> get diagnosisRecords =>
      _recordsCoordinator.diagnosisRecords;
  List<SelfAssessmentRecord> get selfRecords => _recordsCoordinator.selfRecords;
  Map<String, int> get checklistAnswers => _recordsCoordinator.checklistAnswers;
  String get selfRecordMessage => _recordsCoordinator.selfRecordMessage;
  List<ChecklistQuestion> get checklist => _recordsCoordinator.checklist;
  List<TrendPoint> get trendPoints => _recordsCoordinator.trendPoints;
  String get recordsMessage => _recordsCoordinator.recordsMessage;
  bool get recordsSyncing => _recordsCoordinator.recordsSyncing;
  int? get recordsLastSyncedAtMs => _recordsCoordinator.recordsLastSyncedAtMs;

  ClinicalSummary? get latestClinicalSummary =>
      _clinicalCoordinator.latestSummary;
  ClinicalAssessment? get remoteClinicalAssessment =>
      _clinicalCoordinator.remoteAssessment;

  ScreeningStage get screeningStage => _screeningCoordinator.stage;
  ScreeningResult? get screeningResult => _screeningCoordinator.result;
  String get screeningMessage => _screeningCoordinator.message;

  Future<void> initialize() async {
    await _authCoordinator.initialize();
    await _recordsCoordinator.initialize();
  }

  Future<void> signIn({required String email, required String password}) {
    return _authCoordinator.signIn(email: email, password: password);
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) {
    return _authCoordinator.signUp(
      email: email,
      password: password,
      displayName: displayName,
    );
  }

  Future<void> verifyEmail(String code) {
    return _authCoordinator.verifyEmail(code);
  }

  Future<void> resendVerification() {
    return _authCoordinator.resendVerification();
  }

  Future<void> signOut() {
    return _authCoordinator.signOut();
  }

  Future<void> prepareDiagnosis() {
    return _diagnosisCoordinator.prepareDiagnosis();
  }

  Future<void> refreshCameraDiscovery() {
    return _diagnosisCoordinator.refreshCameraDiscovery();
  }

  void selectCamera(CameraDescription camera) {
    _diagnosisCoordinator.selectCamera(camera);
  }

  void enableFallbackCameraMode() {
    _diagnosisCoordinator.enableFallbackCameraMode();
  }

  void updateProcessingFrameSize({required int width, required int height}) {
    _diagnosisCoordinator.updateProcessingFrameSize(
        width: width, height: height);
  }

  Future<void> startDiagnosis() {
    _clinicalCoordinator.clear();
    return _diagnosisCoordinator.startDiagnosis();
  }

  Future<void> stopDiagnosis() {
    return _diagnosisCoordinator.stopDiagnosis();
  }

  Future<void> ingestCameraImage(CameraImage image) {
    return _diagnosisCoordinator.ingestCameraImage(image);
  }

  Future<void> updateChecklistAnswer(String questionId, int score) {
    return _recordsCoordinator.updateChecklistAnswer(questionId, score);
  }

  Future<void> submitSelfRecord({String? notes}) {
    return _recordsCoordinator.submitSelfRecord(
      canSyncRemote: AppConfig.authEnabled && _authCoordinator.token != null,
      notes: notes,
    );
  }

  Future<void> syncOverview() {
    return _recordsCoordinator.syncOverview(
      canSyncRemote: AppConfig.authEnabled && _authCoordinator.token != null,
    );
  }

  Future<void> deleteDiagnosisRecord(String id) {
    return _recordsCoordinator.deleteDiagnosisRecord(id);
  }

  Future<void> deleteSelfRecord(String id) {
    return _recordsCoordinator.deleteSelfRecord(id);
  }

  Future<TriageEvaluation?> previewTriage(Map<String, dynamic> payload) {
    return _clinicalCoordinator.previewTriage(payload);
  }

  Future<TriageEvaluation?> submitTriage(Map<String, dynamic> payload) {
    return _clinicalCoordinator.submitTriage(
      payload,
      canSyncRemote: AppConfig.authEnabled && _authCoordinator.token != null,
    );
  }

  Future<void> analyzeScreening(Uint8List jpegBytes, {String? notes}) {
    return _screeningCoordinator.analyzeImage(
      jpegBytes,
      canSyncRemote: AppConfig.authEnabled && _authCoordinator.token != null,
      notes: notes,
    );
  }

  void clearScreening() {
    _screeningCoordinator.clear();
  }

  Future<void> _handleDiagnosisCompleted(
    List<PipelineOutput> outputs,
    List<DiagnosisStageCapture> stages,
  ) async {
    await _recordsCoordinator.saveDiagnosisSummary(outputs, stages);
    await _clinicalCoordinator.processDiagnosis(
      stages,
      canSyncRemote: AppConfig.authEnabled && _authCoordinator.token != null,
    );
  }

  @override
  void dispose() {
    _diagnosisCoordinator.dispose();
    super.dispose();
  }
}
