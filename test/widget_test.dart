import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:auto_cell/main.dart';

void main() {
  testWidgets('Auto Cell smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: AutoCellApp()));

    // Initial pump
    await tester.pump();

    // Verify Auto Cell title appears
    expect(find.text('AUTO CELL'), findsOneWidget);

    // Flush the splash screen's navigation timer before the test ends.
    await tester.pump(const Duration(seconds: 3));
  });
}
