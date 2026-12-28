import 'package:flutter/material.dart';

import '../../models/availability_model.dart';
import '../../models/booking_model.dart';
import '../../models/hall_model.dart';
import '../../services/availability_service.dart';
import '../../services/booking_service.dart';
import '../../services/hall_service.dart';

class OwnerAvailabilityScreen extends StatefulWidget {
  const OwnerAvailabilityScreen({super.key});

  @override
  State<OwnerAvailabilityScreen> createState() =>
      _OwnerAvailabilityScreenState();
}

class _OwnerAvailabilityScreenState extends State<OwnerAvailabilityScreen> {
  static const Color _darkPurple = Color(0xFF2D084B);
  static const Color _royalPurple = Color(0xFF542080);
  static const Color _deepPurple = Color(0xFF3D1266);
  static const Color _gold = Color(0xFFE7C46A);
  static const Color _lightPurple = Color(0xFFF1E9FA);
  static const Color _background = Color(0xFFF8F6FA);
  static const Color _availableGreen = Color(0xFF36A852);
  static const Color _bookedPink = Color(0xFFF36B82);
  static const Color _blockedOrange = Color(0xFFF5A742);

  final HallService _hallService = HallService();
  final AvailabilityService _availabilityService = AvailabilityService();
  final BookingService _bookingService = BookingService();

  List<HallModel> _halls = [];
  List<AvailabilityModel> _availabilityRecords = [];
  List<BookingModel> _bookings = [];

  HallModel? _selectedHall;
  AvailabilityModel? _currentAvailability;

  DateTime _selectedDate = _dateOnly(DateTime.now());
  DateTime _visibleMonth = DateTime(
    DateTime.now().year,
    DateTime.now().month,
  );

  bool _isLoading = true;
  bool _isLoadingHallData = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _hallDataError;
  int _hallLoadGeneration = 0;

  static DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime get _today => _dateOnly(DateTime.now());

  DateTime get _lastSelectableDate => DateTime(DateTime.now().year + 2, 12, 31);

  bool get _isSelectedDatePast => _selectedDate.isBefore(_today);

  List<BookingModel> get _bookingsForSelectedDate =>
      _bookingsForDate(_selectedDate);

  bool get _selectedDateIsBooked => _isDateBooked(_selectedDate);

  @override
  void initState() {
    super.initState();
    _loadHalls();
  }

  Future<void> _loadHalls() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final halls = await _hallService.getOwnerHalls();
      if (!mounted) return;

      setState(() {
        _halls = halls;
        _selectedHall = halls.isEmpty ? null : halls.first;
        _isLoading = false;
      });

      if (_selectedHall != null) {
        await _loadSelectedHallData();
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = error.toString();
      });
    }
  }

  Future<void> _loadSelectedHallData() async {
    final hall = _selectedHall;
    if (hall == null) return;

    final generation = ++_hallLoadGeneration;
    setState(() {
      _isLoadingHallData = true;
      _hallDataError = null;
      _availabilityRecords = [];
      _bookings = [];
      _currentAvailability = null;
    });

    try {
      final results = await Future.wait([
        _availabilityService.getHallAvailability(hall.id),
        _bookingService.getOwnerBookings(),
      ]);

      if (!mounted || generation != _hallLoadGeneration) return;

      final availability = results[0] as List<AvailabilityModel>;
      final allOwnerBookings = results[1] as List<BookingModel>;

      setState(() {
        _availabilityRecords = availability;
        _bookings = allOwnerBookings
            .where((booking) => booking.hallId == hall.id)
            .toList();
        _isLoadingHallData = false;
        _applySelectedDateAvailability();
      });
    } catch (error) {
      if (!mounted || generation != _hallLoadGeneration) return;

      setState(() {
        _isLoadingHallData = false;
        _hallDataError = error.toString();
      });
      _showMessage(
        'Could not load hall availability and bookings: $error',
        isError: true,
      );
    }
  }

  void _selectHall(String? hallId) {
    if (hallId == null) return;
    final hall = _halls.where((item) => item.id == hallId).firstOrNull;
    if (hall == null || hall.id == _selectedHall?.id) return;

    setState(() {
      _selectedHall = hall;
    });
    _loadSelectedHallData();
  }

  void _applySelectedDateAvailability() {
    _currentAvailability = _availabilityForDate(_selectedDate);
  }

  AvailabilityModel? _availabilityForDate(DateTime date) {
    for (final record in _availabilityRecords) {
      if (_sameDate(record.date, date)) return record;
    }
    return null;
  }

  List<BookingModel> _bookingsForDate(DateTime date) {
    return _bookings.where((booking) {
      return _sameDate(booking.bookingDate, date) &&
          _isRelevantBooking(booking.status);
    }).toList();
  }

  bool _isRelevantBooking(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending':
      case 'approved':
      case 'confirmed':
      case 'completed':
        return true;
      default:
        return false;
    }
  }

  bool _isDateBooked(DateTime date) {
    if (_bookingsForDate(date).isNotEmpty) return true;
    return _availabilityForDate(date)?.status.trim().toLowerCase() == 'booked';
  }

  bool _sameDate(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  String _statusForDate(DateTime date) {
    if (_isDateBooked(date)) return 'Booked';

    final savedStatus =
        _availabilityForDate(date)?.status.trim().toLowerCase() ?? '';
    if (savedStatus == 'unavailable' || savedStatus == 'blocked') {
      return 'Blocked';
    }

    return 'Available';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Booked':
        return _bookedPink;
      case 'Blocked':
        return _blockedOrange;
      default:
        return _availableGreen;
    }
  }

  Future<void> _selectDate(DateTime date) async {
    if (date.isBefore(_today) || date.isAfter(_lastSelectableDate)) return;

    setState(() {
      _selectedDate = _dateOnly(date);
      _visibleMonth = DateTime(date.year, date.month);
      _applySelectedDateAvailability();
    });
  }

  void _changeMonth(int offset) {
    final nextMonth = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + offset,
    );
    final firstSelectableMonth = DateTime(_today.year, _today.month);
    final lastSelectableMonth =
        DateTime(_lastSelectableDate.year, _lastSelectableDate.month);

    if (nextMonth.isBefore(firstSelectableMonth) ||
        nextMonth.isAfter(lastSelectableMonth)) {
      return;
    }

    setState(() {
      _visibleMonth = nextMonth;
    });
  }

  Future<void> _saveAvailability(String status) async {
    final hall = _selectedHall;
    if (hall == null) {
      _showMessage('Please select a hall first.', isError: true);
      return;
    }

    if (_isSelectedDatePast) {
      _showMessage('Past dates cannot be changed.', isError: true);
      return;
    }

    if (_selectedDateIsBooked) {
      _showMessage(
        'This date has an active booking and cannot be changed.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      if (status == 'Unavailable') {
        final freshBookings = await _bookingService.getOwnerBookings();
        if (!mounted) return;

        final hallBookings = freshBookings
            .where((booking) => booking.hallId == hall.id)
            .toList();
        final hasConflict = hallBookings.any(
          (booking) =>
              _sameDate(booking.bookingDate, _selectedDate) &&
              _isRelevantBooking(booking.status),
        );

        if (hasConflict) {
          setState(() {
            _bookings = hallBookings;
            _applySelectedDateAvailability();
          });
          _showMessage(
            'This date has an active booking and cannot be blocked.',
            isError: true,
          );
          return;
        }
      }

      await _availabilityService.saveAvailability(
        hallId: hall.id,
        date: _selectedDate,
        status: status,
      );

      final updatedAvailability =
          await _availabilityService.getAvailabilityForDate(
        hallId: hall.id,
        date: _selectedDate,
      );
      if (!mounted) return;

      setState(() {
        _availabilityRecords.removeWhere(
          (record) => _sameDate(record.date, _selectedDate),
        );
        if (updatedAvailability != null) {
          _availabilityRecords.add(updatedAvailability);
        }
        _applySelectedDateAvailability();
      });

      _showMessage(
        status == 'Available'
            ? '${hall.name} marked available for ${_formatDate(_selectedDate)}.'
            : '${hall.name} blocked for ${_formatDate(_selectedDate)}.',
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage('Failed to save availability: $error', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _blockSelectedDate() async {
    if (_selectedDateIsBooked) {
      _showMessage(
        'This date has an active booking and cannot be blocked.',
        isError: true,
      );
      return;
    }
    if (_isSelectedDatePast) {
      _showMessage('Past dates cannot be blocked.', isError: true);
      return;
    }

    final hall = _selectedHall;
    if (hall == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        icon: const Icon(
          Icons.lock_rounded,
          color: _blockedOrange,
          size: 38,
        ),
        title: const Text('Block this date?'),
        content: Text(
          '${_formatDate(_selectedDate)} will be unavailable for '
          '${hall.name}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _blockedOrange,
              foregroundColor: _darkPurple,
            ),
            child: const Text('Block Date'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _saveAvailability('Unavailable');
    }
  }

  Future<void> _removeAvailability() async {
    final hall = _selectedHall;
    if (hall == null || _currentAvailability == null) return;

    if (_selectedDateIsBooked) {
      _showMessage('A booked date cannot be cleared.', isError: true);
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await _availabilityService.deleteAvailability(
        hallId: hall.id,
        date: _selectedDate,
      );
      if (!mounted) return;

      setState(() {
        _availabilityRecords.removeWhere(
          (record) => _sameDate(record.date, _selectedDate),
        );
        _applySelectedDateAvailability();
      });
      _showMessage('Custom availability status cleared.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not clear availability: $error', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _showBookingsForSelectedDate() async {
    final bookings = _bookingsForSelectedDate;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: Row(
          children: [
            const Icon(Icons.event_note_rounded, color: _royalPurple),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Bookings · ${_formatDate(_selectedDate)}',
                style: const TextStyle(
                  color: _darkPurple,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 460,
          child: bookings.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Text('No booking found for this date.'),
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: bookings.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final booking = bookings[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        leading: const CircleAvatar(
                          backgroundColor: _lightPurple,
                          child: Icon(
                            Icons.person_rounded,
                            color: _royalPurple,
                          ),
                        ),
                        title: Text(
                          booking.customerName.trim().isEmpty
                              ? 'Customer'
                              : booking.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${booking.eventType} · ${booking.guests} guests'
                          '\n${booking.status}',
                        ),
                        isThreeLine: true,
                        trailing: Text(
                          _formatPrice(booking.totalPrice),
                          style: const TextStyle(
                            color: _royalPurple,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      );
                    },
                  ),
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

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFB3263E) : _deepPurple,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _formatDate(DateTime date) {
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

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatMonth(DateTime date) {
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

    return '${months[date.month - 1]} ${date.year}';
  }

  String _formatPrice(int price) {
    return 'Rs. ${price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match.group(1)},',
        )}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _background,
      child: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _royalPurple),
            )
          : _errorMessage != null
              ? _buildError()
              : _buildContent(),
    );
  }

  Widget _buildContent() {
    if (_halls.isEmpty) return _buildNoHalls();

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 960;
        final pagePadding = constraints.maxWidth >= 1100
            ? 30.0
            : constraints.maxWidth >= 600
                ? 22.0
                : 14.0;

        return SingleChildScrollView(
          padding: EdgeInsets.all(pagePadding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 22),
                  _buildHallSelector(),
                  const SizedBox(height: 20),
                  if (_isLoadingHallData)
                    const LinearProgressIndicator(
                      color: _royalPurple,
                      backgroundColor: _lightPurple,
                    ),
                  if (_hallDataError != null) ...[
                    const SizedBox(height: 12),
                    _buildHallDataError(),
                  ],
                  const SizedBox(height: 18),
                  if (desktop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: _buildCalendarCard(),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: [
                              _buildSelectedDatePanel(),
                              const SizedBox(height: 16),
                              _buildBookingInformationCard(),
                              const SizedBox(height: 16),
                              _buildManageAvailabilityCard(desktop: true),
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _buildCalendarCard(),
                    const SizedBox(height: 18),
                    _buildSelectedDatePanel(),
                    const SizedBox(height: 16),
                    _buildBookingInformationCard(),
                    const SizedBox(height: 16),
                    _buildManageAvailabilityCard(desktop: false),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: _gold.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            Positioned(
              right: -25,
              top: -50,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.22),
                    width: 2,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 8,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 52,
                color: _royalPurple.withValues(alpha: 0.07),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [_lightPurple, Color(0xFFE9D9F7)],
                    ),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: _gold.withValues(alpha: 0.65),
                    ),
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    color: _royalPurple,
                    size: 29,
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Availability',
                        style: TextStyle(
                          color: _darkPurple,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Manage your hall availability and booking dates.',
                        style: TextStyle(
                          color: Color(0xFF766B80),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHallSelector() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Select Hall',
            style: TextStyle(
              color: _darkPurple,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedHall?.id,
            isExpanded: true,
            decoration: InputDecoration(
              prefixIcon: const Icon(
                Icons.business_rounded,
                color: _royalPurple,
              ),
              filled: true,
              fillColor: const Color(0xFFFCFAFE),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 15,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: BorderSide(
                  color: _royalPurple.withValues(alpha: 0.32),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(15),
                borderSide: const BorderSide(
                  color: _royalPurple,
                  width: 1.5,
                ),
              ),
            ),
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: _royalPurple,
            ),
            items: _halls.map((hall) {
              return DropdownMenuItem<String>(
                value: hall.id,
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_city_rounded,
                      color: _royalPurple,
                      size: 19,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        hall.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _darkPurple,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: _isSaving ? null : _selectHall,
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarCard() {
    final firstDay = DateTime(_visibleMonth.year, _visibleMonth.month);
    final firstWeekdayOffset = firstDay.weekday % 7;
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final cellCount = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;
    final firstSelectableMonth = DateTime(_today.year, _today.month);
    final lastSelectableMonth =
        DateTime(_lastSelectableDate.year, _lastSelectableDate.month);
    final previousEnabled =
        DateTime(_visibleMonth.year, _visibleMonth.month - 1)
                .compareTo(firstSelectableMonth) >=
            0;
    final nextEnabled = DateTime(_visibleMonth.year, _visibleMonth.month + 1)
            .compareTo(lastSelectableMonth) <=
        0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 470;
              final title = Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.calendar_month_rounded,
                      color: _gold,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Text(
                    'Select Date',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              );
              final monthNavigation = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: previousEnabled ? () => _changeMonth(-1) : null,
                    tooltip: 'Previous month',
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: Colors.white,
                    disabledColor: Colors.white38,
                  ),
                  Text(
                    _formatMonth(_visibleMonth),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: nextEnabled ? () => _changeMonth(1) : null,
                    tooltip: 'Next month',
                    icon: const Icon(Icons.chevron_right_rounded),
                    color: Colors.white,
                    disabledColor: Colors.white38,
                  ),
                ],
              );

              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_royalPurple, _darkPurple],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.6),
                  ),
                ),
                child: compact
                    ? Column(
                        children: [
                          Row(
                            children: [
                              title,
                              const Spacer(),
                              IconButton(
                                onPressed: previousEnabled
                                    ? () => _changeMonth(-1)
                                    : null,
                                tooltip: 'Previous month',
                                icon: const Icon(Icons.chevron_left_rounded),
                                color: Colors.white,
                                disabledColor: Colors.white38,
                              ),
                              IconButton(
                                onPressed:
                                    nextEnabled ? () => _changeMonth(1) : null,
                                tooltip: 'Next month',
                                icon: const Icon(Icons.chevron_right_rounded),
                                color: Colors.white,
                                disabledColor: Colors.white38,
                              ),
                            ],
                          ),
                          Text(
                            _formatMonth(_visibleMonth),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          title,
                          const Spacer(),
                          monthNavigation,
                        ],
                      ),
              );
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: const [
              'Sun',
              'Mon',
              'Tue',
              'Wed',
              'Thu',
              'Fri',
              'Sat',
            ]
                .map(
                  (day) => Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: TextStyle(
                          color: _royalPurple,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 4.0;
              final cellWidth = (constraints.maxWidth - 6 * gap) / 7;
              final ratio = cellWidth / 43;

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cellCount,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  crossAxisSpacing: gap,
                  mainAxisSpacing: gap,
                  childAspectRatio: ratio,
                ),
                itemBuilder: (context, index) {
                  final dayNumber = index - firstWeekdayOffset + 1;
                  if (dayNumber < 1 || dayNumber > daysInMonth) {
                    return const SizedBox.shrink();
                  }

                  final date = DateTime(
                    _visibleMonth.year,
                    _visibleMonth.month,
                    dayNumber,
                  );
                  return _buildCalendarDate(date);
                },
              );
            },
          ),
          const SizedBox(height: 18),
          _buildCalendarLegend(),
        ],
      ),
    );
  }

  Widget _buildCalendarDate(DateTime date) {
    final selected = _sameDate(date, _selectedDate);
    final past = date.isBefore(_today);
    final outsideRange = date.isAfter(_lastSelectableDate);
    final status = _statusForDate(date);
    final color = _statusColor(status);
    final enabled = !past && !outsideRange && !_isLoadingHallData;

    final Color background = selected
        ? _royalPurple
        : past || outsideRange
            ? const Color(0xFFF1EFF3)
            : switch (status) {
                'Booked' => const Color(0xFFFFE9ED),
                'Blocked' => const Color(0xFFFFF1DF),
                _ => const Color(0xFFEAF6EC),
              };

    final Color foreground = selected
        ? Colors.white
        : past || outsideRange
            ? const Color(0xFFAAA4AE)
            : color;

    return Semantics(
      button: enabled,
      selected: selected,
      label: '${_formatDate(date)}, $status',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? () => _selectDate(date) : null,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: selected ? _gold : Colors.transparent,
                width: selected ? 2 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: _darkPurple.withValues(alpha: 0.16),
                        blurRadius: 9,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? _gold : color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarLegend() {
    return Wrap(
      spacing: 16,
      runSpacing: 10,
      children: [
        _legendItem(_availableGreen, 'Available'),
        _legendItem(_bookedPink, 'Booked'),
        _legendItem(_blockedOrange, 'Blocked'),
        _legendItem(_royalPurple, 'Selected Date'),
      ],
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: color == _royalPurple ? _gold : Colors.transparent,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF655A70),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildSelectedDatePanel() {
    final status =
        _isLoadingHallData ? 'Loading' : _statusForDate(_selectedDate);
    final statusColor =
        status == 'Loading' ? _royalPurple : _statusColor(status);
    final hall = _selectedHall;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Selected Date',
                  style: TextStyle(
                    color: _darkPurple,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _formatDate(_selectedDate),
            style: const TextStyle(
              color: _royalPurple,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 15),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: _lightPurple,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.location_city_rounded,
                  color: _royalPurple,
                  size: 20,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    hall?.name ?? 'Select a hall',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _darkPurple,
                      fontWeight: FontWeight.w700,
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

  Widget _buildBookingInformationCard() {
    final bookings = _bookingsForSelectedDate;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _lightPurple,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _royalPurple.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(
                Icons.receipt_long_rounded,
                color: _royalPurple,
                size: 21,
              ),
              SizedBox(width: 9),
              Text(
                'Booking Information',
                style: TextStyle(
                  color: _darkPurple,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoadingHallData)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(
                  color: _royalPurple,
                ),
              ),
            )
          else if (_hallDataError != null)
            _buildEmptyBookingState(
              icon: Icons.cloud_off_rounded,
              message: 'Booking information could not be loaded.',
            )
          else if (bookings.isEmpty)
            _buildEmptyBookingState(
              icon: Icons.event_busy_rounded,
              message: 'No booking found for this date.',
            )
          else
            Column(
              children: [
                for (var index = 0; index < bookings.length; index++) ...[
                  if (index > 0) ...[
                    const SizedBox(height: 12),
                    Divider(
                      color: _royalPurple.withValues(alpha: 0.16),
                      height: 1,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (bookings.length > 1)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Text(
                          'Booking ${index + 1}',
                          style: const TextStyle(
                            color: _royalPurple,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  _bookingDetailRow(
                    Icons.person_rounded,
                    'Customer',
                    bookings[index].customerName.trim().isEmpty
                        ? 'Customer'
                        : bookings[index].customerName,
                  ),
                  const SizedBox(height: 9),
                  _bookingDetailRow(
                    Icons.people_alt_rounded,
                    'Guests',
                    '${bookings[index].guests}',
                  ),
                  const SizedBox(height: 9),
                  _bookingDetailRow(
                    Icons.celebration_rounded,
                    'Event Type',
                    bookings[index].eventType,
                  ),
                  const SizedBox(height: 9),
                  _bookingDetailRow(
                    Icons.payments_rounded,
                    'Booking Amount',
                    _formatPrice(bookings[index].totalPrice),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _bookingDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: _royalPurple, size: 18),
        const SizedBox(width: 9),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6D5E7C),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _darkPurple,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyBookingState({
    required IconData icon,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: [
          Icon(icon, color: _royalPurple.withValues(alpha: 0.65), size: 29),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF655A70),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManageAvailabilityCard({required bool desktop}) {
    final canEdit = !_isSaving &&
        !_isLoadingHallData &&
        _selectedHall != null &&
        !_selectedDateIsBooked &&
        !_isSelectedDatePast;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Manage Availability',
            style: TextStyle(
              color: _darkPurple,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _selectedDateIsBooked
                ? 'Active bookings cannot be manually changed.'
                : _isSelectedDatePast
                    ? 'Past dates are read-only.'
                    : 'Update the selected date for ${_selectedHall?.name ?? 'your hall'}.',
            style: const TextStyle(
              color: Color(0xFF776C80),
              fontSize: 12,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final singleColumn = !desktop && constraints.maxWidth < 520;
              final buttonHeight = singleColumn ? 52.0 : 78.0;
              final buttons = [
                _availabilityAction(
                  icon: Icons.check_circle_rounded,
                  label: 'Mark Available',
                  color: _availableGreen,
                  background: const Color(0xFFE8F5EA),
                  enabled: canEdit,
                  height: buttonHeight,
                  onPressed: () => _saveAvailability('Available'),
                ),
                _availabilityAction(
                  icon: Icons.lock_rounded,
                  label: 'Block Date',
                  color: _blockedOrange,
                  background: const Color(0xFFFFF2DF),
                  enabled: canEdit,
                  height: buttonHeight,
                  onPressed: _blockSelectedDate,
                ),
                _availabilityAction(
                  icon: Icons.view_list_rounded,
                  label: 'View Bookings',
                  color: _royalPurple,
                  background: _lightPurple,
                  enabled: !_isLoadingHallData && !_isSaving,
                  height: buttonHeight,
                  onPressed: _showBookingsForSelectedDate,
                ),
              ];

              if (singleColumn) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < buttons.length; index++) ...[
                      if (index > 0) const SizedBox(height: 9),
                      buttons[index],
                    ],
                  ],
                );
              }

              return Row(
                children: [
                  for (var index = 0; index < buttons.length; index++) ...[
                    if (index > 0) const SizedBox(width: 8),
                    Expanded(child: buttons[index]),
                  ],
                ],
              );
            },
          ),
          if (_currentAvailability != null && !_selectedDateIsBooked) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _isSaving || _isLoadingHallData
                    ? null
                    : _removeAvailability,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Clear custom status'),
                style: TextButton.styleFrom(
                  foregroundColor: _royalPurple,
                ),
              ),
            ),
          ],
          if (_isSaving) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              color: _royalPurple,
              backgroundColor: _lightPurple,
            ),
          ],
        ],
      ),
    );
  }

  Widget _availabilityAction({
    required IconData icon,
    required String label,
    required Color color,
    required Color background,
    required bool enabled,
    required double height,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: height,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: color,
          disabledBackgroundColor: const Color(0xFFEDEAF0),
          disabledForegroundColor: const Color(0xFF9A939F),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(
              color:
                  enabled ? color.withValues(alpha: 0.22) : Colors.transparent,
            ),
          ),
        ),
        child: height < 60
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 19),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 22),
                  const SizedBox(height: 5),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(
        color: _gold.withValues(alpha: 0.35),
      ),
      boxShadow: [
        BoxShadow(
          color: _darkPurple.withValues(alpha: 0.06),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }

  Widget _buildHallDataError() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE7B4B4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFB3263E)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Could not load availability: $_hallDataError',
              style: const TextStyle(
                color: Color(0xFF7C2432),
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            onPressed: _loadSelectedHallData,
            tooltip: 'Retry loading',
            icon: const Icon(Icons.refresh_rounded),
            color: _royalPurple,
          ),
        ],
      ),
    );
  }

  Widget _buildNoHalls() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.all(30),
          decoration: _cardDecoration(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: const BoxDecoration(
                  color: _lightPurple,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.business_rounded,
                  color: _royalPurple,
                  size: 38,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'No Halls Found',
                style: TextStyle(
                  color: _darkPurple,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Add a wedding hall first to manage its availability.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF766B80),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.all(26),
          decoration: _cardDecoration(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFB3263E),
                size: 56,
              ),
              const SizedBox(height: 14),
              const Text(
                'Something went wrong',
                style: TextStyle(
                  color: _darkPurple,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage ?? 'Unable to load halls.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF766B80),
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _loadHalls,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _royalPurple,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
