import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../api/backend_client.dart';
import '../../camera/camera_stream_service.dart';
import '../../core/config/app_config.dart';
import '../../core/models/vision_models.dart';
import '../session/session_tracker.dart';
import '../../vision/inference/vision_pipeline.dart';

class RehabState extends ChangeNotifier {
  RehabState({
    VisionPipeline? pipeline,
    CameraStreamService? cameraService,
    SessionTracker? sessionTracker,
    BackendClient? backendClient,
  })  : _pipeline = pipeline ?? VisionPipeline(),
        _cameraService = cameraService ?? CameraStreamService(),
        _sessionTracker = sessionTracker ?? SessionTracker(),
        _backendClient = backendClient ?? BackendClient(baseUrl: AppConfig.baseUrl);

  final VisionPipeline _pipeline;
  final CameraStreamService _cameraService;
  final SessionTracker _sessionTracker;
  final BackendClient _backendClient;

  bool initialized = false;
  bool running = false;
  bool syncEnabled = false;
  String status = 'Initializing...';
  String? remoteSessionId;
  PipelineOutput? latestOutput;

  Timer? _timer;
  bool _frameBusy = false;

  List<SessionResult> get sessionResults => _sessionTracker.results;

  Future<void> initialize() async {
    try {
      await _pipeline.initialize();
      initialized = true;
      status = 'Ready';
    } catch (e) {
      status = 'Initialization failed: $e';
    }
    notifyListeners();
  }

  Future<void> startSession() async {
    if (!initialized || running) {
      return;
    }

    _sessionTracker.startSession();
    remoteSessionId = null;
    status = 'Session started';
    running = true;
    notifyListeners();

    if (syncEnabled) {
      remoteSessionId = await _backendClient.startSession();
      if (remoteSessionId == null) {
        status = 'Offline mode: backend unavailable';
      }
      notifyListeners();
    }

    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (_frameBusy) {
        return;
      }
      _frameBusy = true;
      _processFrame().whenComplete(() {
        _frameBusy = false;
      });
    });
  }

  Future<void> stopSession() async {
    _timer?.cancel();
    _timer = null;
    running = false;
    _sessionTracker.stopSession();
    status = 'Session stopped';
    notifyListeners();
  }

  void toggleSync(bool enabled) {
    syncEnabled = enabled;
    notifyListeners();
  }

  Future<void> _processFrame() async {
    final frame = _cameraService.nextMockFrame();
    final output = await _pipeline.process(frame);
    if (output == null) {
      return;
    }

    latestOutput = output;
    _sessionTracker.addPipelineOutput(output);

    if (syncEnabled && remoteSessionId != null && sessionResults.length % 10 == 0) {
      await _backendClient.submitResult(
        _sessionTracker.toResultPayload(output, remoteSessionId: remoteSessionId),
      );
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pipeline.dispose();
    super.dispose();
  }
}
