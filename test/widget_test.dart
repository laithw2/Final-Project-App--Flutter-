import 'package:flutter_test/flutter_test.dart';

import 'package:final_project/main.dart';

void main() {
  testWidgets('Login screen renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // Verify login screen elements are present
    expect(find.text('Salamtak'), findsOneWidget);
    expect(find.text('Secure Portal Access'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });
}
