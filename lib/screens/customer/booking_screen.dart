import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/hall_profile.dart';
import '../../services/booking_service.dart';
import '../../services/favorite_service.dart';
import 'home_screen.dart';
import 'my_bookings_screen.dart';

class BookingScreen extends StatefulWidget {
  final String hallId;
  final String hallName;
  final String hallPrice;
  final String hallImageUrl;
  final String hallLocation;
  final List<String> eventTypes;
  final List<HallPackage> packages;
  final int? minimumGuestCapacity;
  final int? maximumGuestCapacity;
  final bool eventTypesVerified;

  const BookingScreen({
    super.key,
    required this.hallId,
    required this.hallName,
    required this.hallPrice,
    required this.hallImageUrl,
    required this.hallLocation,
    this.eventTypes = const [],
    this.packages = const [],
    this.minimumGuestCapacity,
    this.maximumGuestCapacity,
    this.eventTypesVerified = false,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final BookingService _bookingService = BookingService();
  final FavoriteService _favoriteService = FavoriteService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _richPurple = Color(0xFF542080);
  static const Color _luxuryGold = Color(0xFFE7C46A);
  static const Color _softWhite = Color(0xFFFFFCFF);
  static const Color _ink = Color(0xFF2B1836);

  final TextEditingController customerNameController = TextEditingController();

  final TextEditingController phoneController = TextEditingController();

  final TextEditingController guestsController = TextEditingController();

  DateTime? selectedDate;
  TimeOfDay? selectedTime;

  String selectedEventType = 'Wedding';
  String selectedPackage = 'Request a quote';

  bool isLoading = false;
  bool isCheckingDates = false;
  bool isFavorite = false;
  bool isFavoriteLoading = false;

  Set<DateTime> unavailableDates = <DateTime>{};

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    final user = _auth.currentUser;

    if (user != null) {
      customerNameController.text = user.displayName ?? '';
    }
    if (widget.eventTypes.isNotEmpty) {
      selectedEventType = widget.eventTypes.first;
    }
    if (widget.packages.isNotEmpty) {
      selectedPackage = widget.packages.first.name;
    }
    _loadFavoriteStatus();
  }

  Future<void> _loadFavoriteStatus() async {
    if (widget.hallId.trim().isEmpty) return;

    try {
      final result = await _favoriteService.isFavorite(widget.hallId);
      if (mounted) {
        setState(() => isFavorite = result);
      }
    } catch (_) {
      // Favorite status is optional on the booking screen.
    }
  }

  Future<void> _toggleFavorite() async {
    if (isFavoriteLoading || widget.hallId.trim().isEmpty) return;

    setState(() => isFavoriteLoading = true);
    try {
      final result = await _favoriteService.toggleFavorite(
        hallId: widget.hallId,
        hallName: widget.hallName,
        imageUrl: widget.hallImageUrl,
        location: widget.hallLocation,
        price: hallPriceValue,
      );
      if (!mounted) return;
      setState(() => isFavorite = result);
      showMessage(
        result
            ? '${widget.hallName} added to favorites.'
            : '${widget.hallName} removed from favorites.',
      );
    } catch (error) {
      if (mounted) {
        showMessage(
          error.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => isFavoriteLoading = false);
      }
    }
  }

  Future<void> _openGallery() async {
    final size = MediaQuery.sizeOf(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            width: size.width * 0.92,
            height: size.height * 0.76,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildHallPhoto(),
                Positioned(
                  top: 12,
                  right: 12,
                  child: IconButton.filled(
                    onPressed: () => Navigator.pop(dialogContext),
                    tooltip: 'Close gallery',
                    style: IconButton.styleFrom(
                      backgroundColor: _deepPurple.withValues(alpha: 0.85),
                      foregroundColor: _softWhite,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 18,
                  child: Text(
                    widget.hallName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(blurRadius: 10, color: Colors.black87)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHallPhoto() {
    final imageUrl = widget.hallImageUrl.trim();
    if (imageUrl.isEmpty) {
      return _buildHallPhotoPlaceholder();
    }

    if (imageUrl.startsWith('assets/')) {
      return Image.asset(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildHallPhotoPlaceholder(),
      );
    }

    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _buildHallPhotoPlaceholder(),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Stack(
          fit: StackFit.expand,
          children: [
            _buildHallPhotoPlaceholder(),
            const Center(
              child: CircularProgressIndicator(
                color: _luxuryGold,
                strokeWidth: 2.5,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHallPhotoPlaceholder() {
    return Container(
      color: _deepPurple,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.account_balance_rounded,
            color: _luxuryGold,
            size: 44,
          ),
          const SizedBox(height: 10),
          Text(
            widget.hallName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _softWhite,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    customerNameController.dispose();
    phoneController.dispose();
    guestsController.dispose();

    super.dispose();
  }

  // ============================================================
  // PRICE
  // ============================================================

  int get hallPriceValue {
    final cleaned = widget.hallPrice
        .replaceAll('Rs.', '')
        .replaceAll('Rs', '')
        .replaceAll(',', '')
        .trim();

    return int.tryParse(cleaned) ?? 0;
  }

  int get packagePrice {
    for (final package in widget.packages) {
      if (package.name == selectedPackage) return package.price ?? 0;
    }
    return 0;
  }

  int get totalPrice {
    return hallPriceValue + packagePrice;
  }

  bool get hasPriceQuote =>
      hallPriceValue > 0 ||
      widget.packages.any(
        (package) => package.name == selectedPackage && package.price != null,
      );

  List<String> get eventTypeOptions => widget.eventTypes.isNotEmpty
      ? widget.eventTypes
      : const ['Wedding', 'Birthday', 'Engagement', 'Corporate', 'Other'];

  List<String> get packageOptions => widget.packages.isNotEmpty
      ? widget.packages.map((package) => package.name).toList()
      : const ['Request a quote'];

  String formatPrice(int price) {
    return 'Rs. ${price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match.group(1)},',
        )}';
  }

  // ============================================================
  // NORMALIZE DATE
  // ============================================================

  DateTime _normalizeDate(DateTime date) {
    return DateTime(
      date.year,
      date.month,
      date.day,
    );
  }

  // ============================================================
  // CHECK IF DATE IS UNAVAILABLE
  // ============================================================

  bool _isDateUnavailable(DateTime date) {
    final normalizedDate = _normalizeDate(date);

    return unavailableDates.contains(normalizedDate);
  }

  // ============================================================
  // FIND FIRST AVAILABLE DATE
  // ============================================================

  DateTime _findFirstAvailableDate({
    required DateTime firstDate,
    required DateTime lastDate,
  }) {
    DateTime date = _normalizeDate(firstDate);

    while (!date.isAfter(lastDate)) {
      if (!_isDateUnavailable(date)) {
        return date;
      }

      date = date.add(
        const Duration(days: 1),
      );
    }

    return firstDate;
  }

  // ============================================================
  // DATE PICKER
  // ============================================================

  Future<void> selectDate() async {
    if (isCheckingDates) {
      return;
    }

    setState(() {
      isCheckingDates = true;
    });

    try {
      // ----------------------------------------------------------
      // LOAD UNAVAILABLE DATES
      // ----------------------------------------------------------

      final dates = await _bookingService.getUnavailableDates(
        widget.hallId,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        unavailableDates = dates.map(_normalizeDate).toSet();
      });

      // ----------------------------------------------------------
      // DATE RANGE
      // ----------------------------------------------------------

      final now = DateTime.now();

      final firstDate = DateTime(
        now.year,
        now.month,
        now.day,
      );

      final lastDate = DateTime(
        now.year + 2,
        now.month,
        now.day,
      );

      // ----------------------------------------------------------
      // INITIAL DATE
      // ----------------------------------------------------------

      DateTime initialDate;

      if (selectedDate != null) {
        initialDate = _normalizeDate(
          selectedDate!,
        );
      } else {
        initialDate = firstDate;
      }

      // If selected date is past or unavailable,
      // find the next available date.
      if (initialDate.isBefore(firstDate) ||
          initialDate.isAfter(lastDate) ||
          _isDateUnavailable(initialDate)) {
        initialDate = _findFirstAvailableDate(
          firstDate: firstDate,
          lastDate: lastDate,
        );
      }

      // ----------------------------------------------------------
      // CHECK WHETHER ANY DATE IS AVAILABLE
      // ----------------------------------------------------------

      final noAvailableDate = _isDateUnavailable(initialDate) &&
          initialDate.isAtSameMomentAs(lastDate);

      if (noAvailableDate) {
        if (!mounted) {
          return;
        }

        showMessage(
          'No available dates were found.',
          isError: true,
        );

        return;
      }

      // ----------------------------------------------------------
      // OPEN CALENDAR
      // ----------------------------------------------------------

      final pickedDate = await showDatePicker(
        context: context,
        initialDate: initialDate,
        firstDate: firstDate,
        lastDate: lastDate,

        // --------------------------------------------------------
        // DISABLE UNAVAILABLE DATES
        // --------------------------------------------------------

        selectableDayPredicate: (DateTime date) {
          final normalizedDate = _normalizeDate(date);

          return !_isDateUnavailable(
            normalizedDate,
          );
        },

        helpText: 'Select Event Date',
        cancelText: 'Cancel',
        confirmText: 'Select',

        builder: (
          BuildContext context,
          Widget? child,
        ) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: _richPurple,
                onPrimary: Colors.white,
                surface: _softWhite,
                onSurface: Color(0xFF252129),
              ),
            ),
            child: child ?? const SizedBox(),
          );
        },
      );

      // ----------------------------------------------------------
      // SAVE SELECTED DATE
      // ----------------------------------------------------------

      if (pickedDate != null && mounted) {
        setState(() {
          selectedDate = _normalizeDate(
            pickedDate,
          );
        });
      }
    } catch (e) {
      if (!mounted) {
        return;
      }

      showMessage(
        'Could not load available dates: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isCheckingDates = false;
        });
      }
    }
  }

  Future<void> selectTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: selectedTime ?? const TimeOfDay(hour: 18, minute: 0),
      helpText: 'Select preferred event time',
    );
    if (selected != null && mounted) {
      setState(() => selectedTime = selected);
    }
  }

  // ============================================================
  // CREATE BOOKING
  // ============================================================

  Future<void> confirmBooking() async {
    if (isLoading || isCheckingDates) {
      return;
    }

    // ----------------------------------------------------------
    // VALIDATE FORM
    // ----------------------------------------------------------

    if (!_formKey.currentState!.validate()) {
      return;
    }

    // ----------------------------------------------------------
    // CHECK DATE
    // ----------------------------------------------------------

    if (selectedDate == null) {
      showMessage(
        'Please select your event date.',
        isError: true,
      );

      return;
    }
    if (selectedTime == null) {
      showMessage(
        'Please select your preferred event time.',
        isError: true,
      );
      return;
    }

    // ----------------------------------------------------------
    // CHECK DATE AGAIN
    // ----------------------------------------------------------

    final normalizedDate = _normalizeDate(
      selectedDate!,
    );

    if (_isDateUnavailable(normalizedDate)) {
      showMessage(
        'This date is no longer available. Please select another date.',
        isError: true,
      );

      if (mounted) {
        setState(() {
          selectedDate = null;
        });
      }

      return;
    }

    // ----------------------------------------------------------
    // CHECK LOGIN
    // ----------------------------------------------------------

    final currentUser = _auth.currentUser;

    if (currentUser == null) {
      showMessage(
        'Please login before booking a hall.',
        isError: true,
      );

      return;
    }

    // ----------------------------------------------------------
    // CHECK EMAIL
    // ----------------------------------------------------------

    final customerEmail = currentUser.email?.trim() ?? '';

    if (customerEmail.isEmpty) {
      showMessage(
        'Your account does not have a valid email address.',
        isError: true,
      );

      return;
    }

    // ----------------------------------------------------------
    // CHECK GUESTS
    // ----------------------------------------------------------

    final guests = int.tryParse(
      guestsController.text.trim(),
    );

    if (guests == null || guests <= 0) {
      showMessage(
        'Please enter a valid number of guests.',
        isError: true,
      );

      return;
    }
    if (widget.minimumGuestCapacity != null &&
        guests < widget.minimumGuestCapacity!) {
      showMessage(
        'This hall requires at least ${widget.minimumGuestCapacity} guests.',
        isError: true,
      );
      return;
    }
    if (widget.maximumGuestCapacity != null &&
        guests > widget.maximumGuestCapacity!) {
      showMessage(
        'This hall allows up to ${widget.maximumGuestCapacity} guests.',
        isError: true,
      );
      return;
    }

    // ----------------------------------------------------------
    // LOADING
    // ----------------------------------------------------------

    if (!mounted) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      // --------------------------------------------------------
      // CREATE BOOKING
      // --------------------------------------------------------

      final bookingId = await _bookingService.createBooking(
        hallId: widget.hallId,
        hallName: widget.hallName,
        hallPrice: widget.hallPrice,
        customerName: customerNameController.text.trim(),
        customerEmail: customerEmail,
        phone: phoneController.text.trim(),
        eventType: selectedEventType,
        eventTime: selectedTime!.format(context),
        guests: guests,

        // IMPORTANT:
        // BookingService uses bookingDate.
        bookingDate: normalizedDate,

        packageName: selectedPackage,
        totalPrice: totalPrice,
      );

      // ========================================================
      // CHECK MOUNTED
      // ========================================================

      if (!mounted) {
        return;
      }

      // --------------------------------------------------------
      // SUCCESS DIALOG
      // --------------------------------------------------------

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (
          BuildContext dialogContext,
        ) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: Colors.green,
                  size: 30,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Booking Submitted',
                  ),
                ),
              ],
            ),
            content: Text(
              'Your booking request has been successfully submitted.\n\n'
              'Booking ID:\n'
              '$bookingId\n\n'
              'Status: Pending',
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(
                    dialogContext,
                  );
                },
                child: const Text(
                  'View My Bookings',
                ),
              ),
            ],
          );
        },
      );

      // ========================================================
      // CHECK SCREEN AGAIN AFTER DIALOG
      // ========================================================

      if (!mounted) {
        return;
      }

      // ========================================================
      // IMPORTANT NAVIGATION FIX
      // ========================================================
      //
      // OLD:
      // BookingScreen -> MyBookingsScreen
      // with all routes removed.
      //
      // That caused the Back button to show a blank screen.
      //
      // NEW:
      // HomeScreen -> MyBookingsScreen
      //
      // So:
      // My Bookings -> Back -> Customer Home Dashboard
      // ========================================================

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const HomeScreen(),
        ),
        (route) => false,
      );

      // Now open My Bookings above Home.
      if (!mounted) {
        return;
      }

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const MyBookingsScreen(),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      String message = e.toString();

      if (message.startsWith('Exception: ')) {
        message = message.substring(
          'Exception: '.length,
        );
      }

      showMessage(
        message,
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _softWhite,
      appBar: AppBar(
        title: const Text(
          'Book This Hall',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        backgroundColor: _deepPurple,
        foregroundColor: _softWhite,
        elevation: 0,
      ),
      body: LayoutBuilder(
        builder: (
          BuildContext context,
          BoxConstraints constraints,
        ) {
          final isDesktop = constraints.maxWidth >= 1024;
          final horizontalPadding = constraints.maxWidth >= 700 ? 28.0 : 16.0;

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              22,
              horizontalPadding,
              36,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1400),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHallHeader(),
                      const SizedBox(height: 24),
                      isDesktop ? _buildDesktopLayout() : _buildMobileLayout(),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // DESKTOP LAYOUT
  // ============================================================

  Widget _buildDesktopLayout() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            children: [
              _buildCustomerSection(),
              const SizedBox(height: 18),
              _buildEventSection(),
            ],
          ),
        ),
        const SizedBox(width: 28),
        Expanded(
          flex: 2,
          child: Column(
            children: [
              _buildBookingInfoCard(),
              const SizedBox(height: 18),
              _buildPriceSummary(),
              const SizedBox(height: 18),
              _buildConfirmButton(),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // MOBILE LAYOUT
  // ============================================================

  Widget _buildMobileLayout() {
    return Column(
      children: [
        _buildCustomerSection(),
        const SizedBox(height: 18),
        _buildEventSection(),
        const SizedBox(height: 18),
        _buildBookingInfoCard(),
        const SizedBox(height: 18),
        _buildPriceSummary(),
        const SizedBox(height: 18),
        _buildConfirmButton(),
      ],
    );
  }

  // ============================================================
  // HALL HEADER
  // ============================================================

  Widget _buildHallHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 640;
        return Container(
          height: compact ? 360 : 340,
          decoration: BoxDecoration(
            color: _deepPurple,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _luxuryGold.withValues(alpha: 0.72)),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.20),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildHallPhoto(),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [
                      Color(0x221A0627),
                      Color(0xCC2D084B),
                      Color(0xF52D084B),
                    ],
                    stops: [0.05, 0.48, 1],
                  ),
                ),
              ),
              Positioned(
                top: 18,
                left: 20,
                right: 18,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _luxuryGold,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Text(
                        'WEDDING VENUE',
                        style: TextStyle(
                          color: _deepPurple,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (compact)
                      IconButton(
                        onPressed: _openGallery,
                        tooltip: 'View gallery',
                        style: IconButton.styleFrom(
                          backgroundColor: _softWhite.withValues(alpha: 0.94),
                          foregroundColor: _deepPurple,
                        ),
                        icon: const Icon(Icons.photo_library_outlined),
                      ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: isFavoriteLoading ? null : _toggleFavorite,
                      tooltip: isFavorite
                          ? 'Remove from favorites'
                          : 'Add to favorites',
                      style: IconButton.styleFrom(
                        backgroundColor: _softWhite.withValues(alpha: 0.94),
                        foregroundColor: _deepPurple,
                      ),
                      icon: isFavoriteLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color:
                                  isFavorite ? Colors.redAccent : _deepPurple,
                            ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 26,
                right: compact ? 22 : 190,
                bottom: 25,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.hallName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _softWhite,
                        fontSize: compact ? 30 : 40,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.5,
                        shadows: const [
                          Shadow(blurRadius: 18, color: Colors.black54),
                        ],
                      ),
                    ),
                    if (widget.hallLocation.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 18,
                            color: _luxuryGold,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              widget.hallLocation,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _softWhite,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 13),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: _deepPurple.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: _luxuryGold),
                      ),
                      child: Text(
                        hasPriceQuote
                            ? '${formatPrice(totalPrice)} estimated'
                            : 'Price on request',
                        style: const TextStyle(
                          color: _softWhite,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact)
                Positioned(
                  right: 22,
                  bottom: 25,
                  child: OutlinedButton.icon(
                    onPressed: _openGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('View Gallery'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _softWhite,
                      side: const BorderSide(color: _luxuryGold),
                      backgroundColor: _deepPurple.withValues(alpha: 0.78),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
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

  // ============================================================
  // CUSTOMER SECTION
  // ============================================================

  Widget _buildCustomerSection() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Customer Information', Icons.person_rounded),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final nameField = _buildTextField(
                controller: customerNameController,
                label: 'Customer Name',
                hint: 'Enter your full name',
                icon: Icons.person_outline_rounded,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z ]')),
                ],
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your name.';
                  }
                  if (!RegExp(r'^[a-zA-Z]+(?: [a-zA-Z]+)*$')
                      .hasMatch(value.trim())) {
                    return 'Only alphabets and spaces are allowed.';
                  }
                  return null;
                },
              );
              final phoneField = _buildTextField(
                controller: phoneController,
                label: 'Phone Number',
                hint: '03XXXXXXXXX',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                maxLength: 11,
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your phone number.';
                  }
                  if (!RegExp(r'^03[0-9]{9}$').hasMatch(value.trim())) {
                    return 'Enter a valid 11-digit number (03XXXXXXXXX).';
                  }
                  return null;
                },
              );

              if (constraints.maxWidth < 620) {
                return Column(
                  children: [
                    nameField,
                    const SizedBox(height: 16),
                    phoneField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameField),
                  const SizedBox(width: 18),
                  Expanded(child: phoneField),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: guestsController,
            label: 'Number of Guests',
            hint: 'Example: 300',
            icon: Icons.groups_rounded,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (String? value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter number of guests.';
              }
              final guests = int.tryParse(value.trim());
              if (guests == null || guests <= 0) {
                return 'Enter a valid number.';
              }
              if (widget.minimumGuestCapacity != null &&
                  guests < widget.minimumGuestCapacity!) {
                return 'Minimum is ${widget.minimumGuestCapacity} guests.';
              }
              if (widget.maximumGuestCapacity != null &&
                  guests > widget.maximumGuestCapacity!) {
                return 'Maximum is ${widget.maximumGuestCapacity} guests.';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EVENT SECTION
  // ============================================================

  Widget _buildEventSection() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Event Details', Icons.event_note_rounded),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 820
                  ? 4
                  : constraints.maxWidth >= 560
                      ? 2
                      : 1;
              final spacing = 14.0;
              final fieldWidth = columns == 1
                  ? constraints.maxWidth
                  : (constraints.maxWidth - spacing * (columns - 1)) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: 16,
                children: [
                  SizedBox(width: fieldWidth, child: _buildDateSelector()),
                  SizedBox(width: fieldWidth, child: _buildTimeSelector()),
                  SizedBox(
                    width: fieldWidth,
                    child: _buildDropdown(
                      label: 'Event Type',
                      icon: Icons.celebration_outlined,
                      value: selectedEventType,
                      items: eventTypeOptions,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => selectedEventType = value);
                        }
                      },
                    ),
                  ),
                  SizedBox(
                    width: fieldWidth,
                    child: _buildDropdown(
                      label: 'Package',
                      icon: Icons.card_giftcard_rounded,
                      value: selectedPackage,
                      items: packageOptions,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => selectedPackage = value);
                        }
                      },
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _buildAvailabilityNote(),
        ],
      ),
    );
  }

  Widget _buildAvailabilityNote() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _luxuryGold.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: _richPurple, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.eventTypesVerified
                  ? 'Unavailable dates are disabled. The hall Owner confirms your selected event time.'
                  : 'These event choices are not Owner-confirmed yet. Availability and your selected event time are confirmed by the hall Owner.',
              style: const TextStyle(
                color: _deepPurple,
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DATE SELECTOR
  // ============================================================

  Widget _buildDateSelector() {
    final String dateText;

    if (selectedDate == null) {
      dateText = 'Select event date';
    } else {
      dateText = '${selectedDate!.day.toString().padLeft(2, '0')}/'
          '${selectedDate!.month.toString().padLeft(2, '0')}/'
          '${selectedDate!.year}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Event Date'),
        const SizedBox(height: 8),
        InkWell(
          onTap: isCheckingDates ? null : selectDate,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: Colors.grey.shade200,
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, color: _richPurple),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    dateText,
                    style: TextStyle(
                      color: selectedDate == null ? Colors.grey.shade600 : _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (isCheckingDates)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _richPurple,
                    ),
                  )
                else
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 15,
                    color: _richPurple,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeSelector() {
    final label = selectedTime?.format(context) ?? 'Select preferred time';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Preferred Event Time'),
        const SizedBox(height: 8),
        InkWell(
          onTap: selectTime,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule_rounded, color: _richPurple),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: selectedTime == null ? Colors.grey.shade600 : _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 15,
                  color: _richPurple,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Preferred time; hall management confirms availability.',
          style: TextStyle(fontSize: 10, color: Colors.black54),
        ),
      ],
    );
  }

  // ============================================================
  // DROPDOWN
  // ============================================================

  Widget _buildDropdown({
    required String label,
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(
            prefixIcon: Icon(icon),
            filled: true,
            fillColor: _softWhite,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _richPurple.withValues(alpha: 0.18),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _richPurple.withValues(alpha: 0.18),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: _richPurple,
                width: 1.5,
              ),
            ),
          ),
          items: items.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(
                item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  // ============================================================
  // BOOKING INFO CARD
  // ============================================================

  Widget _buildBookingInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_deepPurple, _richPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _luxuryGold.withValues(alpha: 0.72),
        ),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: _luxuryGold,
              ),
              SizedBox(width: 10),
              Text(
                'Booking Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _softWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildInfoPoint(
            'Your booking will be sent to the hall owner.',
          ),
          _buildInfoPoint(
            'The owner will review your request.',
          ),
          _buildInfoPoint(
            'You can check your booking status from My Bookings.',
          ),
          _buildInfoPoint(
            'Payment is arranged only after the owner approves your request.',
          ),
          _buildInfoPoint(
            'Existing active or pending booking dates cannot be booked again.',
          ),
        ],
      ),
    );
  }

  // ============================================================
  // INFO POINT
  // ============================================================

  Widget _buildInfoPoint(
    String text,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.check_circle_rounded,
              size: 17,
              color: _luxuryGold,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: _softWhite,
                height: 1.4,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PRICE SUMMARY
  // ============================================================

  Widget _buildPriceSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _softWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _luxuryGold.withValues(alpha: 0.66),
        ),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildSectionTitle('Price Summary', Icons.stacked_bar_chart_rounded),
          const SizedBox(height: 18),
          if (!hasPriceQuote)
            const Padding(
              padding: EdgeInsets.only(bottom: 14),
              child: Text(
                'Public pricing is unavailable. You can still request a booking quote; the Owner will confirm the amount.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.45),
              ),
            )
          else ...[
            _priceRow(
              'Hall price',
              hallPriceValue == 0
                  ? 'Not published'
                  : formatPrice(hallPriceValue),
            ),
            const SizedBox(height: 12),
            _priceRow(
              selectedPackage,
              widget.packages.isEmpty ||
                      widget.packages
                          .where((package) => package.name == selectedPackage)
                          .every((package) => package.price == null)
                  ? 'Request a quote'
                  : formatPrice(packagePrice),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Divider(color: Color(0xFFE9DDF0), height: 1),
            ),
            _priceRow('Total', formatPrice(totalPrice), isTotal: true),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // PRICE ROW
  // ============================================================

  Widget _priceRow(
    String title,
    String price, {
    bool isTotal = false,
  }) {
    if (isTotal) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_deepPurple, _richPurple],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Total',
                style: TextStyle(
                  color: _softWhite,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _luxuryGold,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: Text(
                  price,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: _deepPurple,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          price,
          style: const TextStyle(
            color: _deepPurple,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // CONFIRM BUTTON
  // ============================================================

  Widget _buildConfirmButton() {
    final disabled = isLoading || isCheckingDates;
    return Semantics(
      button: true,
      enabled: !disabled,
      label: isLoading ? 'Submitting booking' : 'Confirm booking',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: disabled ? null : confirmBooking,
          borderRadius: BorderRadius.circular(30),
          child: Ink(
            height: 62,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: disabled
                    ? [Colors.grey.shade400, Colors.grey.shade500]
                    : const [Color(0xFFF4D98A), _luxuryGold, Color(0xFFD8A94A)],
              ),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: _luxuryGold.withValues(alpha: 0.9),
              ),
              boxShadow: disabled
                  ? const []
                  : [
                      BoxShadow(
                        color: _luxuryGold.withValues(alpha: 0.28),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading)
                  const SizedBox(
                    width: 21,
                    height: 21,
                    child: CircularProgressIndicator(
                      color: _deepPurple,
                      strokeWidth: 2.5,
                    ),
                  )
                else
                  const Icon(
                    Icons.check_circle_outline_rounded,
                    color: _deepPurple,
                    size: 23,
                  ),
                const SizedBox(width: 10),
                Text(
                  isLoading ? 'Submitting...' : 'Confirm Booking',
                  style: const TextStyle(
                    color: _deepPurple,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // CARD
  // ============================================================

  Widget _buildCard({
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _softWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _luxuryGold.withValues(alpha: 0.62),
        ),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(
    String title,
    IconData icon,
  ) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [_deepPurple, _richPurple],
            ),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: _luxuryGold, size: 21),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            color: _deepPurple,
            fontSize: 19,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _fieldLabel(String label) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: label),
          const TextSpan(
            text: ' *',
            style: TextStyle(color: Color(0xFFC23C5A)),
          ),
        ],
      ),
      style: const TextStyle(
        color: _ink,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  // ============================================================
  // TEXT FIELD
  // ============================================================

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel(label),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: _richPurple),
            filled: true,
            fillColor: _softWhite,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 16,
            ),
            hintStyle: TextStyle(color: Colors.grey.shade500),
            counterStyle: const TextStyle(
              color: _richPurple,
              fontWeight: FontWeight.w600,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _richPurple.withValues(alpha: 0.18),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: _richPurple.withValues(alpha: 0.18),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: _richPurple,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.red),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.red, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
