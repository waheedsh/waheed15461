import 'package:flutter_test/flutter_test.dart';

import 'package:smart_wedding_hall/main.dart';

void main() {
  testWidgets('app starts and renders splash screen text', (tester) async {
    await tester.pumpWidget(const SmartWeddingHallApp());

    expect(find.text('Smart Wedding Hall'), findsOneWidget);
    expect(find.text('Management & Booking System'), findsOneWidget);
  });
}
