import 'package:face_rehab_mobile/app.dart';
import 'package:face_rehab_mobile/core/models/app_models.dart';
import 'package:face_rehab_mobile/core/models/vision_models.dart';
import 'package:face_rehab_mobile/core/theme/app_theme.dart';
import 'package:face_rehab_mobile/state/app_controller.dart';
import 'package:face_rehab_mobile/ui/screens/history/history_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('app renders root gate', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppController(),
        child: const FaceRehabApp(),
      ),
    );

    expect(find.byType(FaceRehabApp), findsOneWidget);
  });

  testWidgets('history page renders records dashboard',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = AppController();
    final now = DateTime.now().millisecondsSinceEpoch;

    controller.diagnosisRecords.add(
      DiagnosisRecord(
        id: 'diag-test',
        createdAtMs: now,
        exercise: ExerciseType.openMouthSmile,
        avgScore: 0.82,
        avgSymmetry: 0.74,
        sampleCount: 24,
        stageScores: const <DiagnosisStageScore>[
          DiagnosisStageScore(
            id: 'open_mouth_smile',
            label: '입벌리고 미소',
            avgScore: 0.82,
            avgSymmetry: 0.74,
            sampleCount: 24,
          ),
        ],
      ),
    );
    controller.selfRecords.add(
      SelfAssessmentRecord(
        id: 'self-test',
        createdAtMs: now,
        totalScore: 7,
        severityLabel: '경도',
        answers: const <String, int>{'face_eye': 1},
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AppController>.value(
        value: controller,
        child: MaterialApp(
          theme: AppTheme.build(),
          home: const HistoryPage(),
        ),
      ),
    );

    expect(find.text('기록 관리'), findsOneWidget);
    expect(find.text('운영 요약'), findsOneWidget);
    expect(find.text('최근 활동'), findsOneWidget);
    expect(find.textContaining('SFGS 진단'), findsOneWidget);
    expect(find.textContaining('FaCE 자가기록'), findsOneWidget);
  });
}
