import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/vision_models.dart';
import '../../../state/app_controller.dart';
import '../../widgets/diagnosis_camera_overlay.dart';

class FaceDiagnosisPage extends StatefulWidget {
  const FaceDiagnosisPage({super.key});

  @override
  State<FaceDiagnosisPage> createState() => _FaceDiagnosisPageState();
}

class _FaceDiagnosisPageState extends State<FaceDiagnosisPage> {
  bool _booted = false;
  bool _cameraLoading = false;
  String? _cameraPreviewError;
  CameraController? _cameraController;
  bool _wasRunning = false;
  bool _resultNavigated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_booted) {
      return;
    }
    _booted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initialize();
    });
  }

  Future<void> _initialize() async {
    final state = context.read<AppController>();
    await state.prepareDiagnosis();

    if (!mounted) {
      return;
    }

    if (state.cameraNeedsSelection) {
      await Navigator.pushNamed(context, '/camera-discovery');
    }

    await _setupCameraPreview();
  }

  Future<void> _setupCameraPreview() async {
    final state = context.read<AppController>();
    final selected = state.selectedCamera;

    await _cameraController?.dispose();
    _cameraController = null;

    if (selected == null) {
      setState(() {
        _cameraPreviewError = '선택된 카메라가 없습니다. 탐색 화면에서 카메라를 선택하세요.';
      });
      return;
    }

    setState(() {
      _cameraLoading = true;
      _cameraPreviewError = null;
    });

    try {
      final controller = CameraController(
        selected,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: defaultTargetPlatform == TargetPlatform.iOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.yuv420,
      );
      await controller.initialize();

      if (!controller.value.isStreamingImages) {
        await controller.startImageStream((image) {
          if (!mounted) {
            return;
          }
          context.read<AppController>().ingestCameraImage(image);
        });
      }

      final preview = controller.value.previewSize;
      if (preview != null) {
        state.updateProcessingFrameSize(
          width: preview.width.toInt(),
          height: preview.height.toInt(),
        );
      }

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
      });
    } catch (error) {
      setState(() {
        _cameraPreviewError = '카메라 미리보기 초기화 실패: $error';
      });
    } finally {
      if (mounted) {
        setState(() {
          _cameraLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    if (_cameraController?.value.isStreamingImages == true) {
      _cameraController?.stopImageStream();
    }
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();
    final output = state.latestOutput;

    // 진단이 끝난 직후 임상 결과 페이지로 자동 이동.
    if (_wasRunning &&
        !state.diagnosisRunning &&
        state.latestClinicalSummary != null &&
        !_resultNavigated) {
      _resultNavigated = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushNamed(context, '/clinical-result');
      });
    }
    if (state.diagnosisRunning) {
      _wasRunning = true;
      _resultNavigated = false;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('얼굴 진단')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFEAFDF8), Color(0xFFF9FCFF)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _StatusPanel(
              title: '카메라 상태',
              value: state.cameraStatusMessage,
              chipLabel: state.selectedCameraName ?? '미선택',
            ),
            const SizedBox(height: 10),
            _StatusPanel(
              title: '진단 엔진',
              value: state.diagnosisStatus,
              chipLabel: state.diagnosisRunning ? state.diagnosisStageTitle : '대기',
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          '진행 단계',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Text(
                          state.diagnosisRunning
                              ? '${state.diagnosisStageSecondsRemaining}s'
                              : '대기',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB42318),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.diagnosisStageInstruction,
                      style: const TextStyle(color: Color(0xFF475467)),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: state.diagnosisProgress.clamp(0.0, 1.0),
                        minHeight: 10,
                        color: const Color(0xFFF04438),
                        backgroundColor: const Color(0xFFFEE4E2),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildCameraPreviewCard(state, output),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: state.diagnosisRunning ? null : state.startDiagnosis,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('진단 시작'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: state.diagnosisRunning ? state.stopDiagnosis : null,
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('진단 종료'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                await Navigator.pushNamed(context, '/camera-discovery');
                if (!mounted) {
                  return;
                }
                await _setupCameraPreview();
              },
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('카메라 탐색 화면 열기'),
            ),
            const SizedBox(height: 8),
            const Text(
              '실시간 카메라 위에 얼굴 박스/랜드마크/인식 태그가 오버레이됩니다.',
              style: TextStyle(color: Color(0xFF475467)),
            ),
            const SizedBox(height: 14),
            if (output == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('진단을 시작하면 운동 인식 결과와 좌우 활성 지표가 표시됩니다.'),
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('운동: ${output.classification.exercise.label}',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      _MetricRow(
                        title: '신뢰도',
                        value: output.classification.confidence,
                        color: const Color(0xFF0F6AD8),
                      ),
                      _MetricRow(
                        title: '대칭도',
                        value: output.feedback.symmetry,
                        color: const Color(0xFF008A73),
                      ),
                      _MetricRow(
                        title: '좌측 활성',
                        value: output.feedback.leftActivation,
                        color: const Color(0xFF7A5AF8),
                      ),
                      _MetricRow(
                        title: '우측 활성',
                        value: output.feedback.rightActivation,
                        color: const Color(0xFFE26D5A),
                      ),
                      const SizedBox(height: 8),
                      Text(output.feedback.message),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPreviewCard(AppController state, PipelineOutput? output) {
    if (_cameraLoading) {
      return const Card(
        child: SizedBox(
          height: 280,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return Card(
        child: SizedBox(
          height: 280,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_cameraPreviewError ?? '카메라 미리보기를 준비할 수 없습니다.'),
            ),
          ),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 560,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CameraPreview(_cameraController!),
            if (output != null)
              IgnorePointer(
                child: DiagnosisCameraOverlay(
                  output: output,
                  activeTrackingKeys: state.activeTrackingKeys,
                ),
              ),
            IgnorePointer(
              child: _GuidanceOverlay(
                title: state.diagnosisStageTitle,
                instruction: state.diagnosisStageInstruction,
                secondsRemaining: state.diagnosisStageSecondsRemaining,
                introCountdown: state.diagnosisStageIntroCountdown,
                activeTrackingKeys: state.activeTrackingKeys,
                running: state.diagnosisRunning,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuidanceOverlay extends StatelessWidget {
  const _GuidanceOverlay({
    required this.title,
    required this.instruction,
    required this.secondsRemaining,
    required this.introCountdown,
    required this.activeTrackingKeys,
    required this.running,
  });

  final String title;
  final String instruction;
  final int secondsRemaining;
  final int introCountdown;
  final Set<String> activeTrackingKeys;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final highlight = _activeLabel(activeTrackingKeys);

    return Stack(
      children: <Widget>[
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: 0,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.55, end: 1.0).animate(animation),
                    child: child,
                  ),
                );
              },
              child: running && introCountdown > 0
                  ? Container(
                      key: ValueKey<int>(introCountdown),
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFF04438).withValues(alpha: 0.9),
                          width: 3,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$introCountdown',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  running ? '$secondsRemaining초' : '준비됨',
                  style: const TextStyle(
                    color: Color(0xFFFEC84B),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          bottom: 14,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFF04438).withValues(alpha: 0.65)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  highlight == null ? '안내' : '활성 부위: $highlight',
                  style: const TextStyle(
                    color: Color(0xFFFF6B6B),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  instruction,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String? _activeLabel(Set<String> keys) {
    final hasBrow = keys.contains('left_brow') || keys.contains('right_brow');
    final hasEye = keys.contains('left_eye') || keys.contains('right_eye');
    final hasMouth = keys.contains('left_mouth') || keys.contains('right_mouth');
    if (hasBrow) return '이마/눈썹';
    if (hasEye) return '눈';
    if (hasMouth) return '입';
    return null;
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.title, required this.value, required this.color});

  final String title;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('$title ${(value * 100).toStringAsFixed(1)}%'),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 10,
              color: color,
              backgroundColor: color.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.title, required this.value, required this.chipLabel});

  final String title;
  final String value;
  final String chipLabel;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                Chip(label: Text(chipLabel)),
              ],
            ),
            const SizedBox(height: 8),
            Text(value),
          ],
        ),
      ),
    );
  }
}
