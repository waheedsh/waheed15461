import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/booking_model.dart';
import '../../models/notification_model.dart';
import '../../services/booking_service.dart';
import '../../services/notification_service.dart';
import '../payment_screen.dart';
import 'booking_details_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _royalPurple = Color(0xFF542080);
  static const Color _gold = Color(0xFFE7C46A);
  static const Color _background = Color(0xFFF8F6FA);

  final NotificationService _notificationService = NotificationService();
  final BookingService _bookingService = BookingService();
  StreamSubscription<List<NotificationModel>>? _notificationsSubscription;

  List<NotificationModel> _notifications = [];
  bool _isLoading = true;
  bool _isMarkingAll = false;
  bool _isDeletingAll = false;
  String? _loadError;
  final Set<String> _openingIds = {};
  final Set<String> _deletingIds = {};

  @override
  void initState() {
    super.initState();
    _listenForNotifications();
  }

  @override
  void dispose() {
    _notificationsSubscription?.cancel();
    super.dispose();
  }

  void _listenForNotifications() {
    _notificationsSubscription =
        _notificationService.notificationsStream().listen(
      (notifications) {
        if (!mounted) return;
        setState(() {
          _notifications = notifications;
          _isLoading = false;
          _loadError = null;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _loadError = error.toString().replaceFirst('Exception: ', '');
        });
      },
    );
  }

  Future<void> _refreshNotifications() async {
    try {
      final notifications = await _notificationService.getNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _loadError = null;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.toString().replaceFirst('Exception: ', '');
      });
      _showMessage('Unable to refresh notifications.', isError: true);
    }
  }

  NotificationModel _withReadState(
    NotificationModel notification, {
    required bool isRead,
  }) {
    return NotificationModel(
      id: notification.id,
      userId: notification.userId,
      title: notification.title,
      message: notification.message,
      type: notification.type,
      bookingId: notification.bookingId,
      hallId: notification.hallId,
      isRead: isRead,
      createdAt: notification.createdAt,
    );
  }

  Future<void> _markAsRead(NotificationModel notification) async {
    if (notification.isRead) return;

    final index =
        _notifications.indexWhere((item) => item.id == notification.id);
    if (index < 0) return;
    final previous = _notifications[index];
    setState(() {
      _notifications[index] = _withReadState(notification, isRead: true);
    });

    try {
      await _notificationService.markAsRead(notification.id);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        final currentIndex =
            _notifications.indexWhere((item) => item.id == notification.id);
        if (currentIndex >= 0) _notifications[currentIndex] = previous;
      });
      _showMessage(
        'Could not mark notification as read: $error',
        isError: true,
      );
    }
  }

  Future<void> _markAllAsRead() async {
    if (_isMarkingAll) return;
    if (_notifications.every((notification) => notification.isRead)) {
      _showMessage('All notifications are already read.');
      return;
    }

    final previous = List<NotificationModel>.of(_notifications);
    setState(() {
      _isMarkingAll = true;
      _notifications = _notifications
          .map((notification) => _withReadState(notification, isRead: true))
          .toList();
    });

    try {
      await _notificationService.markAllAsRead();
      if (!mounted) return;
      _showMessage('All notifications marked as read.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _notifications = previous);
      _showMessage(
        'Could not mark all notifications as read: $error',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isMarkingAll = false);
    }
  }

  Future<bool> _confirmClearNotifications() async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text(
              'Clear notifications?',
              style: TextStyle(
                color: _deepPurple,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: const Text(
              'This will permanently remove all your notifications.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _royalPurple,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Clear all'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _clearNotifications() async {
    if (_isDeletingAll) return;
    if (_notifications.isEmpty) {
      _showMessage('There are no notifications to clear.');
      return;
    }

    if (!await _confirmClearNotifications() || !mounted) return;
    final previous = List<NotificationModel>.of(_notifications);
    setState(() {
      _isDeletingAll = true;
      _notifications = [];
    });

    try {
      await _notificationService.deleteAllNotifications();
      if (!mounted) return;
      _showMessage('All notifications cleared.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _notifications = previous);
      _showMessage(
        'Could not clear notifications: $error',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isDeletingAll = false);
    }
  }

  Future<void> _deleteOne(NotificationModel notification) async {
    if (_deletingIds.contains(notification.id)) return;
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Delete notification?'),
            content:
                const Text('This notification will be permanently removed.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;

    final index =
        _notifications.indexWhere((item) => item.id == notification.id);
    if (index < 0) return;
    final previous = _notifications[index];
    setState(() {
      _deletingIds.add(notification.id);
      _notifications.removeAt(index);
    });

    try {
      await _notificationService.deleteNotification(notification.id);
      if (mounted) _showMessage('Notification deleted.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (!_notifications.any((item) => item.id == notification.id)) {
          _notifications.insert(
              index.clamp(0, _notifications.length), previous);
        }
      });
      _showMessage('Could not delete notification: $error', isError: true);
    } finally {
      if (mounted) setState(() => _deletingIds.remove(notification.id));
    }
  }

  Future<void> _openNotification(NotificationModel notification) async {
    if (_openingIds.contains(notification.id)) return;
    setState(() => _openingIds.add(notification.id));
    await _markAsRead(notification);

    try {
      if (notification.bookingId.trim().isEmpty) {
        await _showAnnouncement(notification);
        return;
      }

      final BookingModel? booking =
          await _bookingService.getMyBookingById(notification.bookingId);
      if (!mounted) return;
      if (booking == null) {
        _showMessage(
          'The related booking could not be found.',
          isError: true,
        );
        return;
      }

      if (_isPaymentType(notification.type) && _canPay(booking)) {
        await Navigator.push<bool>(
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
              guestCount: booking.guests,
              packageName: booking.packageName,
            ),
          ),
        );
      } else {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => BookingDetailsScreen(booking: booking),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not open notification: $error', isError: true);
    } finally {
      if (mounted) setState(() => _openingIds.remove(notification.id));
    }
  }

  bool _isPaymentType(String type) {
    final value = type.trim().toLowerCase();
    return value.startsWith('payment') || value == 'payment';
  }

  bool _canPay(BookingModel booking) {
    final bookingStatus = booking.status.trim().toLowerCase();
    final paymentStatus = booking.paymentStatus.trim().toLowerCase();
    return bookingStatus == 'approved' &&
        const {'pending', 'unpaid', 'rejected', 'failed'}
            .contains(paymentStatus);
  }

  Future<void> _showAnnouncement(NotificationModel notification) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          notification.title.isEmpty ? 'Announcement' : notification.title,
          style: const TextStyle(
            color: _deepPurple,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(notification.message),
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
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? Colors.red.shade700 : _royalPurple,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
  }

  String _normalizedType(String type) => type.trim().toLowerCase();

  IconData _iconFor(String type) {
    switch (_normalizedType(type)) {
      case 'booking':
      case 'booking_created':
      case 'booking_submitted':
        return Icons.event_available_rounded;
      case 'approved':
      case 'booking_approved':
      case 'completed':
      case 'booking_completed':
        return Icons.check_circle_rounded;
      case 'rejected':
      case 'booking_rejected':
      case 'cancelled':
      case 'booking_cancelled':
        return Icons.cancel_rounded;
      case 'payment_pending':
      case 'payment_submitted':
        return Icons.credit_card_rounded;
      case 'payment':
      case 'payment_received':
      case 'payment_successful':
      case 'payment_verified':
        return Icons.account_balance_wallet_rounded;
      case 'payment_rejected':
        return Icons.money_off_csred_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (_normalizedType(type)) {
      case 'approved':
      case 'booking_approved':
      case 'completed':
      case 'booking_completed':
      case 'payment_received':
      case 'payment_successful':
      case 'payment_verified':
        return const Color(0xFF2EAD55);
      case 'rejected':
      case 'booking_rejected':
      case 'cancelled':
      case 'booking_cancelled':
      case 'payment_rejected':
        return const Color(0xFFE5485D);
      case 'payment':
      case 'payment_pending':
      case 'payment_submitted':
        return const Color(0xFFE39A13);
      case 'booking':
      case 'booking_created':
      case 'booking_submitted':
        return _royalPurple;
      default:
        return _royalPurple;
    }
  }

  String _formatTime(DateTime? dateTime) {
    if (dateTime == null) return 'Just now';
    final difference = DateTime.now().difference(dateTime);
    if (difference.isNegative || difference.inSeconds < 60) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
    if (difference.inHours < 24) return '${difference.inHours} hr ago';
    if (difference.inDays < 7) {
      return '${difference.inDays} day${difference.inDays == 1 ? '' : 's'} ago';
    }
    return '${dateTime.day.toString().padLeft(2, '0')}/'
        '${dateTime.month.toString().padLeft(2, '0')}/${dateTime.year}';
  }

  Widget _buildHero(int unreadCount) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        return Container(
          height: compact ? 188 : 176,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _gold.withValues(alpha: 0.75)),
            gradient: const LinearGradient(
              colors: [_deepPurple, _royalPurple, Color(0xFF6D2584)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.18),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: constraints.maxWidth * 0.43,
                child: Image.asset(
                  'assets/images/banners/login_wedding_bg.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  cacheWidth: 700,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFF542080),
                      Color(0xF22D084B),
                      Color(0x402D084B),
                    ],
                    stops: [0, 0.62, 1],
                  ),
                ),
              ),
              Positioned(
                right: compact ? 14 : 42,
                top: compact ? 40 : 30,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      Icons.notifications_active_rounded,
                      size: compact ? 76 : 96,
                      color: _gold,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    Positioned(
                      top: -5,
                      right: -9,
                      child: Container(
                        width: 25,
                        height: 25,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFE5485D),
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(compact ? 18 : 24, 20, 100, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: _gold.withValues(alpha: 0.7),
                            ),
                          ),
                          child: const Icon(
                            Icons.notifications_active_rounded,
                            color: _gold,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Container(
                          width: 2,
                          height: 50,
                          color: _gold.withValues(alpha: 0.9),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Text(
                            'Stay in the loop',
                            maxLines: 2,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              height: 1.1,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Important updates about your bookings, payments and special events.',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.88),
                        fontSize: compact ? 11 : 13,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 11),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.mark_email_unread_rounded,
                            color: _gold,
                            size: 17,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            '$unreadCount unread '
                            '${unreadCount == 1 ? 'notification' : 'notifications'}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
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
      },
    );
  }

  Widget _buildUnreadCounter(int unreadCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFEDE1F7),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _royalPurple.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.mark_email_unread_rounded,
            color: _royalPurple,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$unreadCount unread '
              '${unreadCount == 1 ? 'notification' : 'notifications'}',
              style: const TextStyle(
                color: _royalPurple,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: _royalPurple,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              '$unreadCount',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(NotificationModel notification) {
    final accent = _colorFor(notification.type);
    final isOpening = _openingIds.contains(notification.id);
    return Dismissible(
      key: ValueKey(notification.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        await _deleteOne(notification);
        return false;
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: const Color(0xFFFFE7E9),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.red),
      ),
      child: Material(
        color: notification.isRead ? Colors.white : const Color(0xFFFCF8FF),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: isOpening ? null : () => _openNotification(notification),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: notification.isRead
                    ? const Color(0xFFEAE5EE)
                    : _royalPurple.withValues(alpha: 0.36),
              ),
              boxShadow: [
                BoxShadow(
                  color: _deepPurple.withValues(alpha: 0.055),
                  blurRadius: 13,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(_iconFor(notification.type),
                      color: accent, size: 26),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.title.isEmpty
                                  ? 'Notification'
                                  : notification.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFF21162A),
                                fontSize: 15,
                                height: 1.2,
                                fontWeight: notification.isRead
                                    ? FontWeight.w700
                                    : FontWeight.w900,
                              ),
                            ),
                          ),
                          if (isOpening)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _royalPurple,
                              ),
                            )
                          else if (!notification.isRead)
                            Container(
                              width: 9,
                              height: 9,
                              margin: const EdgeInsets.only(left: 8),
                              decoration: const BoxDecoration(
                                color: _royalPurple,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        notification.message,
                        style: TextStyle(
                          color: const Color(0xFF514A57),
                          fontSize: 13,
                          height: 1.4,
                          fontWeight: notification.isRead
                              ? FontWeight.w400
                              : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            size: 14,
                            color: Color(0xFF77717D),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _formatTime(notification.createdAt),
                            style: const TextStyle(
                              color: Color(0xFF77717D),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (notification.bookingId.trim().isNotEmpty) ...[
                            const SizedBox(width: 10),
                            const Icon(
                              Icons.open_in_new_rounded,
                              size: 13,
                              color: _royalPurple,
                            ),
                            const SizedBox(width: 3),
                            const Text(
                              'View details',
                              style: TextStyle(
                                color: _royalPurple,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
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

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: _royalPurple.withValues(alpha: 0.09),
                shape: BoxShape.circle,
                border: Border.all(color: _gold.withValues(alpha: 0.7)),
              ),
              child: const Icon(
                Icons.notifications_none_rounded,
                size: 56,
                color: _royalPurple,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No Notifications Yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _deepPurple,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'You are all caught up. New updates will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF716B76),
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: _royalPurple,
              size: 48,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load notifications',
              style: TextStyle(
                color: _deepPurple,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _loadError ?? 'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF716B76)),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _refreshNotifications,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _royalPurple,
                side: const BorderSide(color: _royalPurple),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount =
        _notifications.where((notification) => !notification.isRead).length;
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width >= 1000 ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            onPressed:
                _isMarkingAll || unreadCount == 0 ? null : _markAllAsRead,
            icon: _isMarkingAll
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _gold,
                    ),
                  )
                : const Icon(Icons.done_all_rounded),
          ),
          IconButton(
            tooltip: 'Clear notifications',
            onPressed: _isDeletingAll || _notifications.isEmpty
                ? null
                : _clearNotifications,
            icon: _isDeletingAll
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _gold,
                    ),
                  )
                : const Icon(Icons.delete_sweep_outlined),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _royalPurple),
            )
          : _loadError != null && _notifications.isEmpty
              ? _buildErrorState()
              : _notifications.isEmpty
                  ? _buildEmptyState()
                  : RefreshIndicator(
                      color: _royalPurple,
                      onRefresh: _refreshNotifications,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1100),
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              16,
                              horizontalPadding,
                              30,
                            ),
                            children: [
                              _buildHero(unreadCount),
                              const SizedBox(height: 16),
                              _buildUnreadCounter(unreadCount),
                              const SizedBox(height: 14),
                              if (_loadError != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    'Could not refresh: $_loadError',
                                    style: TextStyle(
                                      color: Colors.red.shade700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ..._notifications.map(_buildNotificationCard),
                            ],
                          ),
                        ),
                      ),
                    ),
    );
  }
}
