import 'package:flutter/material.dart';

import '../models/booking_model.dart';
import '../screens/customer/booking_details_screen.dart';
import '../screens/payment_screen.dart';
import '../utils/hall_image_resolver.dart';

class BookingCard extends StatelessWidget {
  const BookingCard({
    super.key,
    required this.booking,
    this.hallImageUrl,
    this.onPaymentFlowCompleted,
  });

  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _richPurple = Color(0xFF542080);
  static const Color _luxuryGold = Color(0xFFE7C46A);
  static const Color _softWhite = Color(0xFFFFFCFF);

  final BookingModel booking;
  final String? hallImageUrl;
  final VoidCallback? onPaymentFlowCompleted;

  Color get _statusColor {
    switch (booking.status.trim().toLowerCase()) {
      case 'approved':
      case 'confirmed':
        return const Color(0xFF258454);
      case 'pending':
        return const Color(0xFFB77917);
      case 'cancelled':
      case 'canceled':
      case 'rejected':
        return const Color(0xFFB84052);
      case 'completed':
        return _richPurple;
      default:
        return _richPurple;
    }
  }

  IconData get _statusIcon {
    switch (booking.status.trim().toLowerCase()) {
      case 'approved':
      case 'confirmed':
        return Icons.check_circle_rounded;
      case 'pending':
        return Icons.hourglass_top_rounded;
      case 'cancelled':
      case 'canceled':
        return Icons.cancel_rounded;
      case 'rejected':
        return Icons.block_rounded;
      case 'completed':
        return Icons.verified_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  Color get _paymentStatusColor {
    switch (booking.paymentStatus.trim().toLowerCase()) {
      case 'paid':
      case 'success':
      case 'verified':
        return const Color(0xFF258454);
      case 'verification pending':
      case 'pending_verification':
        return const Color(0xFFB77917);
      case 'rejected':
      case 'failed':
        return const Color(0xFFB84052);
      default:
        return const Color(0xFF716B78);
    }
  }

  String get _paymentStatusLabel {
    switch (booking.paymentStatus.trim().toLowerCase()) {
      case 'paid':
      case 'success':
      case 'verified':
        return 'Payment Paid';
      case 'verification pending':
      case 'pending_verification':
        return 'Verification Pending';
      case 'rejected':
      case 'failed':
        return 'Payment Rejected';
      default:
        return 'Payment Unpaid';
    }
  }

  bool get _canPay {
    final status = booking.status.trim().toLowerCase();
    final paymentStatus = booking.paymentStatus.trim().toLowerCase();
    return status == 'approved' &&
        const {'unpaid', 'pending', 'rejected', 'failed'}
            .contains(paymentStatus);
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

  String _formatPrice(int price) {
    return 'Rs. ${price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]},',
        )}';
  }

  Future<void> _openDetails(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingDetailsScreen(booking: booking),
      ),
    );
  }

  Future<void> _openPayment(BuildContext context) async {
    if (!_canPay) return;
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentScreen(
          bookingId: booking.bookingId,
          ownerId: booking.ownerId,
          hallId: booking.hallId,
          hallName: booking.hallName,
          customerName: booking.customerName,
          customerPhone: booking.phone,
          eventDate: booking.bookingDate,
          totalAmount: booking.totalPrice.toDouble(),
          paymentStatus: booking.paymentStatus,
          hallImageUrl: hallImageUrl,
          guestCount: booking.guests,
          packageName: booking.packageName,
        ),
      ),
    );
    if (submitted == true) {
      onPaymentFlowCompleted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 820;
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(wide ? 10 : 13),
          decoration: BoxDecoration(
            color: _softWhite,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _luxuryGold.withValues(alpha: 0.78)),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.065),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: wide ? _buildWideCard(context) : _buildCompactCard(context),
        );
      },
    );
  }

  Widget _buildWideCard(BuildContext context) {
    return Row(
      children: [
        _buildHallImage(width: 218, height: 126),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHallName(),
              const SizedBox(height: 3),
              _buildBookingId(),
              const SizedBox(height: 13),
              Wrap(
                spacing: 22,
                runSpacing: 10,
                children: [
                  _buildDetail(
                    Icons.calendar_month_rounded,
                    'Event Date',
                    _formatDate(booking.bookingDate),
                  ),
                  _buildDetail(
                    Icons.groups_rounded,
                    'Guests',
                    '${booking.guests} Guests',
                  ),
                  _buildDetail(
                    Icons.celebration_rounded,
                    'Event Type',
                    booking.eventType,
                  ),
                  _buildDetail(
                    Icons.layers_rounded,
                    'Package',
                    booking.packageName,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Container(
          width: 1,
          height: 102,
          color: _richPurple.withValues(alpha: 0.14),
        ),
        const SizedBox(width: 14),
        SizedBox(
          width: 154,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildStatusChip(),
              const SizedBox(height: 7),
              _buildPaymentStatusChip(),
              if (_canPay) ...[
                const SizedBox(height: 8),
                _buildPayButton(context),
              ],
              const SizedBox(height: 8),
              _buildDetailsButton(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactCard(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHallImage(
              width: 108,
              height: 94,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHallName(),
                  const SizedBox(height: 5),
                  _buildBookingId(),
                  const SizedBox(height: 9),
                  _buildStatusChip(),
                  const SizedBox(height: 6),
                  _buildPaymentStatusChip(),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            _buildDetail(
              Icons.calendar_month_rounded,
              'Event Date',
              _formatDate(booking.bookingDate),
            ),
            _buildDetail(
              Icons.groups_rounded,
              'Guests',
              '${booking.guests} Guests',
            ),
            _buildDetail(
              Icons.celebration_rounded,
              'Event Type',
              booking.eventType,
            ),
            _buildDetail(
              Icons.layers_rounded,
              'Package',
              booking.packageName,
            ),
          ],
        ),
        const SizedBox(height: 13),
        Row(
          children: [
            Expanded(
              child: Text(
                _formatPrice(booking.totalPrice),
                style: const TextStyle(
                  color: _deepPurple,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (_canPay) ...[
              _buildPayButton(context, compact: true),
              const SizedBox(width: 8),
            ],
            _buildDetailsButton(context, compact: true),
          ],
        ),
      ],
    );
  }

  Widget _buildHallImage({required double width, required double height}) {
    final imagePath = resolveHallImage(
      booking.hallName,
      imageUrl: hallImageUrl,
    );
    final Widget image;
    if (imagePath.isEmpty) {
      image = _hallImagePlaceholder();
    } else if (imagePath.startsWith('assets/')) {
      image = Image.asset(
        imagePath,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _hallImagePlaceholder(),
      );
    } else {
      image = Image.network(
        imagePath,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _hallImagePlaceholder(),
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              _hallImagePlaceholder(),
              const Center(
                child: CircularProgressIndicator(
                  color: _luxuryGold,
                  strokeWidth: 2,
                ),
              ),
            ],
          );
        },
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: SizedBox(
        width: width,
        height: height,
        child: image,
      ),
    );
  }

  Widget _hallImagePlaceholder() {
    return Container(
      color: _deepPurple,
      alignment: Alignment.center,
      child: const Icon(
        Icons.account_balance_rounded,
        color: _luxuryGold,
        size: 32,
      ),
    );
  }

  Widget _buildHallName() {
    return Text(
      booking.hallName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: _deepPurple,
        fontSize: 18,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _buildBookingId() {
    return SelectableText(
      'Booking ID: ${booking.bookingId}',
      maxLines: 1,
      style: TextStyle(
        color: _richPurple.withValues(alpha: 0.75),
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildDetail(IconData icon, String label, String value) {
    return SizedBox(
      width: 126,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: _richPurple),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _richPurple.withValues(alpha: 0.72),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF24172C),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip() {
    final color = _statusColor;
    return Container(
      constraints: const BoxConstraints(minWidth: 102),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(_statusIcon, color: color, size: 16),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              booking.status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentStatusChip() {
    final color = _paymentStatusColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(
        _paymentStatusLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildPayButton(BuildContext context, {bool compact = false}) {
    return SizedBox(
      height: compact ? 38 : 36,
      width: compact ? null : double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _openPayment(context),
        icon: const Icon(Icons.payment_rounded, size: 16),
        label: const Text('Pay Now'),
        style: ElevatedButton.styleFrom(
          backgroundColor: _richPurple,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          textStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsButton(BuildContext context, {bool compact = false}) {
    return SizedBox(
      height: compact ? 38 : 36,
      width: compact ? null : double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _openDetails(context),
        icon: const Icon(Icons.visibility_rounded, size: 15),
        label: const Text('View Details'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _richPurple,
          side: BorderSide(color: _richPurple.withValues(alpha: 0.55)),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          textStyle: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
