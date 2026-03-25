import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../state/app_controller.dart';

class CameraDiscoveryPage extends StatefulWidget {
  const CameraDiscoveryPage({super.key});

  @override
  State<CameraDiscoveryPage> createState() => _CameraDiscoveryPageState();
}

class _CameraDiscoveryPageState extends State<CameraDiscoveryPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppController>().refreshCameraDiscovery();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();

    return Scaffold(
      appBar: AppBar(title: const Text('카메라 탐색')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('자동 인식 실패 시 수동 선택', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(state.cameraStatusMessage),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      OutlinedButton.icon(
                        onPressed: state.refreshCameraDiscovery,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('다시 탐색'),
                      ),
                      FilledButton.tonal(
                        onPressed: () {
                          state.enableFallbackCameraMode();
                          Navigator.pop(context);
                        },
                        child: const Text('Fallback 모드 사용'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (state.discoveredCameras.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('탐색된 카메라가 없습니다. 권한/장치 연결을 확인한 뒤 다시 시도해주세요.'),
              ),
            )
          else
            ...state.discoveredCameras.map((camera) {
              return Card(
                child: ListTile(
                  title: Text(camera.name),
                  subtitle: Text(camera.lensDirection.name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    state.selectCamera(camera);
                    Navigator.pop(context);
                  },
                ),
              );
            }),
        ],
      ),
    );
  }
}
