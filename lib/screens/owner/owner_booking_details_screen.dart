import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../models/booking_model.dart';
import '../../models/hall_model.dart';
import '../../services/booking_service.dart';
import '../../services/hall_service.dart';
import 'commission_payment_screen.dart';

class OwnerBookingDetailsScreen extends StatefulWidget {
  final BookingModel booking;

  const OwnerBookingDetailsScreen({
    super.key,
    required this.booking,
  });

  @override
  State<OwnerBookingDetailsScreen> createState() =>
      _OwnerBookingDetailsScreenState();
}

class _OwnerBookingDetailsScreenState extends State<OwnerBookingDetailsScreen> {
  final BookingService _bookingService = BookingService();
  final HallService _hallService = HallService();

  bool _isUpdating = false;
  bool _isLoadingHall = true;
  HallModel? _hall;
  String? _hallLoadError;

  static const Color _darkPurple = Color(0xFF2D084B);
  static const Color _royalPurple = Color(0xFF542080);
  static const Color _gold = Color(0xFFE7C46A);

  @override
  void initState() {
    super.initState();
    _loadHall();
  }

  Future<void> _loadHall() async {
    final hallId = widget.booking.hallId.trim();
    if (hallId.isEmpty) {
      _isLoadingHall = false;
      return;
    }

    try {
      final hall = await _hallService.getHallById(hallId);
      if (!mounted) return;

      setState(() {
        _hall = hall;
        _isLoadingHall = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _hallLoadError = error.toString();
        _isLoadingHall = false;
      });
    }
  }

  String get _hallLocation {
    if (_isLoadingHall) return 'Loading hall location...';
    if (_hallLoadError != null) return 'Unable to load hall location';

    final parts = [
      _hall?.location.trim() ?? '',
      _hall?.city.trim() ?? '',
    ].where((part) => part.isNotEmpty).toList();

    return parts.isEmpty ? 'Location unavailable' : parts.join(', ');
  }

  String get _status => widget.booking.status.trim();

  bool get _isPending => _status.toLowerCase() == 'pending';

  bool get _isApproved =>
      _status.toLowerCase() == 'approved' ||
      _status.toLowerCase() == 'confirmed';

  bool get _isCompleted => _status.toLowerCase() == 'completed';

  bool get _isRejected => _status.toLowerCase() == 'rejected';

  bool get _isCancelled => _status.toLowerCase() == 'cancelled';

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'confirmed':
        return const Color(0xFF16834A);

      case 'pending':
        return const Color(0xFFD18A18);

      case 'completed':
        return const Color(0xFF2585C5);

      case 'rejected':
        return const Color(0xFFD94343);

      case 'cancelled':
        return const Color(0xFF6B6472);

      default:
        return AppColors.primary;
    }
  }

  IconData _statusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'confirmed':
        return Icons.check_circle_rounded;

      case 'pending':
        return Icons.hourglass_top_rounded;

      case 'completed':
        return Icons.done_all_rounded;

      case 'rejected':
        return Icons.cancel_rounded;

      case 'cancelled':
        return Icons.block_rounded;

      default:
        return Icons.info_rounded;
    }
  }

  String _statusMessage() {
    switch (_status.toLowerCase()) {
      case 'pending':
        return 'This booking is waiting for your approval.';

      case 'approved':
      case 'confirmed':
        return 'This booking has been approved. You can mark it completed after the event.';

      case 'completed':
        return 'This event has been completed.';

      case 'rejected':
        return 'This booking request has been rejected.';

      case 'cancelled':
        return 'This booking has been cancelled by the customer.';

      default:
        return 'Booking status information.';
    }
  }

  String _formatDate(DateTime date) {
    const months = <String>[
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatPrice(int price) {
    return 'Rs. ${price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match.group(1)},',
        )}';
  }

  String _formatCurrency(num value) {
    final amount = value.toDouble();
    return 'Rs. ${amount.toStringAsFixed(amount.truncateToDouble() == amount ? 0 : 2).replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match.group(1)},',
        )}';
  }

  // ============================================================
  // UPDATE BOOKING STATUS
  // ============================================================

  Future<void> _updateBookingStatus({
    required String newStatus,
    required String title,
    required String message,
  }) async {
    if (_isUpdating) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() {
      _isUpdating = true;
    });

    try {
      await _bookingService.updateBookingStatus(
        bookingId: widget.booking.id,
        status: newStatus,
      );

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            icon: const Icon(
              Icons.check_circle_rounded,
              color: Colors.green,
              size: 52,
            ),
            title: const Text('Success'),
            content: Text(
              'Booking status has been changed to $newStatus.',
              textAlign: TextAlign.center,
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('OK'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst(
                  'Exception: ',
                  '',
                ),
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 22,
            decoration: BoxDecoration(
              color: _gold,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              color: _darkPurple,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // INFO CARD
  // ============================================================

  Widget _infoCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _gold.withValues(alpha: 0.30),
        ),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _royalPurple.withValues(alpha: 0.14),
                  _gold.withValues(alpha: 0.16),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: _gold.withValues(alpha: 0.30),
              ),
            ),
            child: Icon(
              icon,
              color: _royalPurple,
              size: 27,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: _royalPurple.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value.isEmpty ? 'Not provided' : value,
                  style: const TextStyle(
                    color: _darkPurple,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoGrid(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680 ? 2 : 1;
        const spacing = 14.0;
        final cardWidth =
            (constraints.maxWidth - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: cards
              .map(
                (card) => SizedBox(
                  width: cardWidth,
                  child: card,
                ),
              )
              .toList(),
        );
      },
    );
  }

  // ============================================================
  // STATUS CARD
  // ============================================================

  Widget _buildStatusCard() {
    final color = _statusColor(_status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      margin: const EdgeInsets.only(
        bottom: 30,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.12),
            Colors.white,
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: color.withValues(alpha: 0.30),
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: 0.12,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _gold.withValues(alpha: 0.55),
              ),
            ),
            child: Icon(
              _statusIcon(_status),
              color: color,
              size: 30,
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _status,
                  style: TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _statusMessage(),
                  style: TextStyle(
                    color: _darkPurple.withValues(alpha: 0.78),
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOOKING ACTION BUTTONS
  // ============================================================

  Widget _buildActionButtons() {
    if (_isUpdating) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    // Pending → Reject / Approve
    if (_isPending) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                _updateBookingStatus(
                  newStatus: 'Rejected',
                  title: 'Reject Booking?',
                  message:
                      'Are you sure you want to reject this booking request?',
                );
              },
              icon: const Icon(
                Icons.close_rounded,
              ),
              label: const Text('Reject'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
                side: const BorderSide(
                  color: Colors.red,
                  width: 1.4,
                ),
                minimumSize: const Size(
                  double.infinity,
                  56,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () {
                _updateBookingStatus(
                  newStatus: 'Approved',
                  title: 'Approve Booking?',
                  message:
                      'Are you sure you want to approve this booking request?',
                );
              },
              icon: const Icon(
                Icons.check_rounded,
              ),
              label: const Text('Approve'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                minimumSize: const Size(
                  double.infinity,
                  56,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Approved → Mark Completed
    if (_status.toLowerCase() == 'confirmed' &&
        widget.booking.paymentStatus.toLowerCase() == 'paid') {
      return SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: () {
            _updateBookingStatus(
              newStatus: 'Completed',
              title: 'Complete Booking?',
              message: 'Are you sure the wedding event has been completed?',
            );
          },
          icon: const Icon(
            Icons.done_all_rounded,
          ),
          label: const Text(
            'Mark as Completed',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            minimumSize: const Size(
              double.infinity,
              56,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      );
    }

    // Completed / Rejected / Cancelled
    return const SizedBox.shrink();
  }

  // ============================================================
  // PAYMENT INFORMATION
  // ============================================================

  Widget _buildPaymentInformation() {
    final paymentStatus = widget.booking.paymentStatus.trim();
    final hallPrice = widget.booking.hallPrice.trim();

    final bool paid = paymentStatus.toLowerCase() == 'paid';
    final paymentLabel =
        paymentStatus.isEmpty ? 'Not available' : paymentStatus;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3B155E), Color(0xFF2D084B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _gold.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 500;
              final paymentIcon = Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  Icons.payments_rounded,
                  color: _gold,
                  size: 28,
                ),
              );
              final amount = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Booking Amount',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _formatPrice(widget.booking.totalPrice),
                    style: const TextStyle(
                      color: Color(0xFFE4C8FF),
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              );
              final statusBadge = Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: paid
                      ? const Color(0xFF16834A).withValues(alpha: 0.20)
                      : const Color(0xFFD18A18).withValues(alpha: 0.20),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: paid
                        ? const Color(0xFF80D6A4)
                        : const Color(0xFFFFD28A),
                  ),
                ),
                child: Text(
                  paymentLabel,
                  style: TextStyle(
                    color: paid
                        ? const Color(0xFF9AF0BC)
                        : const Color(0xFFFFD28A),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (compact) ...[
                    Row(
                      children: [
                        paymentIcon,
                        const SizedBox(width: 14),
                        Expanded(child: amount),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: statusBadge,
                    ),
                  ] else
                    Row(
                      children: [
                        paymentIcon,
                        const SizedBox(width: 16),
                        Expanded(child: amount),
                        statusBadge,
                      ],
                    ),
                  if (hallPrice.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.18),
                      height: 1,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(
                          Icons.account_balance_wallet_rounded,
                          color: _gold,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Hall price',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        Flexible(
                          child: Text(
                            hallPrice,
                            textAlign: TextAlign.end,
                            style: const TextStyle(
                              color: Color(0xFFE4C8FF),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCommissionBreakdown() {
    if (widget.booking.paymentStatus.trim().toLowerCase() != 'paid') {
      return const SizedBox.shrink();
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('commissions')
          .doc(widget.booking.bookingId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                  'Unable to load the commission breakdown: ${snapshot.error}'),
            ),
          );
        }
        final data = snapshot.data?.data();
        if (data == null) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'The verified payment breakdown is being prepared.',
              ),
            ),
          );
        }

        final totalPaise = (data['totalBookingAmountPaise'] as num?)?.toInt() ??
            (((data['totalBookingAmount'] ?? data['bookingAmount'] ?? 0)
                        as num) *
                    100)
                .round();
        final ownerSharePaise = (data['ownerSharePaise'] as num?)?.toInt() ??
            ((data['ownerShare'] as num? ?? 0) * 100).round();
        final commissionPaise =
            (data['commissionAmountPaise'] as num?)?.toInt() ??
                ((data['commissionAmount'] as num? ?? 0) * 100).round();
        final receivedPaise =
            (data['receivedAmountPaise'] as num?)?.toInt() ?? 0;
        final amountDuePaise =
            (commissionPaise - receivedPaise).clamp(0, commissionPaise).toInt();
        final hasPendingSettlement =
            (data['pendingSettlementId'] ?? '').toString().isNotEmpty;
        final status = (data['status'] ?? 'pending').toString();
        final statusLabel = status == 'received'
            ? 'Paid / Received'
            : status == 'submitted'
                ? 'Pending Verification'
                : receivedPaise > 0
                    ? 'Partially Received'
                    : 'Commission Due';

        return Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Payment Breakdown',
                  style: TextStyle(
                    color: _darkPurple,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                _infoCard(
                  icon: Icons.receipt_long_rounded,
                  label: 'Booking ID',
                  value: widget.booking.bookingId,
                ),
                _infoCard(
                  icon: Icons.person_rounded,
                  label: 'Customer Name',
                  value: widget.booking.customerName,
                ),
                _infoCard(
                  icon: Icons.location_city_rounded,
                  label: 'Wedding Hall Name',
                  value: widget.booking.hallName,
                ),
                _infoCard(
                  icon: Icons.payments_rounded,
                  label: 'Total Booking Amount',
                  value: _formatCurrency(totalPaise / 100),
                ),
                _infoCard(
                  icon: Icons.account_balance_wallet_rounded,
                  label: 'Owner Share (97%)',
                  value: _formatCurrency(ownerSharePaise / 100),
                ),
                _infoCard(
                  icon: Icons.account_balance_rounded,
                  label: 'Platform Commission (3%)',
                  value: _formatCurrency(commissionPaise / 100),
                ),
                _infoCard(
                  icon: Icons.verified_user_rounded,
                  label: 'Customer Payment Status',
                  value: 'Paid / Verified',
                ),
                _infoCard(
                  icon: Icons.schedule_rounded,
                  label: 'Commission Settlement Status',
                  value: statusLabel,
                ),
                if (amountDuePaise > 0 && !hasPendingSettlement) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => CommissionPaymentScreen(
                              commissionId: snapshot.data!.id,
                              commission: data,
                              amountDuePaise: amountDuePaise,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.account_balance_wallet_outlined),
                      label: const Text('Pay Commission to Admin'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _royalPurple,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
                const Text(
                  'Commission is settled separately. No automatic transfer or payment gateway split is performed.',
                  style: TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBookingHeader(BookingModel booking) {
    final statusColor = _statusColor(_status);
    final customerName = booking.customerName.trim().isEmpty
        ? 'Customer'
        : booking.customerName.trim();

    final statusBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: statusColor.withValues(alpha: 0.75)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(_status), color: _gold, size: 17),
          const SizedBox(width: 7),
          Text(
            _status,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );

    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'BOOKING REQUEST',
          style: TextStyle(
            color: _gold,
            fontSize: 11,
            letterSpacing: 1.6,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          customerName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          booking.hallName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            const Icon(
              Icons.location_on_rounded,
              color: Color(0xFFFFD66E),
              size: 17,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                _hallLocation,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        final leadingIcon = Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: _gold.withValues(alpha: 0.60)),
          ),
          child: const Icon(
            Icons.calendar_month_rounded,
            color: Colors.white,
            size: 33,
          ),
        );

        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 20 : 28),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF713DAF),
                Color(0xFF4A207A),
                Color(0xFF2D084B),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: _gold.withValues(alpha: 0.75),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: _darkPurple.withValues(alpha: 0.18),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        leadingIcon,
                        const Spacer(),
                        statusBadge,
                      ],
                    ),
                    const SizedBox(height: 18),
                    identity,
                  ],
                )
              : Row(
                  children: [
                    leadingIcon,
                    const SizedBox(width: 20),
                    Expanded(child: identity),
                    const SizedBox(width: 16),
                    statusBadge,
                  ],
                ),
        );
      },
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6FA),
      appBar: AppBar(
        backgroundColor: _darkPurple,
        elevation: 2,
        shadowColor: _darkPurple.withValues(alpha: 0.20),
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: _gold,
          ),
        ),
        title: const Text(
          'Booking Details',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (
            context,
            constraints,
          ) {
            final horizontalPadding = constraints.maxWidth >= 1100
                ? 32.0
                : constraints.maxWidth >= 700
                    ? 24.0
                    : 16.0;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: 24,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ==================================================
                      // HEADER
                      // ==================================================

                      _buildBookingHeader(booking),

                      const SizedBox(height: 30),

                      // ==================================================
                      // BOOKING STATUS
                      // ==================================================

                      _sectionTitle(
                        'Booking Status',
                      ),

                      _buildStatusCard(),

                      // ==================================================
                      // CUSTOMER INFORMATION
                      // ==================================================

                      _sectionTitle(
                        'Customer Information',
                      ),

                      _infoGrid([
                        _infoCard(
                          icon: Icons.person_rounded,
                          label: 'Customer Name',
                          value: booking.customerName,
                        ),
                        _infoCard(
                          icon: Icons.phone_rounded,
                          label: 'Phone Number',
                          value: booking.phone,
                        ),
                        _infoCard(
                          icon: Icons.email_rounded,
                          label: 'Email Address',
                          value: booking.customerEmail,
                        ),
                      ]),

                      const SizedBox(height: 16),

                      // ==================================================
                      // EVENT INFORMATION
                      // ==================================================

                      _sectionTitle(
                        'Event Information',
                      ),

                      _infoGrid([
                        _infoCard(
                          icon: Icons.location_city_rounded,
                          label: 'Wedding Hall',
                          value: booking.hallName,
                        ),
                        _infoCard(
                          icon: Icons.location_on_rounded,
                          label: 'Hall Location',
                          value: _hallLocation,
                        ),
                        _infoCard(
                          icon: Icons.calendar_month_rounded,
                          label: 'Booking Date',
                          value: _formatDate(booking.bookingDate),
                        ),
                        _infoCard(
                          icon: Icons.celebration_rounded,
                          label: 'Event Type',
                          value: booking.eventType,
                        ),
                        if (booking.eventTime.isNotEmpty)
                          _infoCard(
                            icon: Icons.schedule_rounded,
                            label: 'Preferred Event Time',
                            value: booking.eventTime,
                          ),
                        _infoCard(
                          icon: Icons.groups_rounded,
                          label: 'Number of Guests',
                          value: '${booking.guests} Guests',
                        ),
                      ]),

                      const SizedBox(
                        height: 16,
                      ),

                      // ==================================================
                      // PACKAGE INFORMATION
                      // ==================================================

                      _sectionTitle(
                        'Package Information',
                      ),

                      _infoCard(
                        icon: Icons.inventory_2_rounded,
                        label: 'Selected Package',
                        value: booking.packageName,
                      ),

                      const SizedBox(
                        height: 16,
                      ),

                      // ==================================================
                      // PAYMENT INFORMATION
                      // ==================================================

                      _sectionTitle(
                        'Payment Information',
                      ),

                      _buildPaymentInformation(),

                      const SizedBox(
                        height: 8,
                      ),

                      _buildCommissionBreakdown(),

                      const SizedBox(
                        height: 8,
                      ),

                      // ==================================================
                      // BOOKING REFERENCE
                      // ==================================================

                      _sectionTitle(
                        'Booking Reference',
                      ),

                      _infoCard(
                        icon: Icons.confirmation_number_rounded,
                        label: 'Booking ID',
                        value: booking.bookingId,
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      // ==================================================
                      // APPROVE / REJECT / COMPLETED
                      // ==================================================

                      _buildActionButtons(),

                      const SizedBox(
                        height: 20,
                      ),

                      // ==================================================
                      // INFORMATION MESSAGE
                      // ==================================================

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(
                          18,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(
                            alpha: 0.06,
                          ),
                          borderRadius: BorderRadius.circular(
                            18,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: AppColors.primary,
                            ),
                            const SizedBox(
                              width: 12,
                            ),
                            Expanded(
                              child: Text(
                                _isPending
                                    ? 'Please review the customer and event information carefully before approving or rejecting the booking.'
                                    : _isApproved
                                        ? 'After the wedding event is finished, use "Mark as Completed" to complete this booking.'
                                        : _isCompleted
                                            ? 'This booking has already been completed.'
                                            : _isRejected
                                                ? 'This booking request has been rejected.'
                                                : _isCancelled
                                                    ? 'This booking has been cancelled.'
                                                    : 'Review the booking information carefully.',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(
                        height: 30,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
