import 'package:flutter_test/flutter_test.dart';
import 'package:returns_copilot/main.dart';

void main() {
  testWidgets('renders Returns Copilot dashboard', (tester) async {
    await tester.pumpWidget(const ReturnsCopilotApp());
    await tester.pumpAndSettle();

    expect(find.text('Returns Copilot'), findsWidgets);
    expect(find.text('Action needed'), findsOneWidget);
    expect(find.text('Never miss a return window again.'), findsOneWidget);
    expect(find.text('Gmail connected'), findsOneWidget);
  });
}
