import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../../api/backend_client.dart';
import '../../camera/camera_probe_service.dart';
import '../../camera/camera_stream_service.dart';
import '../../core/models/vision_models.dart';
import '../../vision/inference/vision_pipeline.dart';

class DiagnosisCoordinator {
  DiagnosisCoordinator({
    required VisionPipeline visionPipeline,
    required CameraStreamService cameraStreamService,
    required CameraProbeService cameraProbeService,
    required BackendClient backendClient,
    required String? Function() tokenProvider,
    required Future<void> Function(
      List<PipelineOutput> outputs,
      List<DiagnosisStageCapture> stages,
    ) onSessionClosed,
    required void Function() onChanged,
  })  : _visionPipeline = visionPipeline,
        _cameraStreamService = cameraStreamService,
        _cameraProbeService = cameraProbeService,
        _backendClient = backendClient,
        _tokenProvider = tokenProvider,
        _onSessionClosed = onSessionClosed,
        _onChanged = onChanged;

  final VisionPipeline _visionPipeline;
  final CameraStreamService _cameraStreamService;
  final CameraProbeService _cameraProbeService;
  final BackendClient _backendClient;
  final String? Function() _tokenProvider;
  final Future<void> Function(
    List<PipelineOutput> outputs,
    List<DiagnosisStageCapture> stages,
  ) _onSessionClosed;
  final void Function() _onChanged;

  bool diagnosisPrepared = false;
  bool diagnosisRunning = false;
  bool cameraNeedsSelection = false;
  String diagnosisStatus = '진단 대기';
  String cameraStatusMessage = '카메라 준비 전';
  String diagnosisStageTitle = '대기';
  String diagnosisStageInstruction = '진단 시작을 누르면 안내에 따라 부위별 측정을 진행합니다.';
  int diagnosisStageSecondsRemaining = 0;
  double diagnosisProgress = 0.0;
  Set<String> activeTrackingKeys = const <String>{};
  CameraDescription? selectedCamera;
  String? selectedCameraName;
  List<CameraDescription> discoveredCameras = <CameraDescription>[];

  bool _pipelineReady = false;
  Timer? _mockFrameTimer;
  Timer? _stageTimer;
  bool _frameBusy = false;
  String? _remoteSessionId;
  int _processingFrameWidth = 720;
  int _processingFrameHeight = 1280;
  int _currentStageIndex = -1;
  int _stageStartedAtMs = 0;
  bool _completing = false;
  int stageIntroCountdown = 0;

  final List<PipelineOutput> _sessionOutputs = <PipelineOutput>[];
  final Map<String, List<PipelineOutput>> _stageOutputs = <String, List<PipelineOutput>>{};
  PipelineOutput? latestOutput;

  Future<void> prepareDiagnosis() async {
    diagnosisPrepared = true;
    diagnosisStatus = '진단 엔진 초기화 중';
    _onChanged();

    if (!_pipelineReady) {
      await _visionPipeline.initialize();
      _pipelineReady = true;
    }

    final probe = await _cameraProbeService.probeDefaultCamera();
    cameraNeedsSelection = !probe.success;
    discoveredCameras = probe.cameras;
    selectedCamera = probe.selectedCamera;
    selectedCameraName = probe.selectedCamera?.name;
    cameraStatusMessage = probe.message;
    diagnosisStatus = probe.success ? '진단 준비 완료' : '카메라 탐색 필요';

    _onChanged();
  }

  Future<void> refreshCameraDiscovery() async {
    discoveredCameras = await _cameraProbeService.listAvailableCameras();
    if (discoveredCameras.isEmpty) {
      cameraStatusMessage = '발견된 카메라가 없습니다. 권한/장치 상태를 확인해주세요.';
      cameraNeedsSelection = true;
    } else {
      cameraStatusMessage = '카메라 ${discoveredCameras.length}개 발견';
    }
    _onChanged();
  }

  void selectCamera(CameraDescription camera) {
    selectedCamera = camera;
    selectedCameraName = camera.name;
    cameraNeedsSelection = false;
    cameraStatusMessage = '선택됨: ${camera.name}';
    _onChanged();
  }

  void enableFallbackCameraMode() {
    selectedCamera = null;
    selectedCameraName = 'Fallback Mock Camera';
    cameraNeedsSelection = false;
    cameraStatusMessage = '카메라 미탐지 환경으로, 시뮬레이션 프레임 모드로 전환되었습니다.';
    _onChanged();
  }

  void updateProcessingFrameSize({required int width, required int height}) {
    _processingFrameWidth = width.clamp(64, 1920).toInt();
    _processingFrameHeight = height.clamp(64, 1920).toInt();
  }

  Future<void> startDiagnosis() async {
    if (diagnosisRunning) {
      return;
    }

    if (!_pipelineReady) {
      await prepareDiagnosis();
    }

    diagnosisRunning = true;
    diagnosisStatus = '진단 준비 중';
    _sessionOutputs.clear();
    latestOutput = null;
    stageIntroCountdown = 3;
    _stageOutputs
      ..clear()
      ..addEntries(
        _guidedStages
            .where((stage) => stage.id != 'prepare')
            .map((stage) => MapEntry(stage.id, <PipelineOutput>[])),
      );
    _currentStageIndex = 0;
    _stageStartedAtMs = DateTime.now().millisecondsSinceEpoch;
    _completing = false;
    _applyCurrentStage(forceNotify: false);

    if (_tokenProvider() != null) {
      _remoteSessionId = await _backendClient.startSession(deviceId: 'industry-mobile-ui');
    }

    _onChanged();

    _mockFrameTimer?.cancel();
    _mockFrameTimer = null;
    _stageTimer?.cancel();
    _stageTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _advanceStageIfNeeded();
    });

    if (selectedCamera == null) {
      _mockFrameTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
        if (_frameBusy) {
          return;
        }

        _frameBusy = true;
        _processFrame().whenComplete(() {
          _frameBusy = false;
        });
      });
    }
  }

  Future<void> stopDiagnosis() async {
    if (!diagnosisRunning && !_completing) {
      return;
    }

    _stageTimer?.cancel();
    _stageTimer = null;
    _mockFrameTimer?.cancel();
    _mockFrameTimer = null;
    _frameBusy = false;
    _completing = false;
    diagnosisRunning = false;
    diagnosisStatus = _currentStageIndex >= _guidedStages.length ? '진단 완료' : '진단 종료';
    diagnosisStageTitle = diagnosisStatus;
    diagnosisStageInstruction = '진단 결과가 저장되었습니다.';
    diagnosisStageSecondsRemaining = 0;
    diagnosisProgress = _currentStageIndex >= _guidedStages.length ? 1.0 : diagnosisProgress;
    stageIntroCountdown = 0;
    activeTrackingKeys = const <String>{};
    _remoteSessionId = null;

    if (_sessionOutputs.isNotEmpty) {
      final completed = List<PipelineOutput>.from(_sessionOutputs);
      final completedStages = _guidedStages
          .where((stage) => stage.id != 'prepare')
          .map(
            (stage) => DiagnosisStageCapture(
              id: stage.id,
              label: stage.title,
              outputs: List<PipelineOutput>.from(_stageOutputs[stage.id] ?? const <PipelineOutput>[]),
            ),
          )
          .toList(growable: false);
      _sessionOutputs.clear();
      _stageOutputs.updateAll((_, __) => <PipelineOutput>[]);
      await _onSessionClosed(completed, completedStages);
    }

    _currentStageIndex = -1;
    _onChanged();
  }

  Future<void> ingestCameraImage(CameraImage image) async {
    if (!diagnosisRunning || _frameBusy) {
      return;
    }

    _frameBusy = true;
    try {
      final isAndroid = defaultTargetPlatform == TargetPlatform.android;
      final bytes = isAndroid ? _yuv420ToNv21(image) : _concatenatePlanes(image);
      final imageFormatRaw = isAndroid ? 17 : image.format.raw;

      final frame = VisionFrame(
        bytes: bytes,
        width: image.width,
        height: image.height,
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        rotationDegrees: selectedCamera?.sensorOrientation ?? 0,
        imageFormatRaw: imageFormatRaw,
        isFrontCamera: selectedCamera?.lensDirection == CameraLensDirection.front,
        planes: image.planes
            .map((plane) => VisionPlane(
                  bytes: plane.bytes,
                  bytesPerRow: plane.bytesPerRow,
                ))
            .toList(growable: false),
      );

      await _consumeFrame(frame);
    } finally {
      _frameBusy = false;
    }
  }

  Future<void> _processFrame() async {
    final frame = _cameraStreamService.nextMockFrame(
      width: _processingFrameWidth,
      height: _processingFrameHeight,
    );
    await _consumeFrame(frame);
  }

  Future<void> _consumeFrame(VisionFrame frame) async {
    final output = await _visionPipeline.process(frame);

    if (output == null) {
      latestOutput = null;
      diagnosisStatus = diagnosisRunning ? '얼굴을 찾는 중' : diagnosisStatus;
      _onChanged();
      return;
    }

    diagnosisStatus = diagnosisRunning ? '$diagnosisStageTitle 측정 중' : '실시간 분석 중';
    latestOutput = output;
    if (_isMeasurementStage) {
      _sessionOutputs.add(output);
      final stageId = _guidedStages[_currentStageIndex].id;
      _stageOutputs.putIfAbsent(stageId, () => <PipelineOutput>[]).add(output);
    }

    if (_remoteSessionId != null && _sessionOutputs.length % 12 == 0) {
      await _backendClient.submitResult(<String, dynamic>{
        'session_id': _remoteSessionId,
        'exercise': output.classification.exercise.apiName,
        'score': output.feedback.correctness,
        'symmetry': output.feedback.symmetry,
        'confidence': output.classification.confidence,
        'motion_amplitude': output.feedback.motionAmplitude,
        'left_activation': output.feedback.leftActivation,
        'right_activation': output.feedback.rightActivation,
        'timestamp': output.timestampMs,
      });
    }

    _onChanged();
  }

  bool get _isMeasurementStage => _currentStageIndex > 0 && _currentStageIndex < _guidedStages.length;

  void _advanceStageIfNeeded() {
    if (!diagnosisRunning || _currentStageIndex < 0) {
      return;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final stage = _guidedStages[_currentStageIndex];
    final elapsedMs = nowMs - _stageStartedAtMs;
    final remainingMs = stage.duration.inMilliseconds - elapsedMs;
    final remainingSeconds = remainingMs <= 0 ? 0 : (remainingMs / 1000).ceil();
    final overallProgress = ((_currentStageIndex * stage.duration.inMilliseconds) + elapsedMs) /
        _totalGuidedDurationMs;

    var changed = false;
    if (diagnosisStageSecondsRemaining != remainingSeconds) {
      diagnosisStageSecondsRemaining = remainingSeconds;
      changed = true;
    }

    final nextIntroCountdown = elapsedMs < 3000 ? 3 - (elapsedMs ~/ 1000) : 0;
    if (stageIntroCountdown != nextIntroCountdown) {
      stageIntroCountdown = nextIntroCountdown;
      changed = true;
    }

    final clampedProgress = overallProgress.clamp(0.0, 1.0).toDouble();
    if ((diagnosisProgress - clampedProgress).abs() > 0.001) {
      diagnosisProgress = clampedProgress;
      changed = true;
    }

    if (remainingMs <= 0) {
      _currentStageIndex += 1;
      if (_currentStageIndex >= _guidedStages.length) {
        diagnosisProgress = 1.0;
        _completing = true;
        stopDiagnosis();
        return;
      }

      _stageStartedAtMs = nowMs;
      _applyCurrentStage(forceNotify: true);
      return;
    }

    if (changed) {
      _onChanged();
    }
  }

  void _applyCurrentStage({required bool forceNotify}) {
    if (_currentStageIndex < 0 || _currentStageIndex >= _guidedStages.length) {
      return;
    }

    final stage = _guidedStages[_currentStageIndex];
    diagnosisStageTitle = stage.title;
    diagnosisStageInstruction = stage.instruction;
    diagnosisStageSecondsRemaining = stage.duration.inSeconds;
    stageIntroCountdown = 3;
    activeTrackingKeys = stage.activeKeys;
    diagnosisStatus = stage.status;

    final stageBaseProgress =
        (_currentStageIndex * stage.duration.inMilliseconds) / _totalGuidedDurationMs;
    diagnosisProgress = stageBaseProgress.clamp(0.0, 1.0).toDouble();

    if (forceNotify) {
      _onChanged();
    }
  }

  Uint8List _concatenatePlanes(CameraImage image) {
    final allBytes = WriteBuffer();
    for (final plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    return allBytes.done().buffer.asUint8List();
  }

  Uint8List _yuv420ToNv21(CameraImage image) {
    if (image.planes.length < 3) {
      return _concatenatePlanes(image);
    }

    final width = image.width;
    final height = image.height;
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final nv21 = Uint8List(width * height + (width * height ~/ 2));
    var offset = 0;

    for (var row = 0; row < height; row++) {
      final rowStart = row * yPlane.bytesPerRow;
      if (rowStart >= yPlane.bytes.length) {
        break;
      }
      final remaining = yPlane.bytes.length - rowStart;
      final copyLength = remaining < width ? remaining : width;
      nv21.setRange(offset, offset + copyLength, yPlane.bytes, rowStart);
      if (copyLength < width) {
        nv21.fillRange(offset + copyLength, offset + width, 0);
      }
      offset += width;
    }

    final uvHeight = height ~/ 2;
    final uvWidth = width ~/ 2;
    final uStride = uPlane.bytesPerPixel ?? 1;
    final vStride = vPlane.bytesPerPixel ?? 1;

    for (var row = 0; row < uvHeight; row++) {
      final uRow = row * uPlane.bytesPerRow;
      final vRow = row * vPlane.bytesPerRow;
      for (var col = 0; col < uvWidth; col++) {
        final uIndex = uRow + col * uStride;
        final vIndex = vRow + col * vStride;
        if (vIndex < vPlane.bytes.length) {
          nv21[offset++] = vPlane.bytes[vIndex];
        }
        if (uIndex < uPlane.bytes.length) {
          nv21[offset++] = uPlane.bytes[uIndex];
        }
      }
    }

    return nv21;
  }

  void dispose() {
    _stageTimer?.cancel();
    _mockFrameTimer?.cancel();
    _visionPipeline.dispose();
  }
}

const List<_GuidedDiagnosisStage> _guidedStages = <_GuidedDiagnosisStage>[
  _GuidedDiagnosisStage(
    id: 'prepare',
    title: '준비',
    instruction: '정면을 바라보고 얼굴을 가이드 박스 중앙에 맞춰주세요.',
    status: '준비 자세 확인 중',
    duration: Duration(seconds: 5),
    activeKeys: <String>{},
  ),
  _GuidedDiagnosisStage(
    id: 'right_brow',
    title: '오른쪽 눈썹',
    instruction: '오른쪽 눈썹을 천천히 들어 올린 상태를 유지해주세요.',
    status: '오른쪽 눈썹 추적 중',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'right_brow'},
  ),
  _GuidedDiagnosisStage(
    id: 'left_brow',
    title: '왼쪽 눈썹',
    instruction: '왼쪽 눈썹을 천천히 들어 올린 상태를 유지해주세요.',
    status: '왼쪽 눈썹 추적 중',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'left_brow'},
  ),
  _GuidedDiagnosisStage(
    id: 'right_mouth',
    title: '오른쪽 입꼬리',
    instruction: '오른쪽 입꼬리를 바깥쪽 위로 당겨 유지해주세요.',
    status: '오른쪽 입꼬리 추적 중',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'right_mouth'},
  ),
  _GuidedDiagnosisStage(
    id: 'left_mouth',
    title: '왼쪽 입꼬리',
    instruction: '왼쪽 입꼬리를 바깥쪽 위로 당겨 유지해주세요.',
    status: '왼쪽 입꼬리 추적 중',
    duration: Duration(seconds: 5),
    activeKeys: <String>{'left_mouth'},
  ),
];

const int _totalGuidedDurationMs = 25000;

class _GuidedDiagnosisStage {
  const _GuidedDiagnosisStage({
    required this.id,
    required this.title,
    required this.instruction,
    required this.status,
    required this.duration,
    required this.activeKeys,
  });

  final String id;
  final String title;
  final String instruction;
  final String status;
  final Duration duration;
  final Set<String> activeKeys;
}
