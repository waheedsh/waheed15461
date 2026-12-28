import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/screens/payment_submitted_screen.dart';

void main() {
  testWidgets('shows submitted payment details and disables missing contact',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentSubmittedScreen(
          bookingId: 'booking-123',
          hallName: 'Samana Wedding Hall',
          customerName: 'Test Customer',
          eventDate: DateTime(2026, 12, 20),
          paymentAmount: 100000,
          paymentMethod: 'Easypaisa',
          ownerWhatsapp: Future<String>.value(''),
          transactionReference: 'TXN-456',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Contact Hall Owner'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Payment Submitted Successfully'), findsOneWidget);
    expect(find.text('booking-123'), findsOneWidget);
    expect(find.text('Test Customer'), findsOneWidget);
    expect(find.text('Samana Wedding Hall'), findsOneWidget);
    expect(find.text('Pending Verification'), findsOneWidget);
    expect(find.text('TXN-456'), findsOneWidget);
    expect(find.text('Contact Hall Owner'), findsOneWidget);
    expect(
      find.text('The hall owner has not added a WhatsApp contact number yet.'),
      findsOneWidget,
    );
    final whatsappButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Contact Owner on WhatsApp'),
    );
    expect(whatsappButton.onPressed, isNull);
  });

  testWidgets('displays the selected hall owner contact', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentSubmittedScreen(
          bookingId: 'booking-456',
          hallName: 'Anfal Marriage Hall',
          customerName: 'Another Customer',
          eventDate: DateTime(2026, 12, 21),
          paymentAmount: 75000,
          paymentMethod: 'JazzCash',
          ownerWhatsapp: Future<String>.value('+971 50 123 4567'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Contact Hall Owner'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('+971501234567'), findsOneWidget);
    final whatsappButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Contact Owner on WhatsApp'),
    );
    expect(whatsappButton.onPressed, isNotNull);
  });
}
