import 'package:camera/camera.dart';

class CameraProbeResult {
  const CameraProbeResult({
    required this.success,
    required this.message,
    required this.cameras,
    this.selectedCamera,
  });

  final bool success;
  final String message;
  final List<CameraDescription> cameras;
  final CameraDescription? selectedCamera;
}

class CameraProbeService {
  Future<CameraProbeResult> probeDefaultCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        return const CameraProbeResult(
          success: false,
          message: '카메라를 찾지 못했습니다. 탐색 화면에서 다시 선택해주세요.',
          cameras: <CameraDescription>[],
        );
      }

      final frontCamera = cameras.where((camera) {
        return camera.lensDirection == CameraLensDirection.front;
      }).toList();

      final selected = frontCamera.isNotEmpty ? frontCamera.first : cameras.first;
      return CameraProbeResult(
        success: true,
        message: '카메라 자동 인식 완료: ${selected.name}',
        cameras: cameras,
        selectedCamera: selected,
      );
    } catch (error) {
      return const CameraProbeResult(
        success: false,
        message: '카메라 초기화 실패. 권한 또는 디바이스 상태를 확인해주세요.',
        cameras: <CameraDescription>[],
      );
    }
  }

  Future<List<CameraDescription>> listAvailableCameras() async {
    try {
      return await availableCameras();
    } catch (_) {
      return <CameraDescription>[];
    }
  }
}
