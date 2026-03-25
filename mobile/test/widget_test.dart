import 'package:face_rehab_mobile/app.dart';
import 'package:face_rehab_mobile/state/app_controller.dart';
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
}
