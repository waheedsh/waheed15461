import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../auth/login_screen.dart';
import '../../models/booking_model.dart';
import '../../models/hall_model.dart';
import '../../models/payment_model.dart';
import '../../models/review_model.dart';
import '../../services/booking_service.dart';
import '../../services/hall_service.dart';
import '../../services/notification_service.dart';
import '../../services/payment_service.dart';
import '../../services/review_service.dart';
import '../owner/add_hall_screen.dart';
import 'admin_notifications_screen.dart';
import 'payment_methods_settings_screen.dart';
import 'admin_reports_screen.dart';
import 'admin_settings_screen.dart';
import 'admin_commissions_screen.dart';
import 'hall_verification_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  static const Color purple = Color(0xFF542080);
  static const Color heading = Color(0xFF2D084B);
  static const Color background = Color(0xFFF8F6FA);
  static const Color gold = Color(0xFFE7C46A);
  static const Color lightPurple = Color(0xFFF1E9FA);
  static const Color successGreen = Color(0xFF36A852);
  static const Color warningOrange = Color(0xFFF5A742);
  static const Color errorRed = Color(0xFFE54848);

  final TextEditingController searchController = TextEditingController();
  final BookingService _bookingService = BookingService();
  final HallService _hallService = HallService();
  final NotificationService _notificationService = NotificationService();
  final PaymentService _paymentService = PaymentService();
  final ReviewService _reviewService = ReviewService();

  late Future<_AdminDashboardData> _dashboardFuture;
  int selectedIndex = 0;
  String searchQuery = '';
  int _usersRefreshToken = 0;
  int _hallsRefreshToken = 0;
  int _bookingsRefreshToken = 0;
  int _reviewsRefreshToken = 0;
  int _notificationsRefreshToken = 0;
  int _reportsRefreshToken = 0;
  String _bookingStatusFilter = 'all';
  final Set<String> _deletingHallIds = {};
  final Set<String> _updatingHallIds = {};
  final Set<String> _deletingBookingIds = {};
  final Set<String> _deletingReviewIds = {};
  final Map<String, Future<HallModel?>> _bookingHallFutures = {};
  final Set<String> _updatingBookingIds = {};
  final Map<String, Future<_ReviewContext>> _reviewContextFutures = {};
  QuerySnapshot<Map<String, dynamic>>? _lastReviewsSnapshot;
  Future<List<_AdminReviewEntry>>? _reviewsFuture;

  final List<String> menuItems = [
    'Dashboard',
    'Users',
    'Wedding Halls',
    'Bookings',
    'Payments',
    'Reviews',
    'Notifications',
    'Reports',
    'Settings',
    'Platform Commission Management',
    'Hall Verification',
  ];

  @override
  void initState() {
    super.initState();
    _dashboardFuture = _loadDashboardData();
  }

  final List<IconData> menuIcons = [
    Icons.dashboard_rounded,
    Icons.people_alt_rounded,
    Icons.apartment_rounded,
    Icons.calendar_month_rounded,
    Icons.payment_rounded,
    Icons.star_rounded,
    Icons.notifications_active_rounded,
    Icons.analytics_rounded,
    Icons.settings_rounded,
    Icons.request_quote_rounded,
    Icons.fact_check_rounded,
  ];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void _selectPage(int index) {
    setState(() {
      selectedIndex = index;
      searchQuery = '';
      searchController.clear();
      _bookingStatusFilter = 'all';
    });
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await FirebaseAuth.instance.signOut();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  Future<void> _updateBookingField({
    required String documentId,
    required String field,
    required String value,
  }) async {
    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(documentId)
          .update({
        field: value,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$field updated to $value'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Update failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _changeBookingStatus(
    String documentId,
    String newStatus,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$newStatus Booking'),
        content: Text(
          'Are you sure you want to change booking status to "$newStatus"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _updatingBookingIds.add(documentId));
      try {
        await _updateBookingField(
          documentId: documentId,
          field: 'status',
          value: newStatus,
        );
      } finally {
        if (mounted) {
          setState(() => _updatingBookingIds.remove(documentId));
        }
      }
    }
  }

  Future<_AdminDashboardData> _loadDashboardData() async {
    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) {
      throw StateError('Please log in to access the admin dashboard.');
    }

    final firestore = FirebaseFirestore.instance;
    final adminProfile =
        await firestore.collection('users').doc(firebaseUser.uid).get();
    if (adminProfile.data()?['role']?.toString().toLowerCase() != 'admin') {
      throw StateError('Access denied. Admin only.');
    }

    final usersCountFuture = firestore
        .collection('users')
        .count()
        .get()
        .then((snapshot) => snapshot.count ?? 0);
    final hallsCountFuture = firestore
        .collection('halls')
        .count()
        .get()
        .then((snapshot) => snapshot.count ?? 0);
    final snapshots = await Future.wait<QuerySnapshot<Map<String, dynamic>>>([
      firestore.collection('bookings').get(),
      firestore.collection('payments').get(),
      firestore.collection('admin_notifications').get(),
    ]);
    final counts = await Future.wait<int>([
      usersCountFuture,
      hallsCountFuture,
    ]);

    final bookings = snapshots[0].docs.map(BookingModel.fromFirestore).toList()
      ..sort((first, second) {
        final firstDate = first.createdAt ?? first.bookingDate;
        final secondDate = second.createdAt ?? second.bookingDate;
        return secondDate.compareTo(firstDate);
      });

    var successfulPaymentAmount = 0.0;
    for (final document in snapshots[1].docs) {
      final data = document.data();
      if (data['paymentStatus']?.toString().toLowerCase() != 'success') {
        continue;
      }

      final amount = data['totalAmount'];
      successfulPaymentAmount += amount is num
          ? amount.toDouble()
          : double.tryParse(amount?.toString() ?? '') ?? 0;
    }

    final activities = snapshots[2].docs.toList()
      ..sort((first, second) {
        final firstDate = _dateValue(first.data()['createdAt']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final secondDate = _dateValue(second.data()['createdAt']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return secondDate.compareTo(firstDate);
      });

    final adminData = adminProfile.data() ?? <String, dynamic>{};
    final roleName = adminData['name']?.toString().trim() ?? '';

    return _AdminDashboardData(
      usersCount: counts[0],
      hallsCount: counts[1],
      bookings: bookings,
      paymentsCount: snapshots[1]
          .docs
          .where(
            (document) =>
                document.data()['paymentStatus']?.toString().toLowerCase() ==
                'success',
          )
          .length,
      successfulPaymentAmount: successfulPaymentAmount,
      activities: activities,
      adminName: roleName.isEmpty ? 'Administrator' : roleName,
    );
  }

  DateTime? _dateValue(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  Future<void> _refreshDashboard() async {
    setState(() {
      _dashboardFuture = _loadDashboardData();
    });

    try {
      await _dashboardFuture;
    } catch (_) {
      // The dashboard FutureBuilder renders the refresh failure.
    }
  }

  void _refreshCurrentPage() {
    if (selectedIndex == 0) {
      _refreshDashboard();
    } else if (selectedIndex == 1) {
      setState(() => _usersRefreshToken++);
    } else if (selectedIndex == 2) {
      setState(() => _hallsRefreshToken++);
    } else if (selectedIndex == 3) {
      _bookingHallFutures.clear();
      setState(() => _bookingsRefreshToken++);
    } else if (selectedIndex == 5) {
      _lastReviewsSnapshot = null;
      _reviewsFuture = null;
      _reviewContextFutures.clear();
      setState(() => _reviewsRefreshToken++);
    } else if (selectedIndex == 6) {
      setState(() => _notificationsRefreshToken++);
    } else if (selectedIndex == 7) {
      setState(() => _reportsRefreshToken++);
    } else if (selectedIndex == 10) {
      setState(() {});
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 900;

        return Scaffold(
          backgroundColor: background,
          drawer: desktop
              ? null
              : Drawer(
                  width: math.min(300, constraints.maxWidth * 0.84),
                  child: _buildSidebar(drawer: true),
                ),
          appBar: desktop
              ? null
              : AppBar(
                  backgroundColor: Colors.white,
                  foregroundColor: heading,
                  elevation: 0,
                  title: Row(
                    children: [
                      if (selectedIndex == 6) ...[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF2D2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.notifications_active_rounded,
                            color: purple,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (selectedIndex == 7) ...[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: lightPurple,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.analytics_rounded,
                            color: purple,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (selectedIndex == 3) ...[
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: lightPurple,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.calendar_month_rounded,
                            color: purple,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (selectedIndex == 1 ||
                          selectedIndex == 2 ||
                          selectedIndex == 5) ...[
                        if (selectedIndex == 1) ...[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: lightPurple,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.people_alt_rounded,
                              color: purple,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ] else ...[
                          Icon(
                            selectedIndex == 2
                                ? Icons.apartment_rounded
                                : Icons.star_rounded,
                            color: purple,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                      Expanded(
                        child: Text(
                          selectedIndex == 0
                              ? 'Admin Panel'
                              : menuItems[selectedIndex],
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: heading,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    _buildNotificationAction(),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _refreshCurrentPage,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    _buildAccountMenu(),
                  ],
                ),
          body: SafeArea(
            top: desktop,
            child: desktop
                ? Row(
                    children: [
                      SizedBox(width: 270, child: _buildSidebar()),
                      Expanded(
                        child: Column(
                          children: [
                            _buildTopBar(),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: _buildPage(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: _buildPage(),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildTopBar() {
    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName?.trim();
    final label = displayName?.isNotEmpty == true
        ? displayName!
        : user?.email ?? 'Administrator';

    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 26),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFEDE7F3))),
      ),
      child: Row(
        children: [
          if (selectedIndex == 6) ...[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF2D2),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.notifications_active_rounded,
                color: purple,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
          ] else if (selectedIndex == 7) ...[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: lightPurple,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.analytics_rounded,
                color: purple,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
          ] else if (selectedIndex == 3) ...[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: lightPurple,
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: purple,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
          ] else if (selectedIndex == 1 ||
              selectedIndex == 2 ||
              selectedIndex == 5) ...[
            if (selectedIndex == 1) ...[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: lightPurple,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.people_alt_rounded,
                  color: purple,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
            ] else ...[
              Icon(
                selectedIndex == 2
                    ? Icons.apartment_rounded
                    : Icons.star_rounded,
                color: purple,
                size: 22,
              ),
              const SizedBox(width: 10),
            ],
          ],
          Expanded(
            child: Text(
              selectedIndex == 0 ? 'Admin Dashboard' : menuItems[selectedIndex],
              style: const TextStyle(
                color: heading,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if ((selectedIndex == 3 &&
                  MediaQuery.sizeOf(context).width >= 1200) ||
              selectedIndex == 2 ||
              selectedIndex == 5 ||
              (selectedIndex == 6 &&
                  MediaQuery.sizeOf(context).width >= 1100)) ...[
            const SizedBox(width: 10),
            SizedBox(
              width: selectedIndex == 3 ? 230 : 140,
              height: selectedIndex == 3 ? 60 : 52,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.circular(13)),
                  gradient: LinearGradient(
                    colors: [Color(0xFF3D1266), heading],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.all(Radius.circular(13)),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -17,
                        top: -34,
                        child: Transform.rotate(
                          angle: -0.5,
                          child: Container(
                            width: 66,
                            height: 118,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.07),
                              borderRadius: BorderRadius.circular(40),
                            ),
                          ),
                        ),
                      ),
                      const Positioned.fill(
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: _AdminWeddingDecoration(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refreshCurrentPage,
            icon: const Icon(Icons.refresh_rounded, color: purple),
          ),
          _buildNotificationAction(),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 19,
            backgroundColor: lightPurple,
            backgroundImage:
                user?.photoURL == null ? null : NetworkImage(user!.photoURL!),
            child: user?.photoURL == null
                ? const Icon(Icons.admin_panel_settings, color: purple)
                : null,
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: heading,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _buildAccountMenu(),
        ],
      ),
    );
  }

  Widget _buildNotificationAction() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('admin_notifications')
          .where('isRead', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        final unreadCount = snapshot.data?.size ?? 0;
        return IconButton(
          tooltip: unreadCount == 0
              ? 'Notifications'
              : '$unreadCount unread notifications',
          onPressed: () => _selectPage(6),
          icon: Badge(
            isLabelVisible: unreadCount > 0,
            label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
            backgroundColor: errorRed,
            child: const Icon(
              Icons.notifications_none_rounded,
              color: purple,
            ),
          ),
        );
      },
    );
  }

  Widget _buildAccountMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Account options',
      onSelected: (value) {
        if (value == 'logout') _logout();
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          enabled: false,
          child: Text(
            FirebaseAuth.instance.currentUser?.email ?? 'Administrator',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout_rounded, color: errorRed),
              SizedBox(width: 10),
              Text('Logout'),
            ],
          ),
        ),
      ],
      child: const Padding(
        padding: EdgeInsets.all(8),
        child: Icon(Icons.keyboard_arrow_down_rounded, color: heading),
      ),
    );
  }

  Widget _buildSidebar({bool drawer = false}) {
    return Builder(
      builder: (sidebarContext) {
        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF2D084B), Color(0xFF3D1266)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 22, 18, 15),
                child: Row(
                  children: [
                    Container(
                      width: 43,
                      height: 43,
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: gold.withValues(alpha: 0.8)),
                      ),
                      child: const Icon(
                        Icons.diamond_rounded,
                        color: gold,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Smart Wedding',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'HALL MANAGEMENT',
                            style: TextStyle(
                              color: gold,
                              fontSize: 9,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: gold.withValues(alpha: 0.3)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.workspace_premium_rounded,
                          color: gold, size: 17),
                      SizedBox(width: 8),
                      Text(
                        'ADMIN PANEL',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: menuItems.length,
                  itemBuilder: (context, index) {
                    final selected = selectedIndex == index;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Material(
                        color: selected
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () {
                            if (drawer) Navigator.pop(sidebarContext);
                            _selectPage(index);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(13),
                              border: selected
                                  ? Border.all(
                                      color: gold.withValues(alpha: 0.82),
                                    )
                                  : null,
                              gradient: selected
                                  ? LinearGradient(
                                      colors: [
                                        purple.withValues(alpha: 0.78),
                                        purple.withValues(alpha: 0.28),
                                      ],
                                    )
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  menuIcons[index],
                                  color: selected
                                      ? gold
                                      : Colors.white.withValues(alpha: 0.78),
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    menuItems[index],
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: gold,
                                    size: 19,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: SizedBox(
                    height: 92,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/halls/wedding_hall.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              ColoredBox(
                            color: purple.withValues(alpha: 0.45),
                            child: const Icon(
                              Icons.church_rounded,
                              color: Colors.white70,
                              size: 35,
                            ),
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                heading.withValues(alpha: 0.1),
                                heading.withValues(alpha: 0.78),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                        const Positioned(
                          left: 11,
                          bottom: 9,
                          child: Text(
                            'A touch of elegance',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: gold,
                    side: const BorderSide(color: gold),
                    minimumSize: const Size(double.infinity, 45),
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

  // PAGE NAVIGATION

  Widget _buildPage() {
    switch (selectedIndex) {
      case 0:
        return _dashboard();
      case 1:
        return _usersPage();
      case 2:
        return _hallsPage();
      case 3:
        return _bookingsPage();
      case 4:
        return _paymentsPage();
      case 5:
        return _reviewsPage();
      case 6:
        return AdminNotificationsScreen(
          key: ValueKey(_notificationsRefreshToken),
        );
      case 7:
        return AdminReportsScreen(
          key: ValueKey(_reportsRefreshToken),
        );
      case 8:
        return AdminSettingsScreen(onLogout: _logout);
      case 9:
        return const AdminCommissionsScreen();
      case 10:
        return const HallVerificationScreen();
      default:
        return _dashboard();
    }
  }

  // DASHBOARD

  Widget _dashboard() {
    return FutureBuilder<_AdminDashboardData>(
      future: _dashboardFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _dashboardMessage(
            icon: Icons.cloud_off_rounded,
            title: 'Unable to load admin dashboard',
            message: snapshot.error.toString(),
            action: TextButton.icon(
              onPressed: _refreshDashboard,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: purple),
          );
        }

        return _buildDashboardContent(snapshot.data!);
      },
    );
  }

  Widget _buildDashboardContent(_AdminDashboardData data) {
    return RefreshIndicator(
      color: purple,
      onRefresh: _refreshDashboard,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1000;
          final tablet = constraints.maxWidth >= 700;

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildWelcomeBanner(data, constraints.maxWidth),
                const SizedBox(height: 20),
                _buildStatistics(data),
                const SizedBox(height: 20),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: _buildBookingsTrend(data),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 2,
                        child: _buildQuickActions(data),
                      ),
                    ],
                  )
                else ...[
                  _buildBookingsTrend(data),
                  const SizedBox(height: 18),
                  _buildQuickActions(data),
                ],
                const SizedBox(height: 18),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildBookingsByStatus(data)),
                      const SizedBox(width: 18),
                      Expanded(child: _buildRecentActivities(data)),
                    ],
                  )
                else if (tablet)
                  Column(
                    children: [
                      _buildBookingsByStatus(data),
                      const SizedBox(height: 18),
                      _buildRecentActivities(data),
                    ],
                  )
                else ...[
                  _buildBookingsByStatus(data),
                  const SizedBox(height: 18),
                  _buildRecentActivities(data),
                ],
                const SizedBox(height: 18),
                _buildRecentBookings(data),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildWelcomeBanner(_AdminDashboardData data, double width) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2D084B), Color(0xFF542080), Color(0xFF3D1266)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: gold.withValues(alpha: 0.62)),
        boxShadow: [
          BoxShadow(
            color: heading.withValues(alpha: 0.15),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: lightPurple,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: gold.withValues(alpha: 0.8)),
            ),
            child: const Icon(
              Icons.workspace_premium_rounded,
              color: purple,
              size: 31,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, ${data.adminName}!',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Manage users, wedding halls, bookings and reviews.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (width > 670) ...[
            const SizedBox(width: 12),
            const _AdminWeddingDecoration(),
          ],
        ],
      ),
    );
  }

  Widget _buildStatistics(_AdminDashboardData data) {
    final stats = [
      _StatisticItem(
        title: 'Total Users',
        value: '${data.usersCount}',
        icon: Icons.people_alt_rounded,
        color: purple,
      ),
      _StatisticItem(
        title: 'Wedding Halls',
        value: '${data.hallsCount}',
        icon: Icons.apartment_rounded,
        color: const Color(0xFF5268B8),
      ),
      _StatisticItem(
        title: 'Total Bookings',
        value: '${data.bookings.length}',
        icon: Icons.calendar_month_rounded,
        color: const Color(0xFF7951B8),
      ),
      _StatisticItem(
        title: 'Successful Payments',
        value: _formatCurrency(data.successfulPaymentAmount),
        icon: Icons.payments_rounded,
        color: const Color(0xFFB78321),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 540
                ? 2
                : 1;

        return GridView.builder(
          itemCount: stats.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 13,
            mainAxisSpacing: 13,
            mainAxisExtent: 118,
          ),
          itemBuilder: (context, index) => _buildStatisticCard(stats[index]),
        );
      },
    );
  }

  Widget _buildStatisticCard(_StatisticItem item) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: item.color.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: heading.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 47,
            height: 47,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  item.color.withValues(alpha: 0.16),
                  item.color.withValues(alpha: 0.07),
                ],
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(item.icon, color: item.color, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: heading,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: heading.withValues(alpha: 0.62),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingsTrend(_AdminDashboardData data) {
    final points = _monthlyBookingCounts(data.bookings);
    final hasRecentHistory = points.any((point) => point.count > 0);

    return _dashboardCard(
      title: 'Bookings Trend',
      subtitle: 'Monthly booking overview.',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: lightPurple,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text(
          'Last 6 Months',
          style: TextStyle(
            color: purple,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: !hasRecentHistory
          ? _dashboardEmpty(
              'No bookings have been recorded in the last six months.',
              Icons.show_chart_rounded,
              height: 220,
            )
          : Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 34,
                      height: 175,
                      child: _trendAxisLabels(points),
                    ),
                    Expanded(
                      child: SizedBox(
                        height: 175,
                        child: CustomPaint(
                          painter: _BookingTrendPainter(
                            values: points.map((point) => point.count).toList(),
                            color: purple,
                            fillColor: lightPurple,
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const SizedBox(width: 34),
                    Expanded(
                      child: Row(
                        children: points
                            .map(
                              (point) => Expanded(
                                child: Text(
                                  _shortMonth(point.month),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Color(0xFF756C7D),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _trendAxisLabels(List<_MonthlyBookingCount> points) {
    final maxValue = points.fold<int>(
      0,
      (maximum, point) => math.max(maximum, point.count),
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('$maxValue', style: _axisTextStyle),
        Text('${(maxValue / 2).ceil()}', style: _axisTextStyle),
        const Text('0', style: _axisTextStyle),
      ],
    );
  }

  static const TextStyle _axisTextStyle = TextStyle(
    color: Color(0xFF756C7D),
    fontSize: 10,
  );

  List<_MonthlyBookingCount> _monthlyBookingCounts(
    List<BookingModel> bookings,
  ) {
    final now = DateTime.now();
    return List.generate(6, (index) {
      final month = DateTime(now.year, now.month - 5 + index);
      final count = bookings.where((booking) {
        final createdAt = booking.createdAt;
        return createdAt != null &&
            createdAt.year == month.year &&
            createdAt.month == month.month;
      }).length;
      return _MonthlyBookingCount(month: month, count: count);
    });
  }

  String _shortMonth(DateTime month) {
    const names = [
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
    return names[month.month - 1];
  }

  Widget _buildQuickActions(_AdminDashboardData data) {
    final actions = [
      _QuickAction(
        label: 'Users',
        icon: Icons.people_alt_rounded,
        onPressed: () => _selectPage(1),
      ),
      _QuickAction(
        label: 'Wedding Halls',
        icon: Icons.apartment_rounded,
        onPressed: () => _selectPage(2),
      ),
      _QuickAction(
        label: 'View Bookings',
        icon: Icons.calendar_month_rounded,
        onPressed: () => _selectPage(3),
      ),
      _QuickAction(
        label: 'Generate Report',
        icon: Icons.summarize_rounded,
        onPressed: () => _selectPage(7),
      ),
    ];

    return _dashboardCard(
      title: 'Quick Actions',
      subtitle: 'Jump to common admin tasks.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 460 ? 2 : 1;
          return GridView.builder(
            itemCount: actions.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 58,
            ),
            itemBuilder: (context, index) => _quickActionButton(actions[index]),
          );
        },
      ),
    );
  }

  Widget _quickActionButton(_QuickAction action) {
    return Material(
      color: lightPurple,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: action.onPressed,
        borderRadius: BorderRadius.circular(13),
        hoverColor: gold.withValues(alpha: 0.18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            children: [
              Icon(action.icon, color: purple, size: 20),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: purple,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: purple,
                size: 12,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, int> _bookingStatusCounts(List<BookingModel> bookings) {
    final counts = <String, int>{
      'Confirmed': 0,
      'Pending': 0,
      'Cancelled': 0,
      'Completed': 0,
      'Rejected': 0,
      'Other': 0,
    };

    for (final booking in bookings) {
      switch (booking.status.trim().toLowerCase()) {
        case 'approved':
        case 'confirmed':
          counts['Confirmed'] = counts['Confirmed']! + 1;
          break;
        case 'pending':
          counts['Pending'] = counts['Pending']! + 1;
          break;
        case 'cancelled':
        case 'canceled':
          counts['Cancelled'] = counts['Cancelled']! + 1;
          break;
        case 'completed':
          counts['Completed'] = counts['Completed']! + 1;
          break;
        case 'rejected':
          counts['Rejected'] = counts['Rejected']! + 1;
          break;
        default:
          counts['Other'] = counts['Other']! + 1;
      }
    }

    return counts;
  }

  Widget _buildBookingsByStatus(_AdminDashboardData data) {
    final counts = _bookingStatusCounts(data.bookings);
    final colors = <String, Color>{
      'Confirmed': successGreen,
      'Pending': warningOrange,
      'Cancelled': errorRed,
      'Completed': purple,
      'Rejected': const Color(0xFFB64A66),
      'Other': const Color(0xFF8A8291),
    };
    final segments = counts.entries
        .where((entry) => entry.value > 0)
        .map(
          (entry) => _StatusSegment(
            label: entry.key,
            count: entry.value,
            color: colors[entry.key]!,
          ),
        )
        .toList();

    return _dashboardCard(
      title: 'Bookings by Status',
      subtitle:
          'Approved and confirmed are grouped; rejected remains separate.',
      child: data.bookings.isEmpty
          ? _dashboardEmpty(
              'No bookings are available yet.',
              Icons.pie_chart_outline_rounded,
              height: 225,
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final chart = SizedBox(
                  width: 185,
                  height: 185,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size.square(185),
                        painter: _BookingStatusPainter(segments),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${data.bookings.length}',
                            style: const TextStyle(
                              color: heading,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'Bookings',
                            style: TextStyle(
                              color: Color(0xFF756C7D),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                final legend = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: counts.entries
                      .where(
                    (entry) =>
                        entry.value > 0 ||
                        const {
                          'Confirmed',
                          'Pending',
                          'Cancelled',
                          'Completed',
                        }.contains(entry.key),
                  )
                      .map((entry) {
                    final percentage = entry.value / data.bookings.length * 100;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: colors[entry.key],
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry.key,
                              style: const TextStyle(
                                color: heading,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.value}  ${percentage.toStringAsFixed(0)}%',
                            style: const TextStyle(
                              color: purple,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );

                if (constraints.maxWidth < 450) {
                  return Column(
                    children: [chart, const SizedBox(height: 14), legend],
                  );
                }

                return Row(
                  children: [
                    chart,
                    const SizedBox(width: 15),
                    Expanded(child: legend),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildRecentActivities(_AdminDashboardData data) {
    final activities = data.activities.take(5).toList();

    return _dashboardCard(
      title: 'Recent Activities',
      subtitle: 'Latest recorded admin activity.',
      child: activities.isEmpty
          ? _dashboardEmpty(
              'No recent activity has been recorded.',
              Icons.history_rounded,
              height: 225,
            )
          : Column(
              children: [
                for (var index = 0; index < activities.length; index++)
                  _buildActivity(activities[index],
                      isLast: index == activities.length - 1),
              ],
            ),
    );
  }

  Widget _buildActivity(
    QueryDocumentSnapshot<Map<String, dynamic>> document, {
    required bool isLast,
  }) {
    final data = document.data();
    final type = data['type']?.toString().toLowerCase() ?? '';
    final color = _activityColor(type);
    final title = data['title']?.toString().trim() ?? '';
    final message = data['message']?.toString().trim() ?? '';
    final createdAt = _dateValue(data['createdAt']);

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(_activityIcon(type), color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Admin activity' : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: heading,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message.isEmpty ? 'Activity details unavailable.' : message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF756C7D),
                    fontSize: 11,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  createdAt == null
                      ? 'Time unavailable'
                      : _formatDateTime(createdAt),
                  style: TextStyle(
                    color: heading.withValues(alpha: 0.48),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _activityColor(String type) {
    switch (type) {
      case 'payment':
        return const Color(0xFFB78321);
      case 'booking':
        return purple;
      case 'hall':
        return const Color(0xFF5268B8);
      case 'user':
      case 'registration':
        return successGreen;
      case 'review':
        return warningOrange;
      default:
        return const Color(0xFF8A8291);
    }
  }

  IconData _activityIcon(String type) {
    switch (type) {
      case 'payment':
        return Icons.payments_rounded;
      case 'booking':
        return Icons.event_available_rounded;
      case 'hall':
        return Icons.apartment_rounded;
      case 'user':
      case 'registration':
        return Icons.person_add_alt_1_rounded;
      case 'review':
        return Icons.star_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  Widget _buildRecentBookings(_AdminDashboardData data) {
    final recentBookings = data.bookings.take(6).toList();
    return _dashboardCard(
      title: 'Recent Bookings',
      subtitle: 'Latest booking records from the platform.',
      trailing: TextButton.icon(
        onPressed: () => _selectPage(3),
        icon: const Icon(Icons.arrow_forward_rounded, size: 16),
        label: const Text('View All'),
        style: TextButton.styleFrom(foregroundColor: purple),
      ),
      child: recentBookings.isEmpty
          ? _dashboardEmpty(
              'No bookings are available yet.',
              Icons.event_busy_rounded,
              height: 200,
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 850),
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(purple),
                    headingTextStyle: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                    dataTextStyle: const TextStyle(
                      color: heading,
                      fontSize: 11,
                    ),
                    dividerThickness: 0.5,
                    horizontalMargin: 13,
                    columnSpacing: 20,
                    columns: const [
                      DataColumn(label: Text('BOOKING ID')),
                      DataColumn(label: Text('CUSTOMER')),
                      DataColumn(label: Text('WEDDING HALL')),
                      DataColumn(label: Text('EVENT DATE')),
                      DataColumn(label: Text('AMOUNT')),
                      DataColumn(label: Text('STATUS')),
                      DataColumn(label: Text('ACTIONS')),
                    ],
                    rows: recentBookings.map((booking) {
                      return DataRow(
                        cells: [
                          DataCell(
                            SizedBox(
                              width: 105,
                              child: Text(
                                booking.bookingId,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DataCell(
                            SizedBox(
                              width: 105,
                              child: Text(
                                booking.customerName.isEmpty
                                    ? 'Customer'
                                    : booking.customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DataCell(
                            SizedBox(
                              width: 120,
                              child: Text(
                                booking.hallName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          DataCell(Text(_formatDate(booking.bookingDate))),
                          DataCell(Text(_bookingAmount(booking))),
                          DataCell(_bookingStatusBadge(booking.status)),
                          DataCell(
                            IconButton(
                              tooltip: 'View booking details',
                              onPressed: () =>
                                  _showBookingModelDetails(booking),
                              icon: const Icon(
                                Icons.visibility_outlined,
                                color: purple,
                                size: 19,
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
    );
  }

  String _bookingAmount(BookingModel booking) {
    if (booking.totalPrice > 0) {
      return 'PKR ${booking.totalPrice}';
    }
    final hallPrice = double.tryParse(booking.hallPrice);
    if (hallPrice != null && hallPrice > 0) {
      return 'PKR ${hallPrice.toStringAsFixed(0)}';
    }
    return '—';
  }

  Widget _bookingStatusBadge(String status) {
    final lowerStatus = status.trim().toLowerCase();
    final color = switch (lowerStatus) {
      'approved' || 'confirmed' => successGreen,
      'pending' => warningOrange,
      'cancelled' || 'canceled' || 'rejected' => errorRed,
      'completed' => purple,
      _ => purple,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        status,
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  void _showBookingModelDetails(BookingModel booking) {
    _showBookingDetails(
      bookingId: booking.bookingId,
      customer: booking.customerName,
      email: booking.customerEmail,
      phone: booking.phone,
      hall: booking.hallName,
      date: _formatDate(booking.bookingDate),
      guests: booking.guests,
      price: _bookingAmount(booking),
      event: booking.eventType,
      package: booking.packageName,
      status: booking.status,
      payment: booking.paymentStatus,
    );
  }

  Widget _dashboardCard({
    required String title,
    required String subtitle,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: purple.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: heading.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: heading,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF756C7D),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 17),
          child,
        ],
      ),
    );
  }

  Widget _dashboardEmpty(
    String message,
    IconData icon, {
    double height = 180,
  }) {
    return SizedBox(
      height: height,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 35, color: purple.withValues(alpha: 0.55)),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF756C7D),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dashboardMessage({
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: purple.withValues(alpha: 0.14)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: purple, size: 44),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: heading,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF756C7D),
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 14),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }

  // USERS

  Widget _usersPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _usersHero(),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: heading.withValues(alpha: 0.045),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: TextField(
            controller: searchController,
            onChanged: (value) {
              setState(() => searchQuery = value.trim().toLowerCase());
            },
            decoration: InputDecoration(
              hintText: 'Search by name, email, phone or UID...',
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 13,
              ),
              prefixIcon: const Padding(
                padding: EdgeInsets.only(left: 5, right: 2),
                child: Icon(Icons.search_rounded, color: purple, size: 22),
              ),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        searchController.clear();
                        setState(() => searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 17, horizontal: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE8E2F1)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: purple, width: 1.4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(_usersRefreshToken),
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _usersStatePanel(
                  icon: Icons.cloud_off_rounded,
                  title: 'Error loading users',
                  message: snapshot.error.toString(),
                  action: TextButton.icon(
                    onPressed: _refreshCurrentPage,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return _usersStatePanel(
                  icon: Icons.people_alt_rounded,
                  title: 'Loading users',
                  message: 'Fetching registered users...',
                  loading: true,
                );
              }

              final docs = snapshot.data?.docs ?? [];
              final filtered = docs.where((doc) {
                final data = doc.data();
                final searchableValues = [
                  data['name'],
                  data['email'],
                  data['phone'],
                  doc.id,
                ];
                final matchesSearch = searchQuery.isEmpty ||
                    searchableValues.any(
                      (value) =>
                          value.toString().toLowerCase().contains(searchQuery),
                    );
                return matchesSearch;
              }).toList();

              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _userStatistics(docs),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _userResultsHeader(filtered.length),
                    ),
                  ),
                  if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _usersStatePanel(
                        icon: Icons.person_search_rounded,
                        title: docs.isEmpty
                            ? 'No users registered'
                            : 'No users found',
                        message: docs.isEmpty
                            ? 'Registered users will appear here.'
                            : 'Try changing your search.',
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: 16),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _userCard(filtered[index]),
                          ),
                          childCount: filtered.length,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _usersHero() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF542080), Color(0xFF2D084B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -25,
            top: -50,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 20,
                ),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: gold.withValues(alpha: 0.75)),
                ),
                child: const Icon(
                  Icons.people_alt_rounded,
                  color: gold,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'USER DIRECTORY',
                      style: TextStyle(
                        color: gold,
                        fontSize: 10,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Users Management',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'View customers, hall owners and administrators.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFFDCCFE8),
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.auto_awesome_rounded,
                color: gold.withValues(alpha: 0.8),
                size: 22,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _userResultsHeader(int resultCount) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Registered Accounts',
            style: TextStyle(
              color: heading,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: lightPurple,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: purple.withValues(alpha: 0.1)),
          ),
          child: Text(
            '$resultCount ${resultCount == 1 ? 'user' : 'users'}',
            style: const TextStyle(
              color: purple,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _userStatistics(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) {
    var customers = 0;
    var hallOwners = 0;
    var administrators = 0;

    for (final document in documents) {
      final role = (document.data()['role'] ?? '')
          .toString()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s_-]'), '');
      if (role == 'customer') {
        customers++;
      } else if (role == 'hallowner') {
        hallOwners++;
      } else if (role == 'admin' || role == 'administrator') {
        administrators++;
      }
    }

    final statistics = [
      _UserStatistic(
        title: 'Total Users',
        count: documents.length,
        icon: Icons.people_alt_rounded,
        color: purple,
        background: lightPurple,
      ),
      _UserStatistic(
        title: 'Customers',
        count: customers,
        icon: Icons.person_rounded,
        color: const Color(0xFF6851A5),
        background: const Color(0xFFF1EDFA),
      ),
      _UserStatistic(
        title: 'Hall Owners',
        count: hallOwners,
        icon: Icons.apartment_rounded,
        color: const Color(0xFF9A6B16),
        background: const Color(0xFFFFF6DF),
      ),
      _UserStatistic(
        title: 'Administrators',
        count: administrators,
        icon: Icons.admin_panel_settings_rounded,
        color: heading,
        background: const Color(0xFFF0EAF5),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 4 : 2;
        const spacing = 12.0;
        final cardWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: statistics
              .map(
                (statistic) => SizedBox(
                  width: cardWidth,
                  child: _userStatisticCard(statistic),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _userStatisticCard(_UserStatistic statistic) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, statistic.background.withValues(alpha: 0.48)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statistic.color.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: statistic.color.withValues(alpha: 0.07),
            blurRadius: 17,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  statistic.background,
                  statistic.background.withValues(alpha: 0.66),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
            ),
            child: Icon(statistic.icon, color: statistic.color, size: 22),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statistic.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${statistic.count}',
                  style: const TextStyle(
                    color: heading,
                    fontSize: 22,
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

  Widget _userCard(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final name = _value(data['name'], 'Name not provided');
    final email = _value(data['email'], 'Email not provided');
    final phone = _value(data['phone'], 'Phone not provided');
    final role = _value(data['role'], 'Unknown');
    final normalizedRole = role.toLowerCase().replaceAll(' ', '');
    final hasActiveStatus =
        data.containsKey('isActive') && data['isActive'] is bool;
    final createdAt = _dateValue(data['createdAt']);
    final photoUrl = [
      data['photoURL'],
      data['photoUrl'],
      data['profileImageUrl'],
      data['imageUrl'],
    ].map((value) => value?.toString().trim() ?? '').firstWhere(
          (value) => value.isNotEmpty,
          orElse: () => '',
        );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 630;
        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: heading,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            _detail(Icons.email_outlined, email),
            const SizedBox(height: 5),
            _detail(Icons.phone_outlined, phone),
            if (createdAt != null) ...[
              const SizedBox(height: 5),
              _detail(Icons.calendar_today_outlined,
                  'Joined ${_formatDate(createdAt)}'),
            ],
            const SizedBox(height: 9),
            Wrap(
              spacing: 8,
              runSpacing: 7,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _userRoleBadge(role, normalizedRole),
                if (hasActiveStatus) _userStatusBadge(data['isActive'] as bool),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: compact ? constraints.maxWidth - 40 : 270,
                  ),
                  child: Text(
                    'UID: ${document.id}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
        final identity = Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: gold, width: 2),
              ),
              child: CircleAvatar(
                radius: 25,
                backgroundColor: lightPurple,
                foregroundImage:
                    photoUrl.isEmpty ? null : NetworkImage(photoUrl),
                onForegroundImageError: photoUrl.isEmpty ? null : (_, __) {},
                child: Text(
                  name == 'Name not provided' || name.trim().isEmpty
                      ? '?'
                      : name.trim()[0].toUpperCase(),
                  style: const TextStyle(
                    color: purple,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(child: details),
          ],
        );
        final actions = Wrap(
          spacing: 3,
          children: [
            _userActionButton(
              tooltip: 'View user',
              icon: Icons.visibility_outlined,
              color: purple,
              onPressed: () => _showUserDetails(document),
            ),
            _userActionButton(
              tooltip: 'Edit user',
              icon: Icons.edit_outlined,
              color: const Color(0xFF8A65B0),
              onPressed: () => _editUser(document),
            ),
          ],
        );

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Colors.white, Color(0xFFFCFAFE)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: const Color(0xFFE8E1EF)),
            boxShadow: [
              BoxShadow(
                color: purple.withValues(alpha: 0.075),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    identity,
                    const SizedBox(height: 12),
                    Align(alignment: Alignment.centerRight, child: actions),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: identity),
                    const SizedBox(width: 12),
                    actions,
                  ],
                ),
        );
      },
    );
  }

  Widget _userRoleBadge(String role, String normalizedRole) {
    final Color color;
    final Color foreground;
    final IconData icon;
    if (normalizedRole == 'admin') {
      color = heading;
      foreground = Colors.white;
      icon = Icons.verified_user_rounded;
    } else if (normalizedRole == 'hallowner') {
      color = gold.withValues(alpha: 0.28);
      foreground = heading;
      icon = Icons.apartment_rounded;
    } else {
      color = lightPurple;
      foreground = purple;
      icon = Icons.person_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        gradient: normalizedRole == 'admin'
            ? const LinearGradient(
                colors: [Color(0xFF542080), Color(0xFF2D084B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: normalizedRole == 'hallowner'
            ? Border.all(color: gold.withValues(alpha: 0.8))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: foreground, size: 12),
          const SizedBox(width: 5),
          Text(
            _displayUserRole(role),
            style: TextStyle(
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  String _displayUserRole(String role) {
    switch (role.toLowerCase().replaceAll(' ', '')) {
      case 'customer':
        return 'Customer';
      case 'hallowner':
        return 'Hall Owner';
      case 'admin':
        return 'Administrator';
      default:
        return role;
    }
  }

  Widget _userStatusBadge(bool isActive) {
    final color = isActive ? successGreen : errorRed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: color,
            size: 12,
          ),
          const SizedBox(width: 4),
          Text(
            isActive ? 'Active' : 'Inactive',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _userActionButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: color,
        backgroundColor: color.withValues(alpha: 0.09),
        side: BorderSide(color: color.withValues(alpha: 0.14)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
      icon: Icon(icon, size: 20),
    );
  }

  Widget _usersStatePanel({
    required IconData icon,
    required String title,
    required String message,
    bool loading = false,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE9E2EF)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const CircularProgressIndicator(color: purple)
              else
                Icon(icon, size: 43, color: purple),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: heading,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 10),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showUserDetails(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final role = _value(data['role'], 'Unknown');
    final hasActiveStatus =
        data.containsKey('isActive') && data['isActive'] is bool;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('User Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dialogRow('Name', _value(data['name'], 'Name not provided')),
              _dialogRow('Email', _value(data['email'], 'Email not provided')),
              _dialogRow('Phone', _value(data['phone'], 'Phone not provided')),
              _dialogRow('Role', _displayUserRole(role)),
              _dialogRow('Firebase UID', document.id),
              if (hasActiveStatus)
                _dialogRow(
                  'Status',
                  data['isActive'] == true ? 'Active' : 'Inactive',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _editUser(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) async {
    final data = document.data();
    final nameController =
        TextEditingController(text: data['name']?.toString() ?? '');
    final phoneController =
        TextEditingController(text: data['phone']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit User'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Email and role are not editable here.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );

    try {
      if (shouldSave == true) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(document.id)
            .update({
          'name': nameController.text.trim(),
          'phone': phoneController.text.trim(),
        });
        if (!mounted) return;
        setState(() => _usersRefreshToken++);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User profile updated.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update user: $error')),
      );
    } finally {
      nameController.dispose();
      phoneController.dispose();
    }
  }

  // WEDDING HALLS

  Widget _hallsPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Wedding Halls Management',
          style: TextStyle(
            color: heading,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'View halls, locations, prices and capacities.',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: searchController,
          onChanged: (value) {
            setState(() => searchQuery = value.trim().toLowerCase());
          },
          decoration: InputDecoration(
            hintText: 'Search by hall name, city or location...',
            prefixIcon: const Icon(Icons.search_rounded, color: purple),
            suffixIcon: searchQuery.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      searchController.clear();
                      setState(() => searchQuery = '');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: Color(0xFFE4D1F3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: purple, width: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(_hallsRefreshToken),
            stream: FirebaseFirestore.instance.collection('halls').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _hallStatePanel(
                  icon: Icons.cloud_off_rounded,
                  title: 'Unable to load wedding halls',
                  message: snapshot.error.toString(),
                  action: TextButton.icon(
                    onPressed: _refreshCurrentPage,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return _hallStatePanel(
                  icon: Icons.apartment_rounded,
                  title: 'Loading wedding halls',
                  message: 'Fetching registered halls...',
                  loading: true,
                );
              }

              final documents = snapshot.data?.docs ?? [];
              final halls =
                  documents.map(HallModel.fromFirestore).where((hall) {
                if (searchQuery.isEmpty) return true;
                return hall.name.toLowerCase().contains(searchQuery) ||
                    hall.city.toLowerCase().contains(searchQuery) ||
                    hall.location.toLowerCase().contains(searchQuery);
              }).toList();

              if (halls.isEmpty) {
                return _hallStatePanel(
                  icon: Icons.search_off_rounded,
                  title: documents.isEmpty
                      ? 'No wedding halls available'
                      : 'No matching halls found',
                  message: documents.isEmpty
                      ? 'Registered wedding halls will appear here.'
                      : 'Try a different hall name, city or location.',
                );
              }

              return LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 850
                      ? 3
                      : constraints.maxWidth >= 620
                          ? 2
                          : 1;
                  return GridView.builder(
                    padding: const EdgeInsets.only(bottom: 12),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      mainAxisExtent: 430,
                    ),
                    itemCount: halls.length,
                    itemBuilder: (context, index) => _hallCard(halls[index]),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _hallCard(HallModel hall) {
    final isDeleting = _deletingHallIds.contains(hall.id);
    final isUpdating = _updatingHallIds.contains(hall.id);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFECE4F3)),
        boxShadow: [
          BoxShadow(
            color: heading.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 170,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  hall.imageUrl.trim().isEmpty
                      ? _hallImagePlaceholder()
                      : Image.network(
                          hall.imageUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, progress) {
                            if (progress == null) return child;
                            return _hallImagePlaceholder(loading: true);
                          },
                          errorBuilder: (context, error, stackTrace) =>
                              _hallImagePlaceholder(),
                        ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x26000000),
                          Color(0x00000000),
                          Color(0x5C2D084B),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 13,
                    top: 13,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 250),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: purple.withValues(alpha: 0.93),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: gold.withValues(alpha: 0.85),
                        ),
                      ),
                      child: Text(
                        hall.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            hall.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: heading,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _statusBadge(_hallStatusLabel(hall)),
                      ],
                    ),
                    const SizedBox(height: 9),
                    _hallInfoRow(
                      Icons.location_city_rounded,
                      hall.city.isEmpty ? 'City not provided' : hall.city,
                    ),
                    const SizedBox(height: 5),
                    _hallInfoRow(
                      Icons.location_on_outlined,
                      hall.location.isEmpty
                          ? 'Location not provided'
                          : hall.location,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 5),
                    _hallInfoRow(
                      Icons.people_alt_outlined,
                      'Capacity: ${hall.capacity} guests',
                    ),
                    const SizedBox(height: 5),
                    _hallInfoRow(
                      Icons.payments_outlined,
                      'Price: PKR ${_formatHallPrice(hall.price)}',
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Owner UID: ${hall.ownerId.isEmpty ? 'Not provided' : hall.ownerId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 10,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: _hallActionButton(
                            label: 'View',
                            icon: Icons.visibility_outlined,
                            color: purple,
                            onPressed: () => _showHallDetails(hall),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _hallActionButton(
                            label: 'Edit',
                            icon: Icons.edit_outlined,
                            color: purple,
                            isEnabled: !hall.isDeleted,
                            onPressed: () => _editAdminHall(hall),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _hallActionButton(
                            label: hall.isDeleted
                                ? 'Deleted'
                                : hall.isActive
                                    ? 'Suspend'
                                    : 'Reactivate',
                            icon: hall.isDeleted
                                ? Icons.delete_forever_outlined
                                : hall.isActive
                                    ? Icons.pause_circle_outline_rounded
                                    : Icons.play_circle_outline_rounded,
                            color: hall.isDeleted
                                ? Colors.grey
                                : hall.isActive
                                    ? warningOrange
                                    : successGreen,
                            isLoading: isUpdating,
                            isEnabled: !hall.isDeleted,
                            onPressed: () => _confirmHallStatusChange(
                              hall,
                              isActive: !hall.isActive,
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _hallActionButton(
                            label: 'Delete',
                            icon: Icons.delete_outline_rounded,
                            color: errorRed,
                            isLoading: isDeleting,
                            isEnabled: !hall.isDeleted,
                            onPressed: () => _confirmDeleteHall(hall),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hallImagePlaceholder({bool loading = false}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF4ECFA), Color(0xFFE8D8F4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: loading
            ? const CircularProgressIndicator(color: purple)
            : const Icon(
                Icons.church_rounded,
                color: purple,
                size: 52,
              ),
      ),
    );
  }

  Widget _hallInfoRow(
    IconData icon,
    String value, {
    int maxLines = 1,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: purple),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 12,
              height: 1.25,
            ),
          ),
        ),
      ],
    );
  }

  Widget _hallActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
    bool isLoading = false,
    bool isEnabled = true,
  }) {
    return OutlinedButton.icon(
      onPressed: isLoading || !isEnabled ? null : onPressed,
      icon: isLoading
          ? SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: color,
              ),
            )
          : Icon(icon, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.55)),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
    );
  }

  Widget _hallStatePanel({
    required IconData icon,
    required String title,
    required String message,
    bool loading = false,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE9E2EF)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const CircularProgressIndicator(color: purple)
              else
                Icon(icon, size: 45, color: purple),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: heading,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 12),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showHallDetails(HallModel hall) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 220,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                    child: hall.imageUrl.trim().isEmpty
                        ? _hallImagePlaceholder()
                        : Image.network(
                            hall.imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _hallImagePlaceholder(),
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hall.name,
                        style: const TextStyle(
                          color: heading,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _dialogRow('City', hall.city),
                      _dialogRow('Location', hall.location),
                      _dialogRow('Capacity', '${hall.capacity} guests'),
                      _dialogRow(
                        'Price',
                        'PKR ${_formatHallPrice(hall.price)}',
                      ),
                      _dialogRow(
                        'Status',
                        _hallStatusLabel(hall),
                      ),
                      _dialogRow('Owner UID', hall.ownerId),
                      _dialogRow('Hall ID', hall.id),
                      _dialogRow(
                        'Description',
                        hall.description.isEmpty
                            ? 'No description provided'
                            : hall.description,
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Close'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editAdminHall(HallModel hall) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddHallScreen(hall: hall),
      ),
    );

    if (!mounted || result != true) return;
    setState(() => _hallsRefreshToken++);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Wedding hall updated successfully.'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: successGreen,
      ),
    );
  }

  String _hallStatusLabel(HallModel hall) {
    if (hall.isDeleted) return 'Deleted';
    return hall.isActive ? 'Active' : 'Suspended';
  }

  Future<void> _confirmHallStatusChange(
    HallModel hall, {
    required bool isActive,
  }) async {
    if (hall.isDeleted || _updatingHallIds.contains(hall.id)) return;

    if (!isActive) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Suspend Wedding Hall?'),
          content: Text(
            '"${hall.name}" will be hidden from customers and will not accept new bookings. '
            'Existing bookings and payment records will remain unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: warningOrange),
              child: const Text('Suspend Hall'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }

    setState(() => _updatingHallIds.add(hall.id));
    try {
      await _hallService.setHallActiveStatus(
        hallId: hall.id,
        isActive: isActive,
      );

      String? notificationError;
      if (!isActive && hall.ownerId.trim().isNotEmpty) {
        try {
          await _notificationService.createNotification(
            userId: hall.ownerId,
            title: 'Wedding Hall Suspended',
            message:
                'Your wedding hall "${hall.name}" has been suspended by an administrator. It is hidden from customers and cannot receive new bookings. Existing bookings and payment records are unchanged.',
            type: 'hall_suspended',
            hallId: hall.id,
          );
        } catch (error) {
          notificationError = error.toString();
        }
      }

      if (!mounted) return;
      setState(() => _hallsRefreshToken++);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            notificationError == null
                ? (isActive
                    ? 'Wedding hall reactivated.'
                    : 'Wedding hall suspended.')
                : 'Hall suspended, but the owner notification could not be sent: $notificationError',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor:
              notificationError == null ? successGreen : warningOrange,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to update hall status: $error'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _updatingHallIds.remove(hall.id));
    }
  }

  Future<void> _confirmDeleteHall(HallModel hall) async {
    if (hall.isDeleted || _deletingHallIds.contains(hall.id)) return;
    setState(() => _deletingHallIds.add(hall.id));

    try {
      final records = await _hallService.getHallRecordCounts(hall.id);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(Icons.archive_outlined, color: errorRed),
          title: const Text('Delete Wedding Hall?'),
          content: Text(
            '"${hall.name}" will be archived and removed from customer listings.\n\n'
            'Related records: ${records.bookings} bookings and ${records.payments} payments.\n\n'
            'This is a safe soft delete. Hall details, bookings, payments, commissions and other financial history will be retained. No new bookings will be accepted.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: errorRed),
              child: const Text('Archive Hall'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;

      await _hallService.archiveHall(hall.id);
      if (!mounted) return;
      setState(() => _hallsRefreshToken++);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Wedding hall archived. Historical records were retained.',
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: successGreen,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to archive wedding hall: $error'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _deletingHallIds.remove(hall.id));
    }
  }

  String _formatHallPrice(int price) {
    final digits = price.toString();
    return digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
  }

  // BOOKINGS

  Widget _bookingsPage() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      key: ValueKey(_bookingsRefreshToken),
      stream: FirebaseFirestore.instance.collection('bookings').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _bookingStatePanel(
            icon: Icons.cloud_off_rounded,
            title: 'Unable to load bookings',
            message: snapshot.error.toString(),
            action: TextButton.icon(
              onPressed: _refreshCurrentPage,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _bookingStatePanel(
            icon: Icons.calendar_month_rounded,
            title: 'Loading bookings',
            message: 'Fetching live reservations...',
            loading: true,
          );
        }

        final bookings =
            (snapshot.data?.docs ?? []).map(BookingModel.fromFirestore).toList()
              ..sort((first, second) {
                final firstDate =
                    first.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                final secondDate =
                    second.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                return secondDate.compareTo(firstDate);
              });

        final query = searchQuery.trim().toLowerCase();
        final searchedBookings = bookings.where((booking) {
          if (query.isEmpty) return true;
          final searchableValues = [
            booking.id,
            booking.bookingId,
            booking.customerName,
            booking.customerEmail,
            booking.phone,
            booking.hallName,
            booking.eventType,
            booking.packageName,
            booking.status,
            booking.paymentStatus,
          ];
          return searchableValues.any(
            (value) => value.toLowerCase().contains(query),
          );
        }).toList();
        final visibleBookings = searchedBookings
            .where(
              (booking) => _bookingMatchesFilter(booking, _bookingStatusFilter),
            )
            .toList();

        final compact = MediaQuery.sizeOf(context).width < 600;
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _bookingsHero(bookings.length),
                  const SizedBox(height: 18),
                  _bookingStatistics(bookings),
                  const SizedBox(height: 17),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: purple.withValues(alpha: 0.06),
                          blurRadius: 16,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: searchController,
                      onChanged: (value) {
                        setState(
                          () => searchQuery = value.trim().toLowerCase(),
                        );
                      },
                      decoration: InputDecoration(
                        hintText:
                            'Search by customer, hall, booking ID or status...',
                        hintStyle: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: compact ? 12 : 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: purple,
                        ),
                        suffixIcon: searchQuery.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  searchController.clear();
                                  setState(() => searchQuery = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 15,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: Color(0xFFE8E2F1)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide:
                              const BorderSide(color: purple, width: 1.4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 13),
                  _bookingFilterTabs(bookings),
                  const SizedBox(height: 15),
                ],
              ),
            ),
            if (visibleBookings.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _bookingStatePanel(
                  icon: bookings.isEmpty
                      ? Icons.event_busy_rounded
                      : Icons.search_off_rounded,
                  title: bookings.isEmpty
                      ? 'No bookings available'
                      : 'No matching bookings',
                  message: bookings.isEmpty
                      ? 'New reservations will appear here.'
                      : 'Try another search or booking status.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _bookingCard(visibleBookings[index]),
                    ),
                    childCount: visibleBookings.length,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _bookingsHero(int totalBookings) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF542080), Color(0xFF2D084B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.2),
            blurRadius: 19,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -24,
            top: -55,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 20,
                ),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: gold.withValues(alpha: 0.75)),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: gold,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'RESERVATION OVERVIEW',
                      style: TextStyle(
                        color: gold,
                        fontSize: 10,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bookings Management',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 19 : 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manage reservations and payment status',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: compact ? 10 : 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: gold.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$totalBookings',
                        style: const TextStyle(
                          color: gold,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        totalBookings == 1 ? 'BOOKING' : 'BOOKINGS',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          letterSpacing: 0.6,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _bookingStatistics(List<BookingModel> bookings) {
    final total = bookings.length;
    final completed = bookings
        .where((booking) => booking.status.trim().toLowerCase() == 'completed')
        .length;
    final pending = bookings
        .where((booking) => booking.status.trim().toLowerCase() == 'pending')
        .length;
    final cancelled = bookings.where((booking) {
      final status = booking.status.trim().toLowerCase();
      return status == 'cancelled' || status == 'canceled';
    }).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 2 : 1;
        const spacing = 18.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        final stats = [
          (
            'Total Bookings',
            total,
            Icons.calendar_month_rounded,
            purple,
            lightPurple,
          ),
          (
            'Completed',
            completed,
            Icons.task_alt_rounded,
            successGreen,
            const Color(0xFFEAF7ED),
          ),
          (
            'Pending',
            pending,
            Icons.hourglass_top_rounded,
            warningOrange,
            const Color(0xFFFFF4E3),
          ),
          (
            'Cancelled',
            cancelled,
            Icons.event_busy_rounded,
            errorRed,
            const Color(0xFFFFECEC),
          ),
        ];

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: stats
              .map(
                (stat) => SizedBox(
                  width: width,
                  child: _bookingStatCard(
                    title: stat.$1,
                    count: stat.$2,
                    icon: stat.$3,
                    accent: stat.$4,
                    tint: stat.$5,
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _bookingStatCard({
    required String title,
    required int count,
    required IconData icon,
    required Color accent,
    required Color tint,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 108),
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            Color.alphaBlend(tint.withValues(alpha: 0.5), Colors.white),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: accent.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.075),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [tint, tint.withValues(alpha: 0.62)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
            ),
            child: Icon(icon, color: accent, size: 23),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$count',
                  style: const TextStyle(
                    color: heading,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingFilterTabs(List<BookingModel> bookings) {
    final tabs = <MapEntry<String, String>>[
      const MapEntry('all', 'All Bookings'),
      const MapEntry('completed', 'Completed'),
      const MapEntry('pending', 'Pending'),
      const MapEntry('cancelled', 'Cancelled'),
      const MapEntry('approved', 'Approved'),
      const MapEntry('rejected', 'Rejected'),
    ];
    const knownStatuses = {
      'completed',
      'pending',
      'cancelled',
      'canceled',
      'approved',
      'confirmed',
      'rejected',
    };
    final additionalStatuses = bookings
        .map((booking) => booking.status.trim())
        .where(
          (status) =>
              status.isNotEmpty &&
              !knownStatuses.contains(status.toLowerCase()),
        )
        .toSet()
        .toList()
      ..sort((first, second) => first.toLowerCase().compareTo(
            second.toLowerCase(),
          ));
    tabs.addAll(
      additionalStatuses.map(
        (status) => MapEntry('custom:${status.toLowerCase()}', status),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: tabs.map((tab) {
          final selected = _bookingStatusFilter == tab.key;
          final count = bookings
              .where((booking) => _bookingMatchesFilter(booking, tab.key))
              .length;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: selected ? purple : Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => setState(() => _bookingStatusFilter = tab.key),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? purple : purple.withValues(alpha: 0.14),
                    ),
                    gradient: selected
                        ? const LinearGradient(
                            colors: [purple, Color(0xFF7442A0)],
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tab.value,
                        style: TextStyle(
                          color: selected ? Colors.white : purple,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white.withValues(alpha: 0.18)
                              : lightPurple,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          '$count',
                          style: TextStyle(
                            color: selected ? Colors.white : purple,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  bool _bookingMatchesFilter(BookingModel booking, String filter) {
    final status = booking.status.trim().toLowerCase();
    switch (filter) {
      case 'all':
        return true;
      case 'completed':
      case 'pending':
      case 'rejected':
        return status == filter;
      case 'cancelled':
        return status == 'cancelled' || status == 'canceled';
      case 'approved':
        return status == 'approved' || status == 'confirmed';
      default:
        return filter.startsWith('custom:') &&
            status == filter.substring('custom:'.length);
    }
  }

  Widget _bookingCard(BookingModel booking) {
    final isUpdating = _updatingBookingIds.contains(booking.id);
    final isDeleting = _deletingBookingIds.contains(booking.id);
    final status = booking.status.trim().toLowerCase();
    final isFinal = status == 'cancelled' ||
        status == 'canceled' ||
        status == 'rejected' ||
        status == 'completed';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFFCFAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: gold.withValues(alpha: 0.42)),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.08),
            blurRadius: 19,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          final image = Container(
            width: wide ? 220 : double.infinity,
            height: wide ? 195 : 170,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  gold.withValues(alpha: 0.8),
                  purple.withValues(alpha: 0.4),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _bookingHallImage(booking),
            ),
          );
          final details = _bookingCardDetails(booking);
          final actions = _bookingAdminActions(
            booking,
            allowStatusChange: !isFinal,
            isUpdating: isUpdating,
            isDeleting: isDeleting,
          );

          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                image,
                const SizedBox(height: 15),
                details,
                const Divider(height: 25),
                actions,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  image,
                  const SizedBox(width: 18),
                  Expanded(child: details),
                ],
              ),
              const Divider(height: 25),
              actions,
            ],
          );
        },
      ),
    );
  }

  Widget _bookingHallImage(BookingModel booking) {
    if (booking.hallId.trim().isEmpty) {
      return _bookingImagePlaceholder();
    }

    final hallFuture = _bookingHallFutures.putIfAbsent(
      booking.hallId,
      () async {
        final document = await FirebaseFirestore.instance
            .collection('halls')
            .doc(
              booking.hallId,
            )
            .get();
        return document.exists ? HallModel.fromFirestore(document) : null;
      },
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: FutureBuilder<HallModel?>(
        future: hallFuture,
        builder: (context, snapshot) {
          final imageUrl = snapshot.data?.imageUrl.trim() ?? '';
          if (snapshot.connectionState == ConnectionState.waiting ||
              imageUrl.isEmpty) {
            return _bookingImagePlaceholder();
          }
          return Image.network(
            imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                _bookingImagePlaceholder(),
          );
        },
      ),
    );
  }

  Widget _bookingImagePlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF1E9FA), Color(0xFFFFF8E8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -34,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: gold.withValues(alpha: 0.3),
                  width: 12,
                ),
              ),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.86),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: purple.withValues(alpha: 0.08),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.apartment_rounded,
                    size: 28,
                    color: purple,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Wedding Hall',
                  style: TextStyle(
                    color: heading,
                    fontSize: 11,
                    letterSpacing: 0.4,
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

  Widget _bookingCardDetails(BookingModel booking) {
    final amount = _bookingAmount(booking);
    final package = booking.packageName.trim();
    final event = booking.eventType.trim();
    final details = <(IconData, String, String)>[
      (
        Icons.person_outline_rounded,
        'Customer',
        _value(booking.customerName, 'Customer')
      ),
      (
        Icons.email_outlined,
        'Email',
        _value(booking.customerEmail, 'Not provided')
      ),
      (Icons.phone_outlined, 'Phone', _value(booking.phone, 'Not provided')),
      (
        Icons.calendar_today_outlined,
        'Booking Date',
        _formatDate(booking.bookingDate),
      ),
      (Icons.groups_rounded, 'Guests', '${booking.guests}'),
      (Icons.payments_outlined, 'Total Amount', amount),
      if (package.isNotEmpty) (Icons.card_giftcard_rounded, 'Package', package),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = constraints.maxWidth >= 520
            ? (constraints.maxWidth - 14) / 2
            : constraints.maxWidth;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _value(booking.hallName, 'Wedding Hall'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: heading,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Booking ID: ${_value(booking.bookingId, booking.id)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showBookingModelDetails(booking),
                  icon: const Icon(Icons.visibility_outlined, size: 17),
                  label: const Text('View Details'),
                  style: TextButton.styleFrom(
                    foregroundColor: purple,
                    backgroundColor: lightPurple,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: [
                _bookingStatusChip(booking.status, payment: false),
                _bookingStatusChip(booking.paymentStatus, payment: true),
                if (event.isNotEmpty) _bookingEventBadge(event),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: details
                  .map(
                    (detail) => SizedBox(
                      width: tileWidth,
                      child: _bookingInfoItem(
                        icon: detail.$1,
                        label: detail.$2,
                        value: detail.$3,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        );
      },
    );
  }

  Widget _bookingAdminActions(
    BookingModel booking, {
    required bool allowStatusChange,
    required bool isUpdating,
    required bool isDeleting,
  }) {
    final buttons = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: !allowStatusChange || isUpdating
              ? null
              : () => _selectBookingStatus(booking),
          icon: isUpdating
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.edit_calendar_outlined, size: 17),
          label: const Text('Update Status'),
          style: _bookingActionStyle(purple),
        ),
        OutlinedButton.icon(
          onPressed: () => _manageBookingPayment(booking),
          icon: const Icon(Icons.account_balance_wallet_outlined, size: 17),
          label: const Text('Manage Payment'),
          style: _bookingActionStyle(purple),
        ),
        OutlinedButton.icon(
          onPressed: isDeleting ? null : () => _deleteBooking(booking),
          icon: isDeleting
              ? const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(errorRed),
                  ),
                )
              : const Icon(Icons.delete_outline_rounded, size: 17),
          label: const Text('Delete Booking'),
          style: _bookingActionStyle(errorRed),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            lightPurple.withValues(alpha: 0.86),
            const Color(0xFFFFF8E8).withValues(alpha: 0.72),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: purple.withValues(alpha: 0.08)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final label = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.settings_rounded, color: purple, size: 19),
              const SizedBox(width: 8),
              const Text(
                'Admin Actions',
                style: TextStyle(
                  color: heading,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          );
          if (constraints.maxWidth < 760) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                const SizedBox(height: 8),
                buttons,
              ],
            );
          }
          return Row(
            children: [
              label,
              const Spacer(),
              buttons,
            ],
          );
        },
      ),
    );
  }

  ButtonStyle _bookingActionStyle(Color color) {
    return OutlinedButton.styleFrom(
      foregroundColor: color,
      backgroundColor: color.withValues(alpha: 0.045),
      side: BorderSide(color: color.withValues(alpha: 0.28)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    );
  }

  Widget _bookingInfoItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: lightPurple.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: purple.withValues(alpha: 0.06)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: purple.withValues(alpha: 0.82)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: heading,
                    fontSize: 12,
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

  Widget _bookingStatusChip(String label, {required bool payment}) {
    final normalized = label.trim().toLowerCase();
    final color = payment
        ? switch (normalized) {
            'paid' || 'success' => successGreen,
            'unpaid' || 'pending' => warningOrange,
            'failed' || 'rejected' || 'cancelled' => errorRed,
            'refunded' => purple,
            _ => Colors.blueGrey,
          }
        : switch (normalized) {
            'approved' || 'confirmed' || 'completed' => successGreen,
            'pending' => warningOrange,
            'cancelled' || 'canceled' || 'rejected' => errorRed,
            _ => purple,
          };

    final icon = payment
        ? Icons.payments_rounded
        : switch (normalized) {
            'approved' || 'confirmed' || 'completed' => Icons.check_circle,
            'pending' => Icons.hourglass_top_rounded,
            'cancelled' || 'canceled' || 'rejected' => Icons.cancel_rounded,
            _ => Icons.event_note_rounded,
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 5),
          Text(
            '${payment ? 'Payment' : 'Booking'}: ${label.isEmpty ? 'Unknown' : label}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingEventBadge(String eventType) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: warningOrange.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.celebration_outlined,
            color: Color(0xFFB96800),
            size: 14,
          ),
          const SizedBox(width: 5),
          Text(
            eventType,
            style: const TextStyle(
              color: Color(0xFFB96800),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingStatePanel({
    required IconData icon,
    required String title,
    required String message,
    bool loading = false,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: purple.withValues(alpha: 0.12)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const CircularProgressIndicator(color: purple)
              else
                Icon(icon, color: purple, size: 42),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: heading,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 12),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectBookingStatus(BookingModel booking) async {
    const standardStatuses = [
      'Pending',
      'Approved',
      'Confirmed',
      'Rejected',
      'Completed',
      'Cancelled',
    ];
    var selectedStatus = booking.status;
    final options = <String>{
      ...standardStatuses,
      if (booking.status.trim().isNotEmpty) booking.status,
    }.toList();
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Update Booking Status'),
          content: DropdownButton<String>(
            value: selectedStatus,
            isExpanded: true,
            items: options
                .map(
                  (status) => DropdownMenuItem(
                    value: status,
                    child: Text(status),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                setDialogState(() => selectedStatus = value);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, selectedStatus),
              style: ElevatedButton.styleFrom(
                backgroundColor: purple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
    if (selected == null || selected == booking.status || !mounted) return;
    await _changeBookingStatus(booking.id, selected);
  }

  Future<void> _manageBookingPayment(BookingModel booking) async {
    try {
      final payment =
          await _paymentService.getBookingPayment(booking.bookingId);
      if (!mounted) return;

      if (payment == null) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Payment Details'),
            content: const Text(
              'No payment record is associated with this booking yet. '
              'The booking payment status shown on its card is the current record.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Close'),
              ),
            ],
          ),
        );
        return;
      }

      final canReviewPayment = _isManualPaymentPending(payment);

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Manage Payment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _dialogRow('Payment ID', payment.id),
                _dialogRow('Booking ID', payment.bookingId),
                if (payment.customerName.isNotEmpty)
                  _dialogRow('Customer', payment.customerName),
                if (payment.hallName.isNotEmpty)
                  _dialogRow('Wedding Hall', payment.hallName),
                _dialogRow('Payment Method',
                    _value(payment.paymentMethod, 'Not provided')),
                _dialogRow(
                  'Payment Status',
                  _paymentStatusLabel(payment.paymentStatus),
                ),
                if (payment.transactionReference != null)
                  _dialogRow(
                    'Transaction Reference',
                    payment.transactionReference!,
                  ),
                if (payment.reviewedBy != null)
                  _dialogRow('Verified By', payment.reviewedBy!),
                if (payment.reviewedAt != null)
                  _dialogRow(
                    'Verified At',
                    _formatDate(payment.reviewedAt!),
                  ),
                if (payment.rejectionReason != null)
                  _dialogRow('Review note', payment.rejectionReason!),
                _dialogRow(
                    'Total Amount', _formatCurrency(payment.totalAmount)),
                _dialogRow(
                  'Platform Commission',
                  _formatCurrency(payment.commissionAmount),
                ),
                _dialogRow(
                    'Hall Owner Share', _formatCurrency(payment.ownerAmount)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
            if (payment.proofStoragePath != null)
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(dialogContext);
                  await _viewPaymentProof(payment);
                },
                icon: const Icon(Icons.receipt_long_rounded),
                label: const Text('View proof'),
              ),
            if (canReviewPayment) ...[
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _reviewPayment(payment: payment, approve: false);
                },
                child: const Text(
                  'Reject',
                  style: TextStyle(color: errorRed),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _reviewPayment(payment: payment, approve: true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: successGreen,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Approve'),
              ),
            ],
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load payment details: $error'),
          backgroundColor: errorRed,
        ),
      );
    }
  }

  Future<void> _deleteBooking(BookingModel booking) async {
    final bookingId = _value(booking.bookingId, booking.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded, color: errorRed),
        title: const Text('Delete Booking?'),
        content: Text(
          'Delete booking $bookingId for ${_value(booking.hallName, 'this hall')}? '
          'Bookings with payment records, active statuses, or a blocked hall date '
          'cannot be deleted. Financial records will not be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: errorRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingBookingIds.add(booking.id));
    try {
      await _bookingService.deleteAdminBooking(documentId: booking.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Booking deleted. Related payment records were preserved.'),
          backgroundColor: successGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Booking was not deleted: $error'),
          backgroundColor: errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _deletingBookingIds.remove(booking.id));
      }
    }
  }

  void _showBookingDetails({
    required String bookingId,
    required String customer,
    required String email,
    required String phone,
    required String hall,
    required String date,
    required int guests,
    required String price,
    required String event,
    required String package,
    required String status,
    required String payment,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Booking Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dialogRow('Booking ID', bookingId),
              _dialogRow('Customer', customer),
              _dialogRow('Email', email),
              _dialogRow('Phone', phone),
              _dialogRow('Wedding Hall', hall),
              _dialogRow('Booking Date', date),
              _dialogRow('Guests', '$guests'),
              _dialogRow('Price', price),
              _dialogRow('Event Type', event),
              _dialogRow('Package', package),
              _dialogRow('Booking Status', status),
              _dialogRow('Payment Status', payment),
              const Divider(height: 22),
              const Text(
                'Payment Record',
                style: TextStyle(
                  color: heading,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              FutureBuilder<PaymentModel?>(
                future: _paymentService.getBookingPayment(bookingId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Text(
                      'Payment details could not be loaded: ${snapshot.error}',
                      style: const TextStyle(color: errorRed, fontSize: 12),
                    );
                  }
                  final paymentRecord = snapshot.data;
                  if (paymentRecord == null) {
                    return const Text(
                      'No payment record is associated with this booking.',
                      style: TextStyle(color: Color(0xFF756C7D), fontSize: 12),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _dialogRow('Payment ID', paymentRecord.id),
                      _dialogRow('Method', paymentRecord.paymentMethod),
                      _dialogRow('Record Status', paymentRecord.paymentStatus),
                      _dialogRow(
                        'Total Amount',
                        _formatCurrency(paymentRecord.totalAmount),
                      ),
                      _dialogRow(
                        'Commission',
                        _formatCurrency(paymentRecord.commissionAmount),
                      ),
                      _dialogRow(
                        'Hall Owner Share',
                        _formatCurrency(paymentRecord.ownerAmount),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // PAYMENTS MANAGEMENT

  bool _isManualPaymentPending(PaymentModel payment) {
    return payment.paymentStatus.trim().toLowerCase() ==
            'pending_verification' &&
        const {
          'manual_bank_transfer',
          'manual_easypaisa',
          'manual_jazzcash',
        }.contains(payment.paymentMode) &&
        payment.proofStoragePath?.trim().isNotEmpty == true;
  }

  String _paymentStatusLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'success':
      case 'paid':
      case 'verified':
        return 'Verified';
      case 'pending_verification':
      case 'pending verification':
        return 'Pending Verification';
      case 'failed':
      case 'rejected':
        return 'Rejected';
      case 'unpaid':
        return 'Unpaid';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  Future<void> _reviewPayment({
    required PaymentModel payment,
    required bool approve,
  }) async {
    final rejectionController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(approve ? 'Verify payment' : 'Reject payment proof'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              approve
                  ? 'Confirm that the transfer details match funds received in the account. A screenshot alone is not verification.'
                  : 'Give the customer a reason so they can correct and '
                      'resubmit their transfer proof.',
            ),
            if (!approve) ...[
              const SizedBox(height: 14),
              TextField(
                controller: rejectionController,
                maxLength: 500,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason for rejection',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: approve ? successGreen : errorRed,
              foregroundColor: Colors.white,
            ),
            child: Text(approve ? 'Confirm verified' : 'Reject proof'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      rejectionController.dispose();
      return;
    }

    final rejectionReason = rejectionController.text.trim();
    rejectionController.dispose();

    try {
      if (approve) {
        await _paymentService.approvePayment(payment.id);
      } else {
        if (rejectionReason.isEmpty) {
          throw Exception('A rejection reason is required.');
        }
        await _paymentService.rejectPayment(
          paymentId: payment.id,
          reason: rejectionReason,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'Payment verified. Booking confirmed.'
                : 'Payment proof rejected. Customer can resubmit.',
          ),
          backgroundColor: approve ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment update failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _viewPaymentProof(PaymentModel payment) async {
    try {
      final bytes = await _paymentService.downloadPaymentProof(payment);
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => Dialog(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Submitted payment proof',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Text(
                  'Transaction reference: '
                  '${_value(payment.transactionReference, 'Not provided')}',
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: InteractiveViewer(
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Text(
                        'The submitted image could not be displayed.',
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Independently verify the funds with the bank before approval. '
                  'This image is not verification by itself.',
                  style: TextStyle(color: warningOrange),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load payment proof: $error'),
          backgroundColor: errorRed,
        ),
      );
    }
  }

  Widget _paymentsPage() {
    return StreamBuilder<List<PaymentModel>>(
      stream: _paymentService.getAllPayments(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _dashboardMessage(
            icon: Icons.cloud_off_rounded,
            title: 'Unable to load payments',
            message:
                'Check administrator access and Firestore rules.\n${snapshot.error}',
            action: TextButton.icon(
              onPressed: _refreshCurrentPage,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _usersStatePanel(
            icon: Icons.payments_rounded,
            title: 'Loading payments',
            message: 'Fetching live payment records...',
            loading: true,
          );
        }

        final payments = snapshot.data ?? [];
        final query = searchQuery.trim().toLowerCase();
        final filteredPayments = payments.where((payment) {
          final fields = [
            payment.id,
            payment.bookingId,
            payment.customerId,
            payment.ownerId,
            payment.paymentMethod,
            payment.paymentStatus,
          ];
          return query.isEmpty ||
              fields.any((field) => field.toLowerCase().contains(query));
        }).toList();

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _paymentsHero(payments.length),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                const PaymentMethodsSettingsScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.settings_rounded),
                      label: const Text('Manage Payment Methods'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: purple,
                        side: BorderSide(color: gold.withValues(alpha: 0.8)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _paymentStatistics(payments),
                  const SizedBox(height: 17),
                  _paymentSearchField(),
                  const SizedBox(height: 16),
                  _paymentResultsHeader(filteredPayments.length),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            if (filteredPayments.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _emptyPanel(
                  payments.isEmpty
                      ? 'No payment requests found.'
                      : 'No payments match your search.',
                  payments.isEmpty
                      ? Icons.payments_outlined
                      : Icons.search_off_rounded,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 13),
                      child: _paymentCard(filteredPayments[index]),
                    ),
                    childCount: filteredPayments.length,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _paymentsHero(int total) {
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF542080), Color(0xFF2D084B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.2),
            blurRadius: 19,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -24,
            top: -55,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 20,
                ),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: gold.withValues(alpha: 0.75)),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: gold,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PAYMENT LEDGER',
                      style: TextStyle(
                        color: gold,
                        fontSize: 10,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Payments Management',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 19 : 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Review payment requests and commission details',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: compact ? 10 : 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: gold.withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$total',
                        style: const TextStyle(
                          color: gold,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Text(
                        'RECORDS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          letterSpacing: 0.6,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _paymentStatistics(List<PaymentModel> payments) {
    final successful = payments
        .where((payment) =>
            payment.paymentStatus.trim().toLowerCase() == 'success')
        .length;
    final pending = payments
        .where((payment) =>
            payment.paymentStatus.trim().toLowerCase() ==
            'pending_verification')
        .length;
    final failed = payments.where((payment) {
      final status = payment.paymentStatus.trim().toLowerCase();
      return status == 'failed' || status == 'rejected';
    }).length;
    final items = [
      _PaymentStatistic(
        title: 'Total Payments',
        count: payments.length,
        icon: Icons.receipt_long_rounded,
        color: purple,
        tint: lightPurple,
      ),
      _PaymentStatistic(
        title: 'Successful',
        count: successful,
        icon: Icons.check_circle_rounded,
        color: successGreen,
        tint: const Color(0xFFEAF7ED),
      ),
      _PaymentStatistic(
        title: 'Pending Review',
        count: pending,
        icon: Icons.hourglass_top_rounded,
        color: warningOrange,
        tint: const Color(0xFFFFF4E3),
      ),
      _PaymentStatistic(
        title: 'Failed',
        count: failed,
        icon: Icons.cancel_rounded,
        color: errorRed,
        tint: const Color(0xFFFFECEC),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 2 : 1;
        const spacing = 12.0;
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items
              .map(
                (item) => SizedBox(
                  width: width,
                  child: _paymentStatisticCard(item),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _paymentStatisticCard(_PaymentStatistic item) {
    return Container(
      constraints: const BoxConstraints(minHeight: 94),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, item.tint.withValues(alpha: 0.58)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: item.color.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
            color: item.color.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: item.tint,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white),
            ),
            child: Icon(item.icon, color: item.color, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${item.count}',
                  style: const TextStyle(
                    color: heading,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.055),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: TextField(
        controller: searchController,
        onChanged: (value) {
          setState(() => searchQuery = value.trim().toLowerCase());
        },
        decoration: InputDecoration(
          hintText: 'Search by payment, booking, customer, owner or method...',
          hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 12),
          prefixIcon: const Icon(Icons.search_rounded, color: purple),
          suffixIcon: searchQuery.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    searchController.clear();
                    setState(() => searchQuery = '');
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE8E2F1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: purple, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _paymentResultsHeader(int resultCount) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Payment Records',
            style: TextStyle(
              color: heading,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: lightPurple,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: purple.withValues(alpha: 0.1)),
          ),
          child: Text(
            '$resultCount ${resultCount == 1 ? 'record' : 'records'}',
            style: const TextStyle(
              color: purple,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _paymentCard(PaymentModel payment) {
    final status = payment.paymentStatus.trim().toLowerCase();
    final isPending = _isManualPaymentPending(payment);
    final statusColor = switch (status) {
      'success' => successGreen,
      'failed' || 'rejected' => errorRed,
      _ => warningOrange,
    };
    final details = <(IconData, String, String)>[
      (Icons.confirmation_number_outlined, 'Booking ID', payment.bookingId),
      if (payment.hallName.isNotEmpty)
        (Icons.apartment_rounded, 'Wedding Hall', payment.hallName),
      if (payment.customerName.isNotEmpty)
        (Icons.person_outline_rounded, 'Customer', payment.customerName),
      (Icons.person_outline_rounded, 'Customer ID', payment.customerId),
      (Icons.apartment_rounded, 'Owner ID', payment.ownerId),
      if (payment.transactionReference != null)
        (
          Icons.receipt_long_outlined,
          'Transaction Reference',
          payment.transactionReference!,
        ),
      (
        Icons.calendar_today_outlined,
        'Created',
        _formatDate(payment.createdAt),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFFCFAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gold.withValues(alpha: 0.36)),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF1E9FA), Color(0xFFFFF5DB)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: gold.withValues(alpha: 0.45)),
                ),
                child: const Icon(
                  Icons.payments_rounded,
                  color: purple,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _value(payment.paymentMethod, 'Payment method'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: heading,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Payment ID: ${payment.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _paymentStatusBadge(
                _paymentStatusLabel(payment.paymentStatus).toUpperCase(),
                statusColor,
              ),
            ],
          ),
          const SizedBox(height: 15),
          if (payment.proofStoragePath != null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _viewPaymentProof(payment),
                icon: const Icon(Icons.visibility_rounded),
                label: const Text('Review payment proof'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 650 ? 2 : 1;
              const spacing = 9.0;
              final width =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: details
                    .map(
                      (detail) => SizedBox(
                        width: width,
                        child: _paymentMetaTile(
                          icon: detail.$1,
                          label: detail.$2,
                          value: detail.$3,
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF8F6FA), Color(0xFFFFFAEC)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: gold.withValues(alpha: 0.25)),
            ),
            child: Column(
              children: [
                _paymentAmountRow('Total Booking Amount', payment.totalAmount),
                const SizedBox(height: 10),
                _paymentAmountRow(
                  'Platform Commission (3%)',
                  payment.commissionAmount,
                  valueColor: successGreen,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1),
                ),
                _paymentAmountRow(
                  'Hall Owner Share (97%)',
                  payment.ownerAmount,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: statusColor.withValues(alpha: 0.15)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isPending
                      ? Icons.hourglass_top_rounded
                      : status == 'success'
                          ? Icons.check_circle_rounded
                          : Icons.info_outline_rounded,
                  color: statusColor,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Text(
                  'Payment Status: '
                  '${_paymentStatusLabel(payment.paymentStatus).toUpperCase()}',
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (isPending) ...[
            const SizedBox(height: 13),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: lightPurple.withValues(alpha: 0.58),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: purple.withValues(alpha: 0.08)),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 10,
                children: [
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_user_rounded,
                          color: purple, size: 17),
                      SizedBox(width: 7),
                      Text(
                        'Verify payment',
                        style: TextStyle(
                          color: heading,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => _reviewPayment(
                          payment: payment,
                          approve: true,
                        ),
                        icon: const Icon(Icons.check_rounded, size: 17),
                        label: const Text('Approve'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: successGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _reviewPayment(
                          payment: payment,
                          approve: false,
                        ),
                        icon: const Icon(Icons.close_rounded, size: 17),
                        label: const Text('Reject'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: errorRed,
                          side: BorderSide(
                            color: errorRed.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paymentMetaTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: lightPurple.withValues(alpha: 0.46),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: purple.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: purple),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? 'Not provided' : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: heading,
                    fontSize: 11,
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

  Widget _paymentStatusBadge(String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Text(
        value.isEmpty ? 'Unknown' : value,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _paymentAmountRow(
    String label,
    double amount, {
    Color? valueColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF756C7D),
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          'Rs. ${amount.toStringAsFixed(2)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: valueColor ?? heading,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // REVIEWS

  Widget _reviewsPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _reviewsHero(),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: purple.withValues(alpha: 0.055),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: TextField(
            controller: searchController,
            onChanged: (value) {
              setState(() => searchQuery = value.trim().toLowerCase());
            },
            decoration: InputDecoration(
              hintText: 'Search by customer, hall or comment...',
              hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded, color: purple),
              suffixIcon: searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        searchController.clear();
                        setState(() => searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE4D1F3)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: purple, width: 1.4),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            key: ValueKey(_reviewsRefreshToken),
            stream:
                FirebaseFirestore.instance.collection('reviews').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _reviewsStatePanel(
                  icon: Icons.cloud_off_rounded,
                  title: 'Unable to load reviews',
                  message: snapshot.error.toString(),
                  action: TextButton.icon(
                    onPressed: _refreshCurrentPage,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return _reviewsStatePanel(
                  icon: Icons.rate_review_outlined,
                  title: 'Loading reviews',
                  message: 'Fetching customer feedback...',
                  loading: true,
                );
              }

              final reviewSnapshot = snapshot.data;
              if (reviewSnapshot == null) {
                return _reviewsStatePanel(
                  icon: Icons.rate_review_outlined,
                  title: 'No reviews available',
                  message: 'Customer reviews will appear here.',
                );
              }

              if (!identical(_lastReviewsSnapshot, reviewSnapshot)) {
                _lastReviewsSnapshot = reviewSnapshot;
                _reviewsFuture = _loadAdminReviewEntries(reviewSnapshot.docs);
              }

              return FutureBuilder<List<_AdminReviewEntry>>(
                future: _reviewsFuture,
                builder: (context, entriesSnapshot) {
                  if (entriesSnapshot.hasError) {
                    return _reviewsStatePanel(
                      icon: Icons.error_outline_rounded,
                      title: 'Unable to load review details',
                      message: entriesSnapshot.error.toString(),
                      action: TextButton.icon(
                        onPressed: _refreshCurrentPage,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try again'),
                      ),
                    );
                  }
                  if (!entriesSnapshot.hasData) {
                    return _reviewsStatePanel(
                      icon: Icons.rate_review_outlined,
                      title: 'Loading review details',
                      message: 'Fetching customer and hall information...',
                      loading: true,
                    );
                  }

                  final entries = entriesSnapshot.data!;
                  final filtered = entries.where((entry) {
                    if (searchQuery.isEmpty) return true;
                    return entry.customerName
                            .toLowerCase()
                            .contains(searchQuery) ||
                        entry.hallName.toLowerCase().contains(searchQuery) ||
                        entry.review.review.toLowerCase().contains(searchQuery);
                  }).toList()
                    ..sort((first, second) {
                      final firstDate = first.review.createdAt ??
                          DateTime.fromMillisecondsSinceEpoch(0);
                      final secondDate = second.review.createdAt ??
                          DateTime.fromMillisecondsSinceEpoch(0);
                      return secondDate.compareTo(firstDate);
                    });

                  if (entries.isEmpty || filtered.isEmpty) {
                    return _reviewsStatePanel(
                      icon: Icons.rate_review_outlined,
                      title: entries.isEmpty
                          ? 'No reviews available'
                          : 'No matching reviews',
                      message: entries.isEmpty
                          ? 'Customer reviews will appear here.'
                          : 'Try searching by a different customer, hall or comment.',
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      _reviewSummary(entries),
                      const SizedBox(height: 14),
                      _reviewResultsHeader(filtered.length),
                      const SizedBox(height: 10),
                      for (final entry in filtered) ...[
                        _adminReviewCard(entry),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _reviewsHero() {
    final compact = MediaQuery.sizeOf(context).width < 520;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF542080), Color(0xFF2D084B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.2),
            blurRadius: 19,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            right: -25,
            top: -55,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 20,
                ),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: gold.withValues(alpha: 0.75)),
                ),
                child: const Icon(
                  Icons.rate_review_rounded,
                  color: gold,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'CUSTOMER VOICE',
                      style: TextStyle(
                        color: gold,
                        fontSize: 10,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Reviews Management',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: compact ? 19 : 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Customer ratings and wedding hall feedback',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: compact ? 10 : 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact) ...[
                const SizedBox(width: 8),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(color: gold.withValues(alpha: 0.35)),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: gold,
                    size: 21,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _reviewResultsHeader(int resultCount) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Customer Reviews',
            style: TextStyle(
              color: heading,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: lightPurple,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: purple.withValues(alpha: 0.1)),
          ),
          child: Text(
            '$resultCount ${resultCount == 1 ? 'review' : 'reviews'}',
            style: const TextStyle(
              color: purple,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Future<List<_AdminReviewEntry>> _loadAdminReviewEntries(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) {
    return Future.wait(
      documents.map((document) {
        final review = ReviewModel.fromFirestore(document);
        final contextFuture = _reviewContextFutures.putIfAbsent(
          review.id,
          () => _loadReviewContext(review, document.data()),
        );
        return contextFuture.then(
          (reviewContext) => _AdminReviewEntry(
            review: review,
            customerName: reviewContext.customerName,
            hallName: reviewContext.hallName,
            photoUrl: reviewContext.photoUrl,
          ),
        );
      }),
    );
  }

  Future<_ReviewContext> _loadReviewContext(
    ReviewModel review,
    Map<String, dynamic> reviewData,
  ) async {
    final userId = review.userId.trim();
    final hallId = review.hallId.trim();
    final userFuture = userId.isEmpty
        ? Future<DocumentSnapshot<Map<String, dynamic>>?>.value()
        : FirebaseFirestore.instance.collection('users').doc(userId).get();
    final hallFuture = hallId.isEmpty
        ? Future<DocumentSnapshot<Map<String, dynamic>>?>.value()
        : FirebaseFirestore.instance.collection('halls').doc(hallId).get();
    final results = await Future.wait([userFuture, hallFuture]);
    final userData = results[0]?.data() ?? const <String, dynamic>{};
    final hallData = results[1]?.data() ?? const <String, dynamic>{};

    final profileName = userData['name']?.toString().trim() ?? '';
    final storedHallName = hallData['hallName'] ??
        hallData['name'] ??
        hallData['title'] ??
        reviewData['hallName'];
    final hallName = storedHallName?.toString().trim() ??
        (review.hallId.isEmpty ? '' : 'Hall ID: ${review.hallId}');
    final photoUrl = [
      userData['photoURL'],
      userData['photoUrl'],
      userData['profileImageUrl'],
      userData['imageUrl'],
    ].map((value) => value?.toString().trim() ?? '').firstWhere(
          (value) => value.isNotEmpty,
          orElse: () => '',
        );

    return _ReviewContext(
      customerName: profileName.isNotEmpty ? profileName : review.userName,
      hallName: hallName.isNotEmpty ? hallName : 'Hall details unavailable',
      photoUrl: photoUrl,
    );
  }

  Widget _reviewSummary(List<_AdminReviewEntry> entries) {
    final counts = List<int>.filled(6, 0);
    var total = 0.0;
    for (final entry in entries) {
      final rating = entry.review.rating.clamp(0.0, 5.0);
      total += rating;
      if (rating > 0) counts[rating.round().clamp(1, 5)]++;
    }
    final average = entries.isEmpty ? 0.0 : total / entries.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFF7F0FC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7D8F3)),
        boxShadow: [
          BoxShadow(
            color: heading.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final rating = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.star_rounded,
                  color: Color(0xFFF5A623), size: 28),
              const SizedBox(width: 5),
              Text(
                average.toStringAsFixed(1),
                style: const TextStyle(
                  color: heading,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Text(
                ' / 5',
                style: TextStyle(color: heading, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 12),
              Text(
                '${entries.length} reviews',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
            ],
          );
          final distribution = Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (var stars = 5; stars >= 1; stars--)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEDE2F4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded,
                          size: 14, color: Color(0xFFF5A623)),
                      Text(
                        '$stars: ${counts[stars]}',
                        style: const TextStyle(
                          color: heading,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                rating,
                const SizedBox(height: 12),
                distribution,
              ],
            );
          }
          return Row(
            children: [
              rating,
              const SizedBox(width: 20),
              Expanded(child: distribution),
            ],
          );
        },
      ),
    );
  }

  Widget _adminReviewCard(_AdminReviewEntry entry) {
    final review = entry.review;
    final rating = review.rating.clamp(0.0, 5.0);
    final isDeleting = _deletingReviewIds.contains(review.id);
    final date = review.createdAt == null
        ? 'Date not provided'
        : _formatReviewDate(review.createdAt!);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFFCFAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: gold.withValues(alpha: 0.34)),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.075),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 540;
              final reviewer = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [gold, Color(0xFFB88AE0)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor: lightPurple,
                      foregroundImage: entry.photoUrl.isEmpty
                          ? null
                          : NetworkImage(entry.photoUrl),
                      onForegroundImageError:
                          entry.photoUrl.isEmpty ? null : (_, __) {},
                      child: entry.photoUrl.isEmpty
                          ? Text(
                              _initials(entry.customerName),
                              style: const TextStyle(
                                color: purple,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: heading,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        _ratingStars(rating, size: 21),
                      ],
                    ),
                  ),
                ],
              );
              final score = Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFF5D9), Colors.white],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: gold.withValues(alpha: 0.75)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded,
                        color: Color(0xFFF5A623), size: 18),
                    const SizedBox(width: 4),
                    Text(
                      '${rating.toStringAsFixed(1)} / 5',
                      style: const TextStyle(
                        color: heading,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              );
              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    reviewer,
                    const SizedBox(height: 10),
                    score,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: reviewer),
                  const SizedBox(width: 12),
                  score,
                ],
              );
            },
          ),
          const SizedBox(height: 13),
          Wrap(
            spacing: 9,
            runSpacing: 8,
            children: [
              _reviewInfoChip(Icons.apartment_rounded, entry.hallName),
              _reviewInfoChip(Icons.calendar_month_rounded, date),
            ],
          ),
          const SizedBox(height: 13),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF5ECFB), Color(0xFFFFFAEC)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: purple.withValues(alpha: 0.09)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.format_quote_rounded,
                  color: Color(0xFFAD6ACD),
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    review.review.isEmpty
                        ? 'No comment provided.'
                        : review.review,
                    style: const TextStyle(
                      color: heading,
                      fontSize: 14,
                      height: 1.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final idText = Text(
                'Review ID: ${review.id}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
              );
              final actions = Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showAdminReviewDetails(entry),
                    icon: const Icon(Icons.visibility_outlined, size: 17),
                    label: const Text('View Review'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: purple,
                      backgroundColor: lightPurple.withValues(alpha: 0.62),
                      side: BorderSide(color: purple.withValues(alpha: 0.2)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        isDeleting ? null : () => _confirmDeleteReview(entry),
                    icon: isDeleting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.delete_outline_rounded, size: 17),
                    label: Text(isDeleting ? 'Deleting' : 'Delete Review'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: errorRed,
                      backgroundColor: errorRed.withValues(alpha: 0.045),
                      side: BorderSide(color: errorRed.withValues(alpha: 0.2)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              );
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: lightPurple.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: purple.withValues(alpha: 0.07)),
                ),
                child: constraints.maxWidth < 560
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          idText,
                          const SizedBox(height: 9),
                          actions,
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: idText),
                          const SizedBox(width: 10),
                          actions,
                        ],
                      ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _reviewInfoChip(IconData icon, String label) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF3EAFB), Color(0xFFFFF8E7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: purple.withValues(alpha: 0.07)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: heading),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: heading,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ratingStars(double rating, {double size = 20}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final fill = (rating - index).clamp(0.0, 1.0);
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            children: [
              Icon(Icons.star_rounded, size: size, color: Colors.grey.shade300),
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: fill,
                  child: Icon(
                    Icons.star_rounded,
                    size: size,
                    color: const Color(0xFFF5A623),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  String _initials(String value) {
    final parts =
        value.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }

  String _formatReviewDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$month/$day/${date.year}';
  }

  Widget _reviewsStatePanel({
    required IconData icon,
    required String title,
    required String message,
    bool loading = false,
    Widget? action,
  }) {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE9E2EF)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                const CircularProgressIndicator(color: purple)
              else
                Icon(icon, size: 46, color: purple),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: heading,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: 12),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showAdminReviewDetails(_AdminReviewEntry entry) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Review Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _dialogRow('Customer', entry.customerName),
              _dialogRow('Wedding Hall', entry.hallName),
              _dialogRow(
                'Rating',
                '${entry.review.rating.toStringAsFixed(1)} / 5',
              ),
              _dialogRow(
                'Review Date',
                entry.review.createdAt == null
                    ? 'Date not provided'
                    : _formatReviewDate(entry.review.createdAt!),
              ),
              _dialogRow('Review ID', entry.review.id),
              _dialogRow('Customer UID', entry.review.userId),
              _dialogRow('Booking ID', entry.review.bookingId),
              _dialogRow(
                'Comment',
                entry.review.review.isEmpty
                    ? 'No comment provided.'
                    : entry.review.review,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteReview(_AdminReviewEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Review?'),
        content: Text(
          'Delete this review by ${entry.customerName}? '
          'The associated booking and payment records will not be changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: errorRed),
            child: const Text('Delete Review'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingReviewIds.add(entry.review.id));
    try {
      await _reviewService.deleteReview(
        reviewId: entry.review.id,
        hallId: entry.review.hallId,
      );
      if (!mounted) return;
      _reviewContextFutures.remove(entry.review.id);
      _lastReviewsSnapshot = null;
      _reviewsFuture = null;
      setState(() {
        _deletingReviewIds.remove(entry.review.id);
        _reviewsRefreshToken++;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Review deleted successfully.'),
          backgroundColor: successGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to delete review: $error'),
          backgroundColor: errorRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted && _deletingReviewIds.contains(entry.review.id)) {
        setState(() => _deletingReviewIds.remove(entry.review.id));
      }
    }
  }

  // HELPERS

  String _value(dynamic value, String fallback) {
    if (value == null || '$value'.trim().isEmpty) return fallback;
    return '$value';
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  String _formatDateTime(DateTime date) {
    final localDate = date.toLocal();
    final hour = localDate.hour.toString().padLeft(2, '0');
    final minute = localDate.minute.toString().padLeft(2, '0');
    return '${_formatDate(localDate)}  $hour:$minute';
  }

  String _formatCurrency(double amount) {
    return 'PKR ${amount.toStringAsFixed(0)}';
  }

  Widget _detail(IconData icon, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _dialogRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 3),
          SelectableText(
            value,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String value) {
    final text = value.toLowerCase();

    final Color color;
    if (text == 'deleted') {
      color = Colors.grey;
    } else if (text.contains('suspended')) {
      color = warningOrange;
    } else if (text.contains('approved') ||
        text.contains('confirmed') ||
        text.contains('completed') ||
        text.contains('paid') ||
        text == 'active') {
      color = Colors.green;
    } else if (text.contains('cancelled') ||
        text.contains('rejected') ||
        text.contains('unpaid') ||
        text.contains('inactive')) {
      color = Colors.red;
    } else {
      color = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        value,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _emptyPanel(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 54, color: purple),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminReviewEntry {
  const _AdminReviewEntry({
    required this.review,
    required this.customerName,
    required this.hallName,
    required this.photoUrl,
  });

  final ReviewModel review;
  final String customerName;
  final String hallName;
  final String photoUrl;
}

class _ReviewContext {
  const _ReviewContext({
    required this.customerName,
    required this.hallName,
    required this.photoUrl,
  });

  final String customerName;
  final String hallName;
  final String photoUrl;
}

class _AdminDashboardData {
  const _AdminDashboardData({
    required this.usersCount,
    required this.hallsCount,
    required this.bookings,
    required this.paymentsCount,
    required this.successfulPaymentAmount,
    required this.activities,
    required this.adminName,
  });

  final int usersCount;
  final int hallsCount;
  final List<BookingModel> bookings;
  final int paymentsCount;
  final double successfulPaymentAmount;
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> activities;
  final String adminName;
}

class _UserStatistic {
  const _UserStatistic({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String title;
  final int count;
  final IconData icon;
  final Color color;
  final Color background;
}

class _PaymentStatistic {
  const _PaymentStatistic({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.tint,
  });

  final String title;
  final int count;
  final IconData icon;
  final Color color;
  final Color tint;
}

class _StatisticItem {
  const _StatisticItem({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
}

class _QuickAction {
  const _QuickAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
}

class _MonthlyBookingCount {
  const _MonthlyBookingCount({
    required this.month,
    required this.count,
  });

  final DateTime month;
  final int count;
}

class _StatusSegment {
  const _StatusSegment({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;
}

class _BookingTrendPainter extends CustomPainter {
  const _BookingTrendPainter({
    required this.values,
    required this.color,
    required this.fillColor,
  });

  final List<int> values;
  final Color color;
  final Color fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.isEmpty) return;

    const horizontalInset = 7.0;
    const verticalInset = 12.0;
    final chartRect = Rect.fromLTRB(
      horizontalInset,
      verticalInset,
      size.width - horizontalInset,
      size.height - verticalInset,
    );
    final gridPaint = Paint()
      ..color = const Color(0xFFE9E2F0)
      ..strokeWidth = 1;

    for (var index = 0; index <= 3; index++) {
      final y = chartRect.top + chartRect.height * index / 3;
      canvas.drawLine(
        Offset(chartRect.left, y),
        Offset(chartRect.right, y),
        gridPaint,
      );
    }

    final maximum = values.fold<int>(
      0,
      (currentMax, value) => math.max(currentMax, value),
    );
    final denominator = maximum == 0 ? 1 : maximum;
    final points = List.generate(values.length, (index) {
      final x = values.length == 1
          ? chartRect.center.dx
          : chartRect.left + chartRect.width * index / (values.length - 1);
      final y =
          chartRect.bottom - chartRect.height * values[index] / denominator;
      return Offset(x, y);
    });

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      linePath.lineTo(point.dx, point.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, chartRect.bottom)
      ..lineTo(points.first.dx, chartRect.bottom)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            fillColor.withValues(alpha: 0.9),
            fillColor.withValues(alpha: 0.04),
          ],
        ).createShader(chartRect),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..shader = LinearGradient(
          colors: [color, const Color(0xFF8A61C5)],
        ).createShader(chartRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (final point in points) {
      canvas.drawCircle(
        point,
        5.2,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        point,
        3.6,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BookingTrendPainter oldDelegate) {
    if (oldDelegate.color != color ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.values.length != values.length) {
      return true;
    }

    for (var index = 0; index < values.length; index++) {
      if (oldDelegate.values[index] != values[index]) return true;
    }
    return false;
  }
}

class _BookingStatusPainter extends CustomPainter {
  const _BookingStatusPainter(this.segments);

  final List<_StatusSegment> segments;

  @override
  void paint(Canvas canvas, Size size) {
    if (segments.isEmpty || size.isEmpty) return;

    final total = segments.fold<int>(
      0,
      (runningTotal, segment) => runningTotal + segment.count,
    );
    if (total == 0) return;

    final strokeWidth = size.shortestSide * 0.17;
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect =
        Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    var startAngle = -math.pi / 2;

    for (final segment in segments) {
      final sweep = segment.count / total * math.pi * 2;
      canvas.drawArc(
        rect,
        startAngle,
        math.max(0, sweep - 0.035),
        false,
        Paint()
          ..color = segment.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _BookingStatusPainter oldDelegate) {
    if (oldDelegate.segments.length != segments.length) return true;
    for (var index = 0; index < segments.length; index++) {
      final oldSegment = oldDelegate.segments[index];
      final segment = segments[index];
      if (oldSegment.count != segment.count ||
          oldSegment.color != segment.color ||
          oldSegment.label != segment.label) {
        return true;
      }
    }
    return false;
  }
}

class _AdminWeddingDecoration extends StatelessWidget {
  const _AdminWeddingDecoration();

  static const _gold = Color(0xFFE7C46A);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 145,
      height: 66,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 10,
            child: Transform.rotate(
              angle: -0.5,
              child: Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _gold, width: 2.5),
                ),
              ),
            ),
          ),
          Positioned(
            left: 36,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.8),
                    width: 2.5,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 3,
            top: 0,
            child: Icon(
              Icons.local_florist_rounded,
              color: Colors.white.withValues(alpha: 0.82),
              size: 23,
            ),
          ),
          Positioned(
            right: 28,
            bottom: 1,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: _gold.withValues(alpha: 0.95),
              size: 17,
            ),
          ),
        ],
      ),
    );
  }
}
