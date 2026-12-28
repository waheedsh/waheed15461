import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../models/booking_model.dart';
import '../../models/hall_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/booking_service.dart';
import '../../services/commission_service.dart';
import '../../services/hall_service.dart';
import '../../utils/hall_image_resolver.dart';
import '../../widgets/hall_image.dart';
import '../chat_inbox_screen.dart';
import 'add_hall_screen.dart';
import 'owner_availability_screen.dart';
import 'owner_booking_details_screen.dart';
import 'owner_profile_screen.dart';
import 'owner_notifications_screen.dart';
import 'owner_payment_verification_screen.dart';
import 'owner_payment_settings_screen.dart';
import 'owner_commissions_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({
    super.key,
  });

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  final AuthService _authService = AuthService();
  final HallService _hallService = HallService();
  final BookingService _bookingService = BookingService();

  UserModel? _user;

  List<HallModel> _halls = [];
  List<BookingModel> _bookings = [];

  bool _isLoading = true;
  String? _errorMessage;

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  // ============================================================
  // LOAD DASHBOARD
  // ============================================================

  Future<void> _loadDashboard() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userFuture = _authService.getCurrentUserProfile();

      final hallsFuture = _hallService.getOwnerHalls();

      final bookingsFuture = _bookingService.getOwnerBookings();

      final results = await Future.wait([
        userFuture,
        hallsFuture,
        bookingsFuture,
      ]);

      final user = results[0] as UserModel?;

      final halls = results[1] as List<HallModel>;

      final bookings = results[2] as List<BookingModel>;

      if (!mounted) return;

      setState(() {
        _user = user;
        _halls = halls;
        _bookings = bookings;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  // ============================================================
  // ADD HALL
  // ============================================================

  Future<void> _addHall() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AddHallScreen(),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      await _loadDashboard();
    }
  }

  Future<void> _editHall(HallModel hall) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddHallScreen(hall: hall),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      await _loadDashboard();
    }
  }

  // ============================================================
  // ACCEPT BOOKING
  // ============================================================

  Future<void> _acceptBooking(
    BookingModel booking,
  ) async {
    try {
      await _bookingService.updateBookingStatus(
        bookingId: booking.id,
        status: 'Approved',
      );

      if (!mounted) return;

      _showMessage(
        'Booking approved successfully.',
      );

      await _loadDashboard();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Could not approve booking: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // REJECT BOOKING
  // ============================================================

  Future<void> _rejectBooking(
    BookingModel booking,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Reject Booking?',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'Do you want to reject the booking from ${booking.customerName}?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text(
                'Reject',
              ),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) {
      return;
    }

    try {
      await _bookingService.updateBookingStatus(
        bookingId: booking.id,
        status: 'Rejected',
      );

      if (!mounted) return;

      _showMessage(
        'Booking rejected.',
      );

      await _loadDashboard();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Could not reject booking: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // OPEN OWNER BOOKING DETAILS
  // ============================================================

  Future<void> _openBookingDetails(
    BookingModel booking,
  ) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OwnerBookingDetailsScreen(
          booking: booking,
        ),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      await _loadDashboard();
    }
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> _logout() async {
    try {
      await _authService.logout();

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/',
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Logout failed: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : AppColors.primary,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // ============================================================
  // FORMAT PRICE
  // ============================================================

  String _formatPrice(int price) {
    return 'Rs. ${price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match.group(1)},',
        )}';
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader() {
    final ownerName = _user?.name.trim().isNotEmpty == true
        ? _user!.name.trim()
        : 'Hall Owner';

    const gold = Color(0xFFFFD66E);

    return Container(
      height: 190,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: gold, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4A087B).withValues(alpha: 0.25),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/halls/wedding_hall.jpg',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return const ColoredBox(color: Color(0xFF310A50));
            },
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF26003F).withValues(alpha: 0.98),
                  const Color(0xFF570A91).withValues(alpha: 0.87),
                  const Color(0xFF26003F).withValues(alpha: 0.48),
                ],
                stops: const [0.0, 0.52, 1.0],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
          Positioned(
            right: -45,
            top: -85,
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: gold.withValues(alpha: 0.45),
                  width: 3,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 20,
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: gold, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: gold.withValues(alpha: 0.35),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: Colors.white,
                    child: Text(
                      ownerName.isNotEmpty ? ownerName[0].toUpperCase() : 'H',
                      style: const TextStyle(
                        color: Color(0xFF570A91),
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text(
                            'WELCOME BACK',
                            style: TextStyle(
                              color: gold,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2,
                            ),
                          ),
                          SizedBox(width: 9),
                          Icon(
                            Icons.auto_awesome,
                            color: gold,
                            size: 20,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        ownerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 29,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Manage your wedding halls and bookings with ease.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: gold, width: 2),
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                  child: IconButton(
                    onPressed: _logout,
                    tooltip: 'Logout',
                    icon: const Icon(
                      Icons.logout_rounded,
                      color: gold,
                      size: 27,
                    ),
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
  // STAT CARD
  // ============================================================

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    const gold = Color(0xFFFFD66E);

    return Container(
      height: 158,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.17),
            blurRadius: 17,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 12,
            bottom: 23,
            child: Icon(
              icon,
              size: 68,
              color: color.withValues(alpha: 0.10),
            ),
          ),
          Positioned(
            top: 10,
            right: 15,
            child: Icon(
              Icons.auto_awesome,
              color: gold,
              size: 22,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(17, 14, 15, 23),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        color,
                        color.withValues(alpha: 0.72),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.30),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: 29,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: Color(0xFF32104E),
                        fontSize: 25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF493957),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              height: 9,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color.withValues(alpha: 0.65),
                    color,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STATS
  // ============================================================

  Widget _buildStats() {
    final pendingCount = _bookings
        .where(
          (booking) => booking.status.toLowerCase() == 'pending',
        )
        .length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 600
                ? 2
                : 1;

        const spacing = 16.0;

        final cardWidth =
            (constraints.maxWidth - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            // Total Halls
            SizedBox(
              width: cardWidth,
              child: _buildStatCard(
                title: 'Total Halls',
                value: _halls.length.toString(),
                icon: Icons.business_rounded,
                color: AppColors.primary,
              ),
            ),

            // Total Bookings
            SizedBox(
              width: cardWidth,
              child: _buildStatCard(
                title: 'Bookings',
                value: _bookings.length.toString(),
                icon: Icons.calendar_month_rounded,
                color: Colors.blue,
              ),
            ),

            // Pending Bookings
            SizedBox(
              width: cardWidth,
              child: _buildStatCard(
                title: 'Pending',
                value: pendingCount.toString(),
                icon: Icons.pending_actions_rounded,
                color: Colors.orange,
              ),
            ),

            // Revenue from successful payments only
            SizedBox(
              width: cardWidth,
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('payments')
                    .where(
                      'ownerId',
                      isEqualTo: FirebaseAuth.instance.currentUser?.uid,
                    )
                    .snapshots(),
                builder: (context, snapshot) {
                  double revenue = 0;

                  if (snapshot.hasData) {
                    for (final doc in snapshot.data!.docs) {
                      final data = doc.data();

                      final status = (data['paymentStatus'] ?? '')
                          .toString()
                          .trim()
                          .toLowerCase();

                      if (status == 'success') {
                        final amount = data['totalAmount'];

                        if (amount is num) {
                          revenue += amount.toDouble();
                        }
                      }
                    }
                  }

                  return _buildStatCard(
                    title: 'Revenue',
                    value: _formatPrice(revenue.round()),
                    icon: Icons.payments_rounded,
                    color: Colors.green,
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // ============================================================
  // SECTION HEADER
  // ============================================================

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    VoidCallback? onAction,
    String actionText = 'View All',
  }) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFD6B36A),
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF29213A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              actionText,
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }

  // ============================================================
  // BOOKING CARD
  // ============================================================

  Widget _buildBookingCard(BookingModel booking) {
    const purple = Color(0xFF542080);
    const darkPurple = Color(0xFF2D084B);
    const gold = Color(0xFFE7C46A);

    final status = booking.status.toLowerCase().trim();

    Color statusColor;
    Color statusBackground;

    if (status == 'approved' || status == 'confirmed') {
      statusColor = const Color(0xFF16834A);
      statusBackground = const Color(0xFFE7F7EE);
    } else if (status == 'rejected' || status == 'cancelled') {
      statusColor = const Color(0xFFD94343);
      statusBackground = const Color(0xFFFFEEEE);
    } else if (status == 'completed') {
      statusColor = const Color(0xFF2585C5);
      statusBackground = const Color(0xFFEAF5FF);
    } else {
      statusColor = const Color(0xFFD18A18);
      statusBackground = const Color(0xFFFFF5E4);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: const Color(0xFFECE5F1),
        ),
        boxShadow: [
          BoxShadow(
            color: darkPurple.withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Column(
          children: [
            Container(
              height: 5,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [darkPurple, purple, gold],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Customer and status
                  Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFF1E9FA),
                              Color(0xFFE5D5F5),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: const Icon(
                          Icons.calendar_month_rounded,
                          color: purple,
                          size: 29,
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking.customerName.trim().isEmpty
                                  ? 'Customer'
                                  : booking.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF29213A),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              booking.hallName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: statusBackground,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.20),
                          ),
                        ),
                        child: Text(
                          booking.status,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Divider(
                    color: Colors.grey.shade200,
                    height: 1,
                  ),
                  const SizedBox(height: 18),

                  // Booking information
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _bookingInfo(
                        Icons.calendar_month_rounded,
                        '${booking.bookingDate.day} '
                        '${_monthName(booking.bookingDate.month)} '
                        '${booking.bookingDate.year}',
                      ),
                      _bookingInfo(
                        Icons.celebration_rounded,
                        booking.eventType,
                      ),
                      _bookingInfo(
                        Icons.people_alt_rounded,
                        '${booking.guests} guests',
                      ),
                      _bookingInfo(
                        Icons.phone_rounded,
                        booking.phone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Booking ID and amount
                  Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF8FC),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BOOKING ID',
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                booking.bookingId,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF51465D),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'BOOKING AMOUNT',
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 5),
                            FittedBox(
                              child: Text(
                                _formatPrice(booking.totalPrice),
                                style: const TextStyle(
                                  color: purple,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 17),

                  // View details
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        _openBookingDetails(booking);
                      },
                      icon: const Icon(
                        Icons.visibility_rounded,
                        size: 17,
                      ),
                      label: const Text('View Details'),
                      style: TextButton.styleFrom(
                        foregroundColor: purple,
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),

                  // Pending booking actions
                  if (status == 'pending') ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _rejectBooking(booking),
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                            ),
                            label: const Text('Reject'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(
                                color: Colors.red,
                              ),
                              padding: const EdgeInsets.symmetric(
                                vertical: 15,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _acceptBooking(booking),
                            icon: const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                            ),
                            label: const Text('Accept Booking'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF16834A),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                vertical: 15,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // BOOKING INFO
  // ============================================================

  Widget _bookingInfo(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F3FC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE9DDF5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 17,
            color: const Color(0xFF7040A0),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF51465D),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BOOKINGS PAGE
  // ============================================================

  Widget _buildBookingsPage() {
    if (_bookings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(
                    alpha: 0.08,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.calendar_month_outlined,
                  size: 45,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'No Bookings Yet',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Customer bookings for your halls '
                'will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      color: AppColors.primary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 1100,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Booking Requests',
                  style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Manage customer requests for your wedding halls.',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),
                ..._bookings.map(
                  _buildBookingCard,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HALL CARD
  // ============================================================

  Widget _buildHallCard(HallModel hall) {
    const gold = Color(0xFFFFD66E);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF2D084B),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: gold.withValues(alpha: 0.75),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4A087B).withValues(alpha: 0.20),
            blurRadius: 20,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hall image
          SizedBox(
            height: 190,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                HallImage(
                  imageUrl: resolveHallImage(
                    hall.name,
                    imageUrl: hall.imageUrl,
                  ),
                ),

                // Purple gradient at bottom
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 150,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          const Color(0xFF210033).withValues(alpha: 0.98),
                        ],
                      ),
                    ),
                  ),
                ),

                // Active badge
                Positioned(
                  top: 15,
                  left: 15,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: hall.isDeleted
                          ? Colors.grey.shade700
                          : hall.isActive
                              ? const Color(0xFF079B39)
                              : Colors.orange.shade800,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: gold,
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.20),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          hall.isDeleted
                              ? Icons.delete_forever_rounded
                              : hall.isActive
                                  ? Icons.check_circle
                                  : Icons.pause_circle,
                          color: Colors.white,
                          size: 17,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          hall.isDeleted
                              ? 'Deleted'
                              : hall.isActive
                                  ? 'Active'
                                  : 'Suspended',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Hall menu
                if (!hall.isDeleted)
                  Positioned(
                    top: 10,
                    right: 12,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: PopupMenuButton<String>(
                        tooltip: 'Hall options',
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          color: Color(0xFF32104E),
                          size: 25,
                        ),
                        onSelected: (value) {
                          if (value == 'edit') _editHall(hall);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem<String>(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.edit_rounded,
                                  color: Color(0xFF572080),
                                ),
                                SizedBox(width: 9),
                                Text('Edit Hall'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Hall name and location
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 19,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hall.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black87,
                              blurRadius: 9,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            color: Color(0xFFFFC928),
                            size: 21,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '${hall.location}, ${hall.city}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 1.3,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.transparent,
                              gold,
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Hall information
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // Capacity and Rating
                Row(
                  children: [
                    Expanded(
                      child: _luxuryHallInfo(
                        icon: Icons.people_alt_rounded,
                        title: 'CAPACITY',
                        value: '${hall.capacity} Guests',
                        purple: const Color(0xFFE4C8FF),
                        gold: const Color(0xFFFFD66E),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _luxuryHallInfo(
                        icon: Icons.star_rounded,
                        title: 'RATING',
                        value: hall.rating > 0
                            ? hall.rating.toStringAsFixed(1)
                            : 'New Hall',
                        purple: const Color(0xFFE4C8FF),
                        gold: const Color(0xFFFFD66E),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 13),

                // Full-width Hall Price
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: const Color(0xFFFFD66E).withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.payments_rounded,
                        color: Color(0xFFFFD66E),
                        size: 23,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'HALL PRICE',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _formatPrice(hall.price),
                              style: const TextStyle(
                                color: Color(0xFFE4C8FF),
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: Color(0xFFFFD66E),
                        size: 25,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _luxuryHallInfo({
    required IconData icon,
    required String title,
    required String value,
    required Color purple,
    required Color gold,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF43205F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: gold.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: gold,
            size: 19,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 9,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: purple,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // HALLS SECTION
  // ============================================================

  Widget _buildHallsSection() {
    if (_halls.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(35),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFE7C36F).withValues(alpha: 0.6),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.07),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 75,
              height: 75,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.09),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.maps_home_work_rounded,
                size: 38,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 17),
            const Text(
              'No Wedding Halls Yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D0B4E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add your first wedding hall and start receiving bookings.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _addHall,
              icon: const Icon(Icons.add_business_rounded),
              label: const Text('Add Your First Hall'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (
        context,
        constraints,
      ) {
        final columns = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 620
                ? 2
                : 1;

        const spacing = 18.0;

        final cardWidth =
            (constraints.maxWidth - (columns - 1) * spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: _halls.map((hall) {
            return SizedBox(
              width: cardWidth,
              child: _buildHallCard(hall),
            );
          }).toList(),
        );
      },
    );
  }

  // ============================================================
  // DASHBOARD PAGE
  // ============================================================

  String _ownerVerificationLabel(String status) {
    switch (status) {
      case 'admin_verification_pending':
        return 'Admin Verification Pending';
      case 'verified':
        return 'Verified by Admin';
      case 'rejected':
        return 'Rejected';
      case 'needs_correction':
        return 'Needs Correction';
      case 'pending_reconfirmation':
        return 'Pending Reconfirmation';
      case 'owner_confirmed':
        return 'Owner Confirmed';
      case 'pending_owner_confirmation':
        return 'Pending Owner Confirmation';
      default:
        return 'Not Submitted';
    }
  }

  Widget _buildProfileCompletionSection() {
    const sectionIds = [
      'basicInfo',
      'venueDetails',
      'services',
      'pricing',
      'gallery',
    ];
    const labels = {
      'basicInfo': 'Basic Information',
      'venueDetails': 'Venue Details',
      'services': 'Services',
      'pricing': 'Pricing & Packages',
      'gallery': 'Gallery',
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.75)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Complete Your Hall Profile',
            style: TextStyle(
              color: AppColors.primaryDark,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Review, edit, and submit information for Admin verification.',
            style: TextStyle(color: AppColors.textMedium),
          ),
          const SizedBox(height: 14),
          for (final hall in _halls)
            Card(
              color: const Color(0xFFFCFAFE),
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.apartment_rounded,
                            color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            hall.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _editHall(hall),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text('Edit & Confirm'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        for (final id in sectionIds)
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              '${labels[id]}: ${_ownerVerificationLabel(hall.profile.verificationSections[id]?.status ?? 'not_submitted')}',
                              style: const TextStyle(fontSize: 10),
                            ),
                            avatar:
                                const Icon(Icons.fact_check_outlined, size: 15),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (_halls.isEmpty)
            const Text(
                'Create or link your hall record to complete its profile.'),
        ],
      ),
    );
  }

  Widget _buildDashboardContent() {
    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 1400,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 24),
                _buildStats(),
                const SizedBox(height: 32),
                _buildPaymentVerificationShortcut(),
                const SizedBox(height: 24),
                _buildProfileCompletionSection(),
                const SizedBox(height: 24),
                _buildSectionHeader(
                  title: 'My Wedding Halls',
                  subtitle: 'Manage your halls and their information.',
                  onAction: _addHall,
                  actionText: '+ Add Hall',
                ),
                const SizedBox(height: 16),
                _buildHallsSection(),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentVerificationShortcut() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2D084B), Color(0xFF542080)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7C46A), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D084B).withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFE7C46A).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: Color(0xFFE7C46A),
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payment Verification',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Review customer transfers and verify your hall bookings.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedIndex = 6),
                icon: const Icon(Icons.verified_user_rounded, size: 16),
                label: const Text('Review'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFE7C46A),
                  side: const BorderSide(color: Color(0xFFE7C46A)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _selectedIndex = 7),
                icon: const Icon(Icons.settings_rounded, size: 16),
                label: const Text('Settings'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: .6)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // LOADING
  // ============================================================

  Widget _buildLoading() {
    return const Center(
      child: CircularProgressIndicator(),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.red,
              size: 55,
            ),
            const SizedBox(height: 16),
            const Text(
              'Something went wrong',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Unable to load dashboard.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadDashboard,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label: const Text(
                'Try Again',
              ),
            ),
          ],
        ),
      ),
    );
  }
  // ============================================================
  // EARNINGS & COMMISSION PAGE
  // ============================================================

  Widget _paymentDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  double _paymentAmount(Map<String, dynamic> data) {
    final amountPaise = data['totalAmountPaise'];
    if (amountPaise is num) return amountPaise.toInt() / 100;
    return (data['totalAmount'] as num?)?.toDouble() ?? 0;
  }

  double _paymentCommission(Map<String, dynamic> data) {
    final commissionPaise = data['commissionAmountPaise'];
    if (commissionPaise is num) return commissionPaise.toInt() / 100;
    if ((data['paymentMode'] ?? '').toString().startsWith('owner_manual_')) {
      return CommissionService.calculateCommission(_paymentAmount(data));
    }
    return (data['commissionAmount'] as num?)?.toDouble() ?? 0;
  }

  double _paymentOwnerShare(Map<String, dynamic> data) {
    final ownerSharePaise = data['ownerSharePaise'];
    if (ownerSharePaise is num) return ownerSharePaise.toInt() / 100;
    if ((data['paymentMode'] ?? '').toString().startsWith('owner_manual_')) {
      return CommissionService.calculateOwnerAmount(_paymentAmount(data));
    }
    return (data['ownerAmount'] as num?)?.toDouble() ?? 0;
  }

  Widget _buildEarningsPage() {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return const Center(
        child: Text('Please login first.'),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('payments')
          .where('ownerId', isEqualTo: currentUser.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text('Unable to load earnings: ${snapshot.error}'),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final documents = snapshot.data?.docs ?? [];

        // Total earnings
        double totalBookingAmount = 0;
        double totalCommission = 0;
        double ownerEarnings = 0;

        // Monthly date ranges
        final now = DateTime.now();

        final currentMonthStart = DateTime(now.year, now.month, 1);

        final nextMonthStart = DateTime(now.year, now.month + 1, 1);

        final previousMonthStart = DateTime(now.year, now.month - 1, 1);

        // Monthly earnings
        double currentMonthRevenue = 0;
        double previousMonthRevenue = 0;
        double currentMonthCommission = 0;
        double currentMonthOwnerShare = 0;

        // Payment counts
        int successfulCount = 0;
        int pendingCount = 0;
        int failedCount = 0;

        final successfulPayments =
            <QueryDocumentSnapshot<Map<String, dynamic>>>[];

        for (final document in documents) {
          final data = document.data();

          final status =
              (data['paymentStatus'] ?? '').toString().trim().toLowerCase();

          if (status == 'success') {
            successfulCount++;

            final amount = _paymentAmount(data);
            final commission = _paymentCommission(data);
            final ownerAmount = _paymentOwnerShare(data);

            // Lifetime totals
            totalBookingAmount += amount;
            totalCommission += commission;
            ownerEarnings += ownerAmount;

            // Monthly calculations
            final createdAt = data['createdAt'];

            if (createdAt is Timestamp) {
              final paymentDate = createdAt.toDate();

              if (!paymentDate.isBefore(currentMonthStart) &&
                  paymentDate.isBefore(nextMonthStart)) {
                currentMonthRevenue += amount;
                currentMonthCommission += commission;
                currentMonthOwnerShare += ownerAmount;
              }

              if (!paymentDate.isBefore(previousMonthStart) &&
                  paymentDate.isBefore(currentMonthStart)) {
                previousMonthRevenue += amount;
              }
            }

            successfulPayments.add(document);
          } else if (status == 'pending') {
            pendingCount++;
          } else if (status == 'failed') {
            failedCount++;
          }
        }

        // Sort payment history: newest first
        successfulPayments.sort((a, b) {
          final dateA = a.data()['createdAt'];
          final dateB = b.data()['createdAt'];

          final timeA = dateA is Timestamp ? dateA.toDate() : DateTime(2000);

          final timeB = dateB is Timestamp ? dateB.toDate() : DateTime(2000);

          return timeB.compareTo(timeA);
        });

        // Currency formatting
        String money(double amount) {
          return 'Rs. ${amount.toStringAsFixed(2).replaceAllMapped(
                RegExp(r'(\d)(?=(\d{3})+\.)'),
                (match) => '${match.group(1)},',
              )}';
        }

        // Month name
        String monthName(int month) {
          const months = [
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

          return months[month - 1];
        }

        return RefreshIndicator(
          onRefresh: () async {
            await Future<void>.delayed(
              const Duration(milliseconds: 300),
            );
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Earnings & Commission',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Your earnings are calculated from successful payment records.',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerLeft,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const OwnerCommissionsScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.request_quote_outlined),
                  label: const Text('Platform Commission & Settlements'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF542080),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Demo information
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.orange.shade200,
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.orange,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'The 97% owner share is calculated for reporting only. No automatic split settlement or transfer is configured.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Lifetime summary
              _buildStatCard(
                title: 'Successful Payments',
                value: successfulCount.toString(),
                icon: Icons.check_circle_outline,
                color: Colors.green,
              ),

              const SizedBox(height: 12),

              _buildStatCard(
                title: 'Total Booking Amount',
                value: money(totalBookingAmount),
                icon: Icons.payments_outlined,
                color: Colors.blue,
              ),

              const SizedBox(height: 12),

              _buildStatCard(
                title: 'Platform Commission (3%)',
                value: money(totalCommission),
                icon: Icons.account_balance_outlined,
                color: Colors.orange,
              ),

              const SizedBox(height: 12),

              _buildStatCard(
                title: 'Your Earnings (97%)',
                value: money(ownerEarnings),
                icon: Icons.account_balance_wallet_outlined,
                color: Colors.green,
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _buildStatCard(
                      title: 'Pending',
                      value: pendingCount.toString(),
                      icon: Icons.pending_actions,
                      color: Colors.orange,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatCard(
                      title: 'Failed',
                      value: failedCount.toString(),
                      icon: Icons.cancel_outlined,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // Monthly report heading
              const Text(
                'Monthly Earnings Report',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Financial summary based on successful payments.',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 16),

              // Current month
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.grey.shade200,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${monthName(now.month)} ${now.year}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Divider(height: 24),
                    _paymentDetailRow(
                      'Current Month Revenue',
                      money(currentMonthRevenue),
                    ),
                    _paymentDetailRow(
                      'Platform Commission (3%)',
                      money(currentMonthCommission),
                    ),
                    _paymentDetailRow(
                      'Owner Share (97%)',
                      money(currentMonthOwnerShare),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Previous month
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.grey.shade200,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${monthName(previousMonthStart.month)} ${previousMonthStart.year}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Divider(height: 24),
                    _paymentDetailRow(
                      'Previous Month Revenue',
                      money(previousMonthRevenue),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 30),

              // Payment history
              const Text(
                'Successful Payment History',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 14),

              if (successfulPayments.isEmpty)
                Container(
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey.shade200,
                    ),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 45,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'No successful payments yet.',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...successfulPayments.map((document) {
                  final data = document.data();

                  final bookingId = (data['bookingId'] ?? 'N/A').toString();

                  final method = (data['paymentMethod'] ?? 'N/A').toString();

                  final total = _paymentAmount(data);
                  final commission = _paymentCommission(data);
                  final ownerAmount = _paymentOwnerShare(data);

                  final createdAt = data['createdAt'];

                  final date =
                      createdAt is Timestamp ? createdAt.toDate() : null;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.grey.shade200,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.receipt_long,
                              color: Colors.green,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                bookingId,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const Text(
                              'SUCCESS',
                              style: TextStyle(
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        _paymentDetailRow(
                          'Payment Method',
                          method,
                        ),
                        _paymentDetailRow(
                          'Customer Name',
                          (data['customerName'] ?? 'Customer').toString(),
                        ),
                        _paymentDetailRow(
                          'Wedding Hall',
                          (data['hallName'] ?? 'Wedding Hall').toString(),
                        ),
                        _paymentDetailRow(
                          'Customer Payment Status',
                          'Paid / Verified',
                        ),
                        _paymentDetailRow(
                          'Booking Amount',
                          money(total),
                        ),
                        _paymentDetailRow(
                          'Platform Commission (3%)',
                          money(commission),
                        ),
                        _paymentDetailRow(
                          'Owner Share (97%)',
                          money(ownerAmount),
                        ),
                        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                          stream: FirebaseFirestore.instance
                              .collection('commissions')
                              .doc(bookingId)
                              .snapshots(),
                          builder: (context, commissionSnapshot) {
                            final status = commissionSnapshot.data
                                    ?.data()?['status']
                                    ?.toString() ??
                                'pending';
                            final label = status == 'received'
                                ? 'Paid / Received'
                                : status == 'submitted'
                                    ? 'Pending Verification'
                                    : 'Commission Due';
                            return _paymentDetailRow(
                              'Commission Settlement Status',
                              label,
                            );
                          },
                        ),
                        if (date != null)
                          _paymentDetailRow(
                            'Date',
                            '${date.day}/${date.month}/${date.year}',
                          ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // BODY
  // ============================================================

  Widget _buildBody() {
    if (_isLoading) {
      return _buildLoading();
    }

    if (_errorMessage != null) {
      return _buildError();
    }

    switch (_selectedIndex) {
      case 1:
        return _buildBookingsPage();

      case 2:
        return const OwnerAvailabilityScreen();

      case 3:
        return const OwnerNotificationsScreen();

      case 4:
        return const OwnerProfileScreen();

      case 5:
        return _buildEarningsPage();

      case 6:
        return const OwnerPaymentVerificationScreen();

      case 7:
        return const OwnerPaymentSettingsScreen();

      case 8:
        return const ChatInboxScreen(isOwner: true);

      default:
        return _buildDashboardContent();
    }
  }

  // ============================================================
  // PLACEHOLDER
  // ============================================================

  // ============================================================
  // MOBILE NAVIGATION
  // ============================================================

  Widget _buildMobileBottomNavigation() {
    return NavigationBar(
      selectedIndex: _selectedIndex == 8
          ? 6
          : _selectedIndex > 5
              ? 0
              : _selectedIndex,
      onDestinationSelected: (index) {
        setState(() {
          _selectedIndex = index == 6 ? 8 : index;
        });
      },
      destinations: const [
        NavigationDestination(
          icon: Icon(
            Icons.dashboard_outlined,
          ),
          selectedIcon: Icon(
            Icons.dashboard_rounded,
          ),
          label: 'Dashboard',
        ),
        NavigationDestination(
          icon: Icon(
            Icons.calendar_month_outlined,
          ),
          selectedIcon: Icon(
            Icons.calendar_month_rounded,
          ),
          label: 'Bookings',
        ),
        NavigationDestination(
          icon: Icon(
            Icons.event_available_outlined,
          ),
          selectedIcon: Icon(
            Icons.event_available_rounded,
          ),
          label: 'Availability',
        ),
        NavigationDestination(
          icon: Icon(
            Icons.notifications_none_rounded,
          ),
          selectedIcon: Icon(
            Icons.notifications_rounded,
          ),
          label: 'Alerts',
        ),
        NavigationDestination(
          icon: Icon(
            Icons.person_outline_rounded,
          ),
          selectedIcon: Icon(
            Icons.person_rounded,
          ),
          label: 'Profile',
        ),
        NavigationDestination(
          icon: Icon(
            Icons.account_balance_wallet_outlined,
          ),
          selectedIcon: Icon(
            Icons.account_balance_wallet_rounded,
          ),
          label: 'Earnings',
        ),
        NavigationDestination(
          icon: Icon(Icons.chat_bubble_outline_rounded),
          selectedIcon: Icon(Icons.chat_rounded),
          label: 'Chats',
        ),
      ],
    );
  }
  // ============================================================
  // TABLET NAVIGATION
  // ============================================================

  Widget _buildTabletNavigation() {
    return NavigationRail(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      labelType: NavigationRailLabelType.all,
      backgroundColor: Colors.white,
      indicatorColor: AppColors.primary.withValues(
        alpha: 0.12,
      ),
      destinations: const [
        NavigationRailDestination(
          icon: Icon(
            Icons.dashboard_outlined,
          ),
          selectedIcon: Icon(
            Icons.dashboard_rounded,
          ),
          label: Text('Dashboard'),
        ),
        NavigationRailDestination(
          icon: Icon(
            Icons.calendar_month_outlined,
          ),
          selectedIcon: Icon(
            Icons.calendar_month_rounded,
          ),
          label: Text('Bookings'),
        ),
        NavigationRailDestination(
          icon: Icon(
            Icons.event_available_outlined,
          ),
          selectedIcon: Icon(
            Icons.event_available_rounded,
          ),
          label: Text('Availability'),
        ),
        NavigationRailDestination(
          icon: Icon(
            Icons.notifications_none_rounded,
          ),
          selectedIcon: Icon(
            Icons.notifications_rounded,
          ),
          label: Text('Alerts'),
        ),
        NavigationRailDestination(
          icon: Icon(
            Icons.person_outline_rounded,
          ),
          selectedIcon: Icon(
            Icons.person_rounded,
          ),
          label: Text('Profile'),
        ),
        NavigationRailDestination(
          icon: Icon(
            Icons.account_balance_wallet_outlined,
          ),
          selectedIcon: Icon(
            Icons.account_balance_wallet_rounded,
          ),
          label: Text('Earnings'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.verified_user_outlined),
          selectedIcon: Icon(Icons.verified_user_rounded),
          label: Text('Payment Verification'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings_rounded),
          label: Text('Payment Settings'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.chat_bubble_outline_rounded),
          selectedIcon: Icon(Icons.chat_rounded),
          label: Text('Chats'),
        ),
      ],
    );
  }

  // ============================================================
  // DESKTOP SIDEBAR
  // ============================================================

  Widget _buildDesktopSidebar() {
    const gold = Color(0xFFE7C36F);
    const darkPurple = Color(0xFF260B45);
    const lightPurple = Color(0xFF491078);

    final items = [
      ('Dashboard', Icons.dashboard_outlined, Icons.dashboard_rounded),
      ('Bookings', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
      (
        'Availability',
        Icons.event_available_outlined,
        Icons.event_available_rounded
      ),
      (
        'Notifications',
        Icons.notifications_none_rounded,
        Icons.notifications_rounded
      ),
      ('Profile', Icons.person_outline_rounded, Icons.person_rounded),
      (
        'Earnings',
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_rounded
      ),
      (
        'Payment Verification',
        Icons.verified_user_outlined,
        Icons.verified_user_rounded
      ),
      ('Payment Settings', Icons.settings_outlined, Icons.settings_rounded),
      ('Chats', Icons.chat_bubble_outline_rounded, Icons.chat_rounded),
    ];

    return Container(
      width: 265,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [darkPurple, lightPurple, darkPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Compact branding
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
              child: Column(
                children: [
                  Container(
                    width: 55,
                    height: 55,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: gold, width: 2),
                    ),
                    child: const Icon(
                      Icons.diamond_rounded,
                      color: gold,
                      size: 29,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Smart Wedding',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'HALL MANAGEMENT',
                    style: TextStyle(
                      color: gold,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.8,
                    ),
                  ),
                ],
              ),
            ),

            Container(
              height: 1,
              margin: const EdgeInsets.symmetric(horizontal: 22),
              color: gold.withValues(alpha: 0.35),
            ),

            const SizedBox(height: 10),

            // All navigation items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: List.generate(items.length, (index) {
                  final item = items[index];
                  final selected = _selectedIndex == index;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(13),
                        onTap: () {
                          setState(() {
                            _selectedIndex = index;
                          });
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF963BE0),
                                      Color(0xFF59218A),
                                    ],
                                  )
                                : null,
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: selected ? gold : Colors.transparent,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: gold.withValues(alpha: 0.14),
                                      blurRadius: 10,
                                    ),
                                  ]
                                : [],
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selected ? item.$3 : item.$2,
                                color: selected ? gold : Colors.white70,
                                size: 21,
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Text(
                                  item.$1,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: gold,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Logout
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 8, 13, 13),
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: gold,
                  side: const BorderSide(color: gold),
                  minimumSize: const Size(double.infinity, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // MONTH NAME
  // ============================================================

  String _monthName(int month) {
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

    if (month < 1 || month > 12) {
      return '';
    }

    return months[month - 1];
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return LayoutBuilder(
      builder: (
        context,
        constraints,
      ) {
        final isDesktop = constraints.maxWidth >= 1100;

        final isTablet =
            constraints.maxWidth >= 700 && constraints.maxWidth < 1100;

        if (isDesktop) {
          return Scaffold(
            backgroundColor: const Color(0xFFF8F6FA),
            body: Row(
              children: [
                _buildDesktopSidebar(),
                Expanded(
                  child: _buildBody(),
                ),
              ],
            ),
          );
        }

        if (isTablet) {
          return Scaffold(
            backgroundColor: const Color(0xFFF8F6FA),
            body: Row(
              children: [
                _buildTabletNavigation(),
                const VerticalDivider(
                  width: 1,
                ),
                Expanded(
                  child: _buildBody(),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: const Color(0xFFF8F6FA),
          body: _buildBody(),
          bottomNavigationBar: _buildMobileBottomNavigation(),
        );
      },
    );
  }
}
