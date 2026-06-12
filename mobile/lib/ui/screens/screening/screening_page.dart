import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../camera/camera_probe_service.dart';
import '../../../core/models/screening_models.dart';
import '../../../features/screening/screening_coordinator.dart';
import '../../../state/app_controller.dart';

// AI 선별검사: 정면 사진 1장을 촬영해 온디바이스 이진 모델(EfficientNet-B0)로
// 안면마비(Patient) vs 정상(Normal)을 보조 선별한다. 기존 SFGS 진단과 별개.
class ScreeningPage extends StatefulWidget {
  const ScreeningPage({super.key});

  @override
  State<ScreeningPage> createState() => _ScreeningPageState();
}

class _ScreeningPageState extends State<ScreeningPage> {
  final CameraProbeService _probeService = CameraProbeService();
  CameraController? _controller;
  bool _initializing = true;
  String? _cameraError;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppController>().clearScreening();
      _setupCamera();
    });
  }

  Future<void> _setupCamera() async {
    setState(() {
      _initializing = true;
      _cameraError = null;
    });

    final probe = await _probeService.probeDefaultCamera();
    if (!probe.success || probe.selectedCamera == null) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError = probe.message;
      });
      return;
    }

    try {
      final controller = CameraController(
        probe.selectedCamera!,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _initializing = false;
        _cameraError = '카메라 초기화 실패: $error';
      });
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _capturing) {
      return;
    }

    setState(() => _capturing = true);
    try {
      final file = await controller.takePicture();
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      await context.read<AppController>().analyzeScreening(bytes);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('촬영 실패: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _capturing = false);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();
    final stage = state.screeningStage;
    final result = state.screeningResult;
    final analyzing = stage == ScreeningStage.analyzing;

    return Scaffold(
      appBar: AppBar(title: const Text('AI 선별검사')),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFF0F4FF), Color(0xFFFAF8FF)],
          ),
        ),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const _IntroCard(),
            const SizedBox(height: 12),
            _buildCameraCard(),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: (_controller != null && !analyzing && !_capturing)
                  ? _capture
                  : null,
              icon: analyzing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.center_focus_strong_rounded),
              label: Text(analyzing ? '분석 중…' : '촬영하고 선별 분석'),
            ),
            if (result != null || stage == ScreeningStage.error) ...<Widget>[
              const SizedBox(height: 16),
              _buildResultSection(state),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCameraCard() {
    if (_initializing) {
      return const Card(
        child: SizedBox(
            height: 320, child: Center(child: CircularProgressIndicator())),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return Card(
        child: SizedBox(
          height: 320,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(Icons.no_photography_outlined,
                      size: 40, color: Color(0xFF98A2B3)),
                  const SizedBox(height: 10),
                  Text(
                    _cameraError ?? '카메라를 사용할 수 없습니다.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF475467)),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _setupCamera,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('다시 시도'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 460,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            CameraPreview(controller),
            IgnorePointer(
              child: Center(
                child: Container(
                  width: 220,
                  height: 300,
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.8), width: 2),
                    borderRadius: BorderRadius.circular(140),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '얼굴을 화면 가이드 안에 맞추고 무표정으로 촬영하세요.',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultSection(AppController state) {
    final stage = state.screeningStage;
    if (stage == ScreeningStage.error) {
      return _MessageCard(
        icon: Icons.wifi_off_rounded,
        color: const Color(0xFFB42318),
        title: '분석 실패',
        body: state.screeningMessage,
      );
    }

    final result = state.screeningResult;
    if (result == null) {
      return const SizedBox.shrink();
    }

    if (!result.available) {
      return _UnavailableCard(result: result);
    }

    return _ScreeningResultCard(result: result);
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFEFF4FF),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: const <Widget>[
                Icon(Icons.auto_awesome_rounded, color: Color(0xFF3538CD)),
                SizedBox(width: 8),
                Text('AI 보조 선별',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              '정면 사진 1장으로 안면마비 의심 여부를 빠르게 선별합니다. '
              'SFGS 정밀 진단과 별개의 보조 도구이며, 결과는 의학적 진단이 아닙니다.',
              style: TextStyle(color: Color(0xFF475467), height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScreeningResultCard extends StatelessWidget {
  const _ScreeningResultCard({required this.result});

  final ScreeningResult result;

  @override
  Widget build(BuildContext context) {
    final isPatient = result.isPatient;
    final color = isPatient ? const Color(0xFFB54708) : const Color(0xFF008A73);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.5)),
      ),
      color: color.withValues(alpha: 0.06),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                    isPatient
                        ? Icons.warning_amber_rounded
                        : Icons.verified_rounded,
                    color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.labelKo ?? (isPatient ? '안면마비 의심 소견' : '정상 소견'),
                    style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: color),
                  ),
                ),
                if (result.isStub)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF98A2B3).withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text('STUB',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _ProbBar(
              label: '안면마비 의심 모델 점수',
              value: result.probPatient,
              color: const Color(0xFFB54708),
            ),
            const SizedBox(height: 10),
            _ProbBar(
              label: '정상 모델 점수',
              value: result.probNormal,
              color: const Color(0xFF008A73),
            ),
            const SizedBox(height: 14),
            Text(result.advice,
                style:
                    const TextStyle(fontWeight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 10),
            if (result.isStub)
              const Text(
                '※ 현재 더미(stub) 응답입니다. 실제 모델이 배포되면 자동으로 대체됩니다.',
                style: TextStyle(fontSize: 12, color: Color(0xFFB42318)),
              ),
            if (result.disclaimer.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  result.disclaimer,
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF98A2B3), height: 1.4),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UnavailableCard extends StatelessWidget {
  const _UnavailableCard({required this.result});

  final ScreeningResult result;

  @override
  Widget build(BuildContext context) {
    return _MessageCard(
      icon: Icons.cloud_off_rounded,
      color: const Color(0xFF475467),
      title: '선별 모델 미배포',
      body: result.message ?? '모델이 아직 배포되지 않았습니다.',
      footer:
          result.missing.isEmpty ? null : '누락: ${result.missing.join(', ')}',
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.footer,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Text(title,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ],
            ),
            const SizedBox(height: 8),
            Text(body,
                style: const TextStyle(color: Color(0xFF475467), height: 1.4)),
            if (footer != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(footer!,
                  style:
                      const TextStyle(fontSize: 12, color: Color(0xFF98A2B3))),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProbBar extends StatelessWidget {
  const _ProbBar(
      {required this.label, required this.value, required this.color});

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: Text(label)),
            Text(_formatModelScore(value),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 9,
            color: color,
            backgroundColor: color.withValues(alpha: 0.14),
          ),
        ),
      ],
    );
  }
}

String _formatModelScore(double value) {
  final clamped = value.clamp(0.0, 1.0);
  if (clamped >= 0.9995) {
    return '>99.9점';
  }
  if (clamped <= 0.0005) {
    return '<0.1점';
  }
  return '${(clamped * 100).toStringAsFixed(1)}점';
}
