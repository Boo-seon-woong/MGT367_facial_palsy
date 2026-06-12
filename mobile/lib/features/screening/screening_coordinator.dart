import 'dart:convert';
import 'dart:typed_data';

import '../../api/backend_client.dart';
import '../../core/models/screening_models.dart';
import 'local_screening_model.dart';

enum ScreeningStage { idle, analyzing, done, unavailable, error }

// 이진 선별(Normal vs Patient) 흐름 상태 보유.
// 로그인 상태면 /screening/intake(저장), 아니면 /screening/analyze(미저장) 호출.
class ScreeningCoordinator {
  ScreeningCoordinator({
    required BackendClient backendClient,
    required void Function() onChanged,
    LocalScreeningModel? localModel,
  })  : _backendClient = backendClient,
        _localModel = localModel ?? LocalScreeningModel(),
        _onChanged = onChanged;

  final BackendClient _backendClient;
  final LocalScreeningModel _localModel;
  final void Function() _onChanged;

  ScreeningStage stage = ScreeningStage.idle;
  ScreeningResult? result;
  String message = '';

  Future<void> analyzeImage(
    Uint8List jpegBytes, {
    required bool canSyncRemote,
    String? notes,
  }) async {
    stage = ScreeningStage.analyzing;
    message = '온디바이스 선별 분석 중…';
    _onChanged();

    final localJson = await _localModel.analyze(jpegBytes);
    if (localJson != null) {
      final parsed = ScreeningResult.fromJson(localJson);
      result = parsed;
      stage =
          parsed.available ? ScreeningStage.done : ScreeningStage.unavailable;
      message = parsed.available
          ? (parsed.labelKo ?? '')
          : (parsed.message ?? '온디바이스 선별 모델을 사용할 수 없습니다.');
      _onChanged();
      return;
    }

    final imageBase64 = base64Encode(jpegBytes);
    final json = canSyncRemote
        ? await _backendClient.submitScreening(
            imageBase64: imageBase64, notes: notes)
        : await _backendClient.analyzeScreening(
            imageBase64: imageBase64, notes: notes);

    if (json == null) {
      stage = ScreeningStage.error;
      message = '서버에 연결할 수 없습니다. 서버 모드/네트워크를 확인해주세요.';
      result = null;
      _onChanged();
      return;
    }

    final parsed = ScreeningResult.fromJson(json);
    result = parsed;
    if (parsed.available) {
      stage = ScreeningStage.done;
      message = parsed.labelKo ?? '';
    } else {
      stage = ScreeningStage.unavailable;
      message = parsed.message ?? '선별 모델이 아직 배포되지 않았습니다.';
    }
    _onChanged();
  }

  void clear() {
    stage = ScreeningStage.idle;
    result = null;
    message = '';
    _onChanged();
  }
}
