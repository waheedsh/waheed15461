import 'package:flutter/material.dart';
import 'dart:developer' as developer;

import '../../config/app_colors.dart';
import '../../models/booking_model.dart';
import '../../services/booking_service.dart';
import '../../services/hall_service.dart';
import '../payment_history_screen.dart';
import '../../widgets/booking_card.dart';

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({
    super.key,
  });

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final BookingService _bookingService = BookingService();
  final HallService _hallService = HallService();
  final TextEditingController _searchController = TextEditingController();
  Map<String, String> _hallImagesById = {};

  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _richPurple = Color(0xFF542080);
  static const Color _luxuryGold = Color(0xFFE7C46A);
  static const Color _softWhite = Color(0xFFFFFCFF);

  late Future<List<BookingModel>> _bookingsFuture;

  String _selectedFilter = 'All';

  final List<String> _filters = [
    'All',
    'Pending',
    'Approved',
    'Completed',
    'Cancelled',
    'Rejected',
  ];

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD BOOKINGS
  // ============================================================

  void _loadBookings() {
    _bookingsFuture = _fetchBookingsAndHallImages();
  }

  Future<List<BookingModel>> _fetchBookingsAndHallImages() async {
    final bookings = await _bookingService.getMyBookings();
    final hallIds = bookings
        .map((booking) => booking.hallId)
        .where((hallId) => hallId.trim().isNotEmpty)
        .toSet();
    final images = <String, String>{};

    await Future.wait(
      hallIds.map((hallId) async {
        try {
          final hall = await _hallService.getHallById(hallId);
          final imageUrl = hall?.imageUrl.trim() ?? '';
          if (imageUrl.isNotEmpty) {
            images[hallId] = imageUrl;
          }
        } catch (error, stackTrace) {
          developer.log(
            'Could not load hall image for booking history.',
            name: 'MyBookingsScreen',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }),
    );

    _hallImagesById = images;
    return bookings;
  }

  Future<void> _refreshBookings() async {
    setState(() {
      _loadBookings();
    });

    await _bookingsFuture;
  }

  // ============================================================
  // FILTER BOOKINGS
  // ============================================================

  List<BookingModel> _filterBookings(
    List<BookingModel> bookings,
  ) {
    final query = _searchController.text.trim().toLowerCase();
    return bookings.where((booking) {
      final statusMatches = _selectedFilter == 'All' ||
          _matchesStatus(booking.status, _selectedFilter);
      final queryMatches = query.isEmpty ||
          booking.hallName.toLowerCase().contains(query) ||
          booking.bookingId.toLowerCase().contains(query);
      return statusMatches && queryMatches;
    }).toList();
  }

  bool _matchesStatus(String status, String filter) {
    final normalizedStatus = status.trim().toLowerCase();
    switch (filter) {
      case 'Approved':
        return normalizedStatus == 'approved' ||
            normalizedStatus == 'confirmed';
      case 'Cancelled':
        return normalizedStatus == 'cancelled' ||
            normalizedStatus == 'canceled';
      default:
        return normalizedStatus == filter.toLowerCase();
    }
  }

  int _countForFilter(List<BookingModel> bookings, String filter) {
    if (filter == 'All') return bookings.length;
    return bookings
        .where((booking) => _matchesStatus(booking.status, filter))
        .length;
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _softWhite,
      appBar: AppBar(
        backgroundColor: _deepPurple,
        foregroundColor: _softWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: _deepPurple,
        centerTitle: false,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_rounded,
          ),
        ),
        title: const Text(
          'My Bookings',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Payment history',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PaymentHistoryScreen(),
                ),
              );
            },
            icon: const Icon(Icons.receipt_long_rounded),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              setState(() {
                _loadBookings();
              });
            },
            icon: const Icon(
              Icons.refresh_rounded,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FutureBuilder<List<BookingModel>>(
        future: _bookingsFuture,
        builder: (
          context,
          snapshot,
        ) {
          // ======================================================
          // LOADING
          // ======================================================

          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildLoading();
          }

          // ======================================================
          // ERROR
          // ======================================================

          if (snapshot.hasError) {
            return _buildError(
              context,
              snapshot.error.toString(),
            );
          }

          final bookings = snapshot.data ?? <BookingModel>[];

          // ======================================================
          // EMPTY
          // ======================================================

          if (bookings.isEmpty) {
            return _buildContent(bookings, bookings);
          }

          final filteredBookings = _filterBookings(bookings);

          return _buildContent(
            bookings,
            filteredBookings,
          );
        },
      ),
    );
  }

  // ============================================================
  // MAIN CONTENT
  // ============================================================

  Widget _buildContent(
    List<BookingModel> allBookings,
    List<BookingModel> filteredBookings,
  ) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refreshBookings,
      child: LayoutBuilder(
        builder: (
          context,
          constraints,
        ) {
          final width = constraints.maxWidth;
          final isDesktop = width >= 1000;
          final maxWidth = isDesktop ? 1260.0 : 1040.0;

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop
                  ? 36
                  : width >= 650
                      ? 26
                      : 15,
              vertical: isDesktop ? 26 : 18,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ==================================================
                    // HEADER
                    // ==================================================

                    _buildHeader(
                      allBookings,
                    ),

                    const SizedBox(height: 22),

                    // ==================================================
                    // FILTERS
                    // ==================================================

                    _buildFilters(allBookings),

                    const SizedBox(height: 18),

                    _buildResultsToolbar(filteredBookings.length),

                    const SizedBox(height: 14),

                    // ==================================================
                    // FILTERED EMPTY
                    // ==================================================

                    if (allBookings.isEmpty)
                      _buildEmptyState()
                    else if (filteredBookings.isEmpty)
                      _buildFilteredEmpty()

                    // ==================================================
                    // BOOKINGS
                    // ==================================================

                    else
                      ...filteredBookings.map(
                        (booking) {
                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: 14,
                            ),
                            child: BookingCard(
                              booking: booking,
                              hallImageUrl: _hallImagesById[booking.hallId],
                              onPaymentFlowCompleted: () {
                                if (!mounted) return;
                                setState(_loadBookings);
                              },
                            ),
                          );
                        },
                      ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // HEADER
  // ============================================================

  Widget _buildHeader(
    List<BookingModel> bookings,
  ) {
    final pendingCount = _countForFilter(bookings, 'Pending');
    final approvedCount = _countForFilter(bookings, 'Approved');
    final completedCount = _countForFilter(bookings, 'Completed');

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 700;
        final gap = 9.0;
        final columns = constraints.maxWidth < 520 ? 2 : 4;
        final statWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_deepPurple, _richPurple, _deepPurple],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: _luxuryGold.withValues(alpha: 0.75)),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.19),
                blurRadius: 23,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                bottom: compact ? 120 : 0,
                width: compact
                    ? constraints.maxWidth
                    : constraints.maxWidth * 0.56,
                child: Opacity(
                  opacity: 0.72,
                  child: Image.asset(
                    'assets/images/banners/login_wedding_bg.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerRight,
                      end: Alignment.centerLeft,
                      colors: [
                        _deepPurple.withValues(alpha: compact ? 0.55 : 0.12),
                        _deepPurple.withValues(alpha: 0.96),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(compact ? 17 : 25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 52,
                          width: 52,
                          decoration: BoxDecoration(
                            color: _softWhite.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: _luxuryGold.withValues(alpha: 0.72),
                            ),
                          ),
                          child: const Icon(
                            Icons.event_available_rounded,
                            color: _luxuryGold,
                            size: 27,
                          ),
                        ),
                        const SizedBox(width: 13),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Bookings',
                                style: TextStyle(
                                  color: _luxuryGold,
                                  fontSize: 25,
                                  letterSpacing: -0.4,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Manage and track your wedding hall bookings.',
                                style: TextStyle(
                                  color: _softWhite,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 19),
                    Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        SizedBox(
                          width: statWidth,
                          child: _buildHeaderStat(
                            icon: Icons.calendar_month_rounded,
                            title: 'Total Bookings',
                            value: '${bookings.length}',
                          ),
                        ),
                        SizedBox(
                          width: statWidth,
                          child: _buildHeaderStat(
                            icon: Icons.hourglass_top_rounded,
                            title: 'Pending',
                            value: '$pendingCount',
                          ),
                        ),
                        SizedBox(
                          width: statWidth,
                          child: _buildHeaderStat(
                            icon: Icons.check_circle_outline_rounded,
                            title: 'Approved',
                            value: '$approvedCount',
                          ),
                        ),
                        SizedBox(
                          width: statWidth,
                          child: _buildHeaderStat(
                            icon: Icons.event_available_rounded,
                            title: 'Completed',
                            value: '$completedCount',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // HEADER STAT
  // ============================================================

  Widget _buildHeaderStat({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _softWhite.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: _luxuryGold,
            size: 20,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _softWhite.withValues(alpha: 0.78),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: _luxuryGold,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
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
  // FILTERS
  // ============================================================

  Widget _buildFilters(List<BookingModel> bookings) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (
          _,
          __,
        ) {
          return const SizedBox(
            width: 8,
          );
        },
        itemBuilder: (
          context,
          index,
        ) {
          final filter = _filters[index];

          final isSelected = _selectedFilter == filter;
          final count = _countForFilter(bookings, filter);
          final icon = switch (filter) {
            'Pending' => Icons.hourglass_top_rounded,
            'Approved' => Icons.check_circle_outline_rounded,
            'Completed' => Icons.verified_rounded,
            'Cancelled' => Icons.cancel_outlined,
            'Rejected' => Icons.block_rounded,
            _ => Icons.grid_view_rounded,
          };

          return InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () {
              setState(() {
                _selectedFilter = filter;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(
                milliseconds: 200,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
              decoration: BoxDecoration(
                gradient: isSelected
                    ? const LinearGradient(
                        colors: [Color(0xFFF4D98A), _luxuryGold],
                      )
                    : null,
                color: isSelected ? null : _softWhite,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isSelected
                      ? _luxuryGold
                      : _richPurple.withValues(alpha: 0.12),
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _luxuryGold.withValues(alpha: 0.22),
                          blurRadius: 8,
                          offset: const Offset(
                            0,
                            3,
                          ),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 17,
                      color: _deepPurple,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$filter ($count)',
                      style: const TextStyle(
                        color: _deepPurple,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildResultsToolbar(int resultCount) {
    final title =
        _selectedFilter == 'All' ? 'All Bookings' : '$_selectedFilter Bookings';

    return LayoutBuilder(
      builder: (context, constraints) {
        final searchField = SizedBox(
          width: constraints.maxWidth < 560 ? constraints.maxWidth : 330,
          height: 44,
          child: TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search halls or booking ID...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: _richPurple,
              ),
              suffixIcon: _searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        setState(() {});
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: _softWhite,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(
                  color: _richPurple.withValues(alpha: 0.18),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide(
                  color: _richPurple.withValues(alpha: 0.18),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: const BorderSide(color: _richPurple),
              ),
            ),
          ),
        );

        final heading = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.event_note_rounded,
              color: _richPurple,
              size: 23,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                color: _deepPurple,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 9),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: _richPurple.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$resultCount',
                style: const TextStyle(
                  color: _richPurple,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        );

        if (constraints.maxWidth < 650) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              const SizedBox(height: 12),
              searchField,
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: heading),
            searchField,
          ],
        );
      },
    );
  }

  // ============================================================
  // LOADING
  // ============================================================

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 78,
            width: 78,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Loading your bookings...',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textMedium,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Please wait a moment',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textLight,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  Widget _buildError(
    BuildContext context,
    String error,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 80,
              width: 80,
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: Colors.red,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Unable to load bookings',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please check your internet connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: AppColors.textLight,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _loadBookings();
                });
              },
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label: const Text(
                'Try Again',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    13,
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
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 100,
              width: 100,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.calendar_month_outlined,
                color: AppColors.primary,
                size: 48,
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'No bookings yet',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You have not booked a wedding hall yet.\n'
              'Find a hall and make your first booking.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppColors.textLight,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(context);
              },
              icon: const Icon(
                Icons.search_rounded,
              ),
              label: const Text(
                'Find a Wedding Hall',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    13,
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
  // FILTERED EMPTY
  // ============================================================

  Widget _buildFilteredEmpty() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 40,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.8),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.textDark.withValues(alpha: 0.035),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            Icons.filter_list_off_rounded,
            size: 42,
            color: AppColors.primary.withValues(alpha: 0.65),
          ),
          const SizedBox(height: 14),
          Text(
            'No $_selectedFilter bookings',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'There are no bookings with this status.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textLight,
            ),
          ),
          const SizedBox(height: 15),
          TextButton(
            onPressed: () {
              setState(() {
                _selectedFilter = 'All';
              });
            },
            child: Text(
              'Show All Bookings',
              style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
