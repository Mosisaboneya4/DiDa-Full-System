import 'package:admin_phone/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App builds the login page', (WidgetTester tester) async {
    await tester.pumpWidget(const AdminPhoneApp());

    expect(find.text('DiDa Admin'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });
}
