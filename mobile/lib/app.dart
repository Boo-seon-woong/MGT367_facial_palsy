import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'state/app_controller.dart';
import 'ui/screens/auth/auth_page.dart';
import 'ui/screens/auth/verify_email_page.dart';
import 'ui/screens/clinical/clinical_result_page.dart';
import 'ui/screens/diagnosis/camera_discovery_page.dart';
import 'ui/screens/diagnosis/face_diagnosis_page.dart';
import 'ui/screens/history/history_page.dart';
import 'ui/screens/main/main_menu_page.dart';
import 'ui/screens/screening/screening_page.dart';
import 'ui/screens/self_record/self_record_page.dart';
import 'ui/screens/triage/triage_intake_page.dart';

class FaceRehabApp extends StatelessWidget {
  const FaceRehabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Facial Palsy Recovery Studio',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      routes: <String, WidgetBuilder>{
        '/diagnosis': (_) => const FaceDiagnosisPage(),
        '/screening': (_) => const ScreeningPage(),
        '/camera-discovery': (_) => const CameraDiscoveryPage(),
        '/self-record': (_) => const SelfRecordPage(),
        '/history': (_) => const HistoryPage(),
        '/triage': (_) => const TriageIntakePage(),
        '/clinical-result': (_) => const ClinicalResultPage(),
      },
      home: const _RootGate(),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppController>();

    switch (state.authStage) {
      case AuthStage.loading:
        return const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        );
      case AuthStage.unauthenticated:
        return const AuthPage();
      case AuthStage.awaitingVerification:
        return const VerifyEmailPage();
      case AuthStage.authenticated:
        return const MainMenuPage();
    }
  }
}
