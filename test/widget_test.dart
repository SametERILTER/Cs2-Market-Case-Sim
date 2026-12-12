import 'package:flutter_test/flutter_test.dart';
import 'package:ornek/main.dart';

void main() {
  testWidgets('App loads test', (WidgetTester tester) async {
    await tester.pumpWidget(const CsgoApp());
    expect(find.text('CS2 Kasa Listesi & Açıcı'), findsOneWidget);
  });
}
