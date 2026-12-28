import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/hall_service.dart';
import '../widgets/whatsapp_icon.dart';

class PaymentSubmittedScreen extends StatefulWidget {
  const PaymentSubmittedScreen({
    super.key,
    required this.bookingId,
    required this.hallName,
    required this.customerName,
    required this.eventDate,
    required this.paymentAmount,
    required this.paymentMethod,
    required this.ownerWhatsapp,
    this.transactionReference = '',
  });

  final String bookingId;
  final String hallName;
  final String customerName;
  final DateTime eventDate;
  final double paymentAmount;
  final String paymentMethod;
  final Future<String> ownerWhatsapp;
  final String transactionReference;

  @override
  State<PaymentSubmittedScreen> createState() => _PaymentSubmittedScreenState();
}

class _PaymentSubmittedScreenState extends State<PaymentSubmittedScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _purple = Color(0xFF542080);

  bool _isOpeningWhatsApp = false;

  String _formatAmount(double amount) {
    return 'Rs. ${amount.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]},',
        )}';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day.toString().padLeft(2, '0')} '
        '${months[date.month - 1]} ${date.year}';
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? const Color(0xFFB63A4A) : _deepPurple,
      ),
    );
  }

  Future<void> _messageOwner(String phoneNumber) async {
    if (_isOpeningWhatsApp) return;
    late final String normalizedNumber;
    try {
      normalizedNumber = HallService.normalizeWhatsappNumber(phoneNumber);
    } on ArgumentError {
      _showMessage(
        'The hall owner has not added a WhatsApp contact number yet.',
        error: true,
      );
      return;
    }

    final message = [
      'Assalamualaikum, I have submitted my payment for my wedding hall booking. Please verify my payment.',
      '',
      'Booking ID: ${widget.bookingId}',
      'Customer Name: ${widget.customerName}',
      'Wedding Hall: ${widget.hallName}',
      'Payment Amount: ${_formatAmount(widget.paymentAmount)}',
      'Payment Method: ${widget.paymentMethod}',
      'Event Date: ${_formatDate(widget.eventDate)}',
    ].join('\n');
    final uri = Uri.https(
      'wa.me',
      '/${normalizedNumber.substring(1)}',
      {'text': message},
    );

    setState(() => _isOpeningWhatsApp = true);
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        _showMessage(
          'Could not open WhatsApp. Install WhatsApp or try again from a browser.',
          error: true,
        );
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Could not open WhatsApp: $error',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isOpeningWhatsApp = false);
    }
  }

  Widget _detail(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF777080),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: _deepPurple,
                fontSize: bold ? 14 : 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _submittedCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: const Color(0xFFE7C46A).withValues(alpha: .7)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: .07),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 72,
            width: 72,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5EC),
              borderRadius: BorderRadius.circular(40),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF23834F),
              size: 46,
            ),
          ),
          const SizedBox(height: 15),
          const Text(
            'Payment Submitted Successfully',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _deepPurple,
              fontSize: 21,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Your payment details are sent for owner verification. Payment is not confirmed until the owner checks the transfer.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF686171),
              height: 1.45,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 19),
          const Divider(height: 1),
          const SizedBox(height: 10),
          _detail('Booking ID', widget.bookingId),
          _detail('Customer name', widget.customerName),
          _detail('Wedding hall', widget.hallName),
          _detail('Payment amount', _formatAmount(widget.paymentAmount),
              bold: true),
          _detail('Payment method', widget.paymentMethod),
          _detail('Event date', _formatDate(widget.eventDate)),
          _detail('Payment status', 'Pending Verification', bold: true),
          if (widget.transactionReference.trim().isNotEmpty)
            _detail(
                'Transaction reference', widget.transactionReference.trim()),
        ],
      ),
    );
  }

  Widget _ownerContact(Future<String> future) {
    return FutureBuilder<String>(
      future: future,
      builder: (context, snapshot) {
        final number = snapshot.data?.trim() ?? '';
        String? normalizedNumber;
        if (number.isNotEmpty) {
          try {
            normalizedNumber = HallService.normalizeWhatsappNumber(number);
          } on ArgumentError {
            normalizedNumber = null;
          }
        }
        final isValid = normalizedNumber != null;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE8E1ED)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Contact Hall Owner',
                style: TextStyle(
                  color: _deepPurple,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 9),
              if (snapshot.connectionState == ConnectionState.waiting)
                const LinearProgressIndicator(color: _purple)
              else if (snapshot.hasError)
                const Text(
                  'Could not load the owner contact. Check your internet connection and return to the booking to try again.',
                  style: TextStyle(
                    color: Color(0xFF9A5A10),
                    height: 1.4,
                    fontSize: 12,
                  ),
                )
              else if (!isValid)
                const Text(
                  'The hall owner has not added a WhatsApp contact number yet.',
                  style: TextStyle(
                    color: Color(0xFF777080),
                    height: 1.4,
                    fontSize: 12,
                  ),
                )
              else
                Text(
                  normalizedNumber,
                  style: const TextStyle(
                    color: _deepPurple,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .3,
                  ),
                ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isValid && !_isOpeningWhatsApp
                      ? () => _messageOwner(normalizedNumber!)
                      : null,
                  icon: _isOpeningWhatsApp
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const WhatsAppIcon(),
                  label: Text(
                    _isOpeningWhatsApp
                        ? 'Opening WhatsApp...'
                        : 'Contact Owner on WhatsApp',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF168A5B),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        const Color(0xFF168A5B).withValues(alpha: .35),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6FA),
      appBar: AppBar(
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
        title: const Text(
          'Payment Submitted',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _submittedCard(),
                const SizedBox(height: 14),
                _ownerContact(widget.ownerWhatsapp),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
