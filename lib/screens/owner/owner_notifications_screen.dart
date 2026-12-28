import 'package:flutter/material.dart';

import '../../models/notification_model.dart';
import '../../services/notification_service.dart';

enum _NotificationFilter {
  all,
  bookingRequests,
  updates,
  system,
}

class OwnerNotificationsScreen extends StatefulWidget {
  const OwnerNotificationsScreen({super.key});

  @override
  State<OwnerNotificationsScreen> createState() =>
      _OwnerNotificationsScreenState();
}

class _OwnerNotificationsScreenState extends State<OwnerNotificationsScreen> {
  static const _darkPurple = Color(0xFF2D084B);
  static const _royalPurple = Color(0xFF542080);
  static const _gold = Color(0xFFE7C46A);
  static const _lightPurple = Color(0xFFF1E9FA);
  static const _background = Color(0xFFF8F6FA);
  static const _successGreen = Color(0xFF36A852);
  static const _deleteRed = Color(0xFFE54848);

  static const _monthNames = [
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

  final NotificationService _notificationService = NotificationService();
  final Set<String> _processingIds = <String>{};

  late Stream<List<NotificationModel>> _notificationsStream;
  _NotificationFilter _selectedFilter = _NotificationFilter.all;
  bool _isMarkingAll = false;
  bool _isDeletingAll = false;

  @override
  void initState() {
    super.initState();
    _notificationsStream = _notificationService.notificationsStream();
  }

  Future<void> _refreshNotifications() async {
    try {
      await _notificationService.getNotifications();
      if (!mounted) return;
      setState(() {
        _notificationsStream = _notificationService.notificationsStream();
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Could not refresh notifications: $error',
        isError: true,
      );
    }
  }

  Future<void> _markAsRead(NotificationModel notification) async {
    if (notification.isRead || _processingIds.contains(notification.id)) {
      return;
    }

    setState(() => _processingIds.add(notification.id));
    try {
      await _notificationService.markAsRead(notification.id);
      if (!mounted) return;
      _showMessage('Notification marked as read.');
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Could not update notification: $error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(notification.id));
      }
    }
  }

  Future<void> _markAllAsRead() async {
    if (_isMarkingAll) return;

    setState(() => _isMarkingAll = true);
    try {
      await _notificationService.markAllAsRead();
      if (!mounted) return;
      _showMessage('All notifications marked as read.');
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Could not update notifications: $error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isMarkingAll = false);
      }
    }
  }

  Future<void> _deleteNotification(NotificationModel notification) async {
    if (_processingIds.contains(notification.id)) return;

    setState(() => _processingIds.add(notification.id));
    try {
      await _notificationService.deleteNotification(notification.id);
      if (!mounted) return;
      _showMessage('Notification deleted.');
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Could not delete notification: $error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(notification.id));
      }
    }
  }

  Future<void> _deleteAllNotifications() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_sweep_outlined, color: _deleteRed),
        title: const Text('Delete all notifications?'),
        content: const Text(
          'This will permanently delete all your notifications.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _deleteRed),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || _isDeletingAll) return;

    setState(() => _isDeletingAll = true);
    try {
      await _notificationService.deleteAllNotifications();
      if (!mounted) return;
      _showMessage('All notifications deleted.');
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        'Could not delete notifications: $error',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isDeletingAll = false);
      }
    }
  }

  void _retryStream() {
    setState(() {
      _notificationsStream = _notificationService.notificationsStream();
    });
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? _deleteRed : _darkPurple,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  _NotificationFilter _filterFor(NotificationModel notification) {
    final type = notification.type.trim().toLowerCase();
    if (type == 'booking_created' ||
        type == 'new_booking' ||
        type == 'booking_request') {
      return _NotificationFilter.bookingRequests;
    }
    if (type == 'system' || type == 'general') {
      return _NotificationFilter.system;
    }
    return _NotificationFilter.updates;
  }

  List<NotificationModel> _notificationsForFilter(
    List<NotificationModel> notifications,
    _NotificationFilter filter,
  ) {
    if (filter == _NotificationFilter.all) return notifications;
    return notifications
        .where((notification) => _filterFor(notification) == filter)
        .toList();
  }

  int _countForFilter(
    List<NotificationModel> notifications,
    _NotificationFilter filter,
  ) {
    if (filter == _NotificationFilter.all) return notifications.length;
    return notifications
        .where((notification) => _filterFor(notification) == filter)
        .length;
  }

  String _filterLabel(_NotificationFilter filter) {
    switch (filter) {
      case _NotificationFilter.all:
        return 'All';
      case _NotificationFilter.bookingRequests:
        return 'Booking Requests';
      case _NotificationFilter.updates:
        return 'Updates';
      case _NotificationFilter.system:
        return 'System';
    }
  }

  IconData _filterIcon(_NotificationFilter filter) {
    switch (filter) {
      case _NotificationFilter.all:
        return Icons.inbox_rounded;
      case _NotificationFilter.bookingRequests:
        return Icons.event_note_rounded;
      case _NotificationFilter.updates:
        return Icons.sync_rounded;
      case _NotificationFilter.system:
        return Icons.settings_suggest_rounded;
    }
  }

  Color _notificationColor(String type) {
    switch (type.trim().toLowerCase()) {
      case 'approved':
      case 'confirmed':
      case 'success':
      case 'booking_approved':
      case 'booking_completed':
        return _successGreen;
      case 'rejected':
      case 'cancelled':
      case 'canceled':
      case 'error':
      case 'booking_rejected':
      case 'booking_cancelled':
        return _deleteRed;
      case 'booking':
      case 'new_booking':
      case 'booking_created':
      case 'booking_request':
        return _gold;
      case 'payment_received':
      case 'payment':
        return const Color(0xFFB78321);
      default:
        return _royalPurple;
    }
  }

  IconData _notificationIcon(String type) {
    switch (type.trim().toLowerCase()) {
      case 'approved':
      case 'confirmed':
      case 'success':
      case 'booking_approved':
      case 'booking_completed':
        return Icons.check_circle_rounded;
      case 'rejected':
      case 'cancelled':
      case 'canceled':
      case 'error':
      case 'booking_rejected':
      case 'booking_cancelled':
        return Icons.event_busy_rounded;
      case 'booking':
      case 'new_booking':
      case 'booking_created':
      case 'booking_request':
        return Icons.event_available_rounded;
      case 'payment_received':
      case 'payment':
        return Icons.payments_rounded;
      case 'system':
      case 'general':
        return Icons.settings_suggest_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Just now';

    final localDate = date.toLocal();
    final hour = localDate.hour % 12 == 0 ? 12 : localDate.hour % 12;
    final minute = localDate.minute.toString().padLeft(2, '0');
    final period = localDate.hour < 12 ? 'AM' : 'PM';
    return '${_monthNames[localDate.month - 1]} ${localDate.day}, '
        '${localDate.year}  •  $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _background,
      child: StreamBuilder<List<NotificationModel>>(
        stream: _notificationsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildErrorState();
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return _buildLoadingState();
          }

          final notifications = snapshot.data ?? const <NotificationModel>[];
          final unreadCount = notifications
              .where((notification) => !notification.isRead)
              .length;
          final visibleNotifications =
              _notificationsForFilter(notifications, _selectedFilter);

          return LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth =
                  constraints.maxWidth >= 1200 ? 1120.0 : constraints.maxWidth;

              return RefreshIndicator(
                color: _royalPurple,
                onRefresh: _refreshNotifications,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: contentWidth),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                            child: _buildHeader(
                              unreadCount,
                              constraints.maxWidth - 40,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: contentWidth),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                            child: _buildControls(notifications),
                          ),
                        ),
                      ),
                    ),
                    if (visibleNotifications.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: contentWidth),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: _buildEmptyState(notifications.isEmpty),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final notification = visibleNotifications[index];
                              return Center(
                                child: ConstrainedBox(
                                  constraints:
                                      BoxConstraints(maxWidth: contentWidth),
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: _buildNotificationCard(notification),
                                  ),
                                ),
                              );
                            },
                            childCount: visibleNotifications.length,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHeader(int unreadCount, double availableWidth) {
    final showDecoration = availableWidth > 640;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_darkPurple, _royalPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _gold.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.16),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: _lightPurple,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _gold.withValues(alpha: 0.75)),
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              color: _royalPurple,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Notifications',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  unreadCount == 0
                      ? 'You are all caught up.'
                      : '$unreadCount unread '
                          '${unreadCount == 1 ? 'notification' : 'notifications'}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.82),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (showDecoration) ...[
            const SizedBox(width: 20),
            const _WeddingDecoration(),
          ],
        ],
      ),
    );
  }

  Widget _buildControls(List<NotificationModel> notifications) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final filterTabs = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _NotificationFilter.values.map((filter) {
            final selected = filter == _selectedFilter;
            return _buildFilterButton(
              filter: filter,
              count: _countForFilter(notifications, filter),
              selected: selected,
            );
          }).toList(),
        );

        final actions = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _isMarkingAll ? null : _markAllAsRead,
              icon: _isMarkingAll
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('Mark All as Read'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _royalPurple,
                side: BorderSide(color: _royalPurple.withValues(alpha: 0.3)),
                backgroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'More notification actions',
              onSelected: (value) {
                if (value == 'delete_all') _deleteAllNotifications();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'delete_all',
                  child: Row(
                    children: [
                      Icon(Icons.delete_sweep_outlined, color: _deleteRed),
                      SizedBox(width: 10),
                      Text('Delete all notifications'),
                    ],
                  ),
                ),
              ],
              child: Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: _royalPurple.withValues(alpha: 0.2),
                  ),
                ),
                child: _isDeletingAll
                    ? const Padding(
                        padding: EdgeInsets.all(13),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.more_horiz, color: _royalPurple),
              ),
            ),
          ],
        );

        if (constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              filterTabs,
              const SizedBox(height: 12),
              actions,
            ],
          );
        }

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [filterTabs, actions],
        );
      },
    );
  }

  Widget _buildFilterButton({
    required _NotificationFilter filter,
    required int count,
    required bool selected,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => setState(() => _selectedFilter = filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: [_royalPurple, _darkPurple],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected
                  ? _gold.withValues(alpha: 0.85)
                  : _royalPurple.withValues(alpha: 0.14),
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _royalPurple.withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _filterIcon(filter),
                size: 17,
                color: selected ? Colors.white : _royalPurple,
              ),
              const SizedBox(width: 7),
              Text(
                _filterLabel(filter),
                style: TextStyle(
                  color: selected ? Colors.white : _royalPurple,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.16)
                      : _lightPurple,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: selected ? Colors.white : _royalPurple,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationCard(NotificationModel notification) {
    final color = _notificationColor(notification.type);
    final isProcessing = _processingIds.contains(notification.id);

    return Container(
      decoration: BoxDecoration(
        color: notification.isRead ? Colors.white : const Color(0xFFFCFAFF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: notification.isRead
              ? _royalPurple.withValues(alpha: 0.12)
              : _royalPurple.withValues(alpha: 0.32),
          width: notification.isRead ? 1 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(
              alpha: notification.isRead ? 0.035 : 0.075,
            ),
            blurRadius: notification.isRead ? 10 : 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: color.withValues(alpha: 0.18)),
              ),
              child: Icon(
                _notificationIcon(notification.type),
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title.trim().isEmpty
                              ? 'Notification'
                              : notification.title,
                          style: TextStyle(
                            color: _darkPurple,
                            fontSize: 15,
                            height: 1.3,
                            fontWeight: notification.isRead
                                ? FontWeight.w600
                                : FontWeight.w800,
                          ),
                        ),
                      ),
                      if (!notification.isRead)
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(left: 8, top: 5),
                          decoration: const BoxDecoration(
                            color: _royalPurple,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    notification.message,
                    style: const TextStyle(
                      color: Color(0xFF5C5264),
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: _royalPurple.withValues(alpha: 0.65),
                      ),
                      Text(
                        _formatDate(notification.createdAt),
                        style: TextStyle(
                          color: _royalPurple.withValues(alpha: 0.76),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (!notification.isRead)
                        TextButton.icon(
                          onPressed: isProcessing
                              ? null
                              : () => _markAsRead(notification),
                          icon: isProcessing
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.done_rounded, size: 17),
                          label: const Text('Mark as read'),
                          style: TextButton.styleFrom(
                            foregroundColor: _royalPurple,
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      TextButton.icon(
                        onPressed: isProcessing
                            ? null
                            : () => _deleteNotification(notification),
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 17),
                        label: const Text('Delete'),
                        style: TextButton.styleFrom(
                          foregroundColor: _deleteRed,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool hasNoNotifications) {
    final title = hasNoNotifications
        ? 'No notifications yet'
        : 'Nothing in this category';
    final message = hasNoNotifications
        ? 'Booking requests and updates will appear here when they arrive.'
        : 'Try another filter to see more notifications.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _royalPurple.withValues(alpha: 0.12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: _lightPurple,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 38,
              color: _royalPurple,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _darkPurple,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF756C7D),
              height: 1.45,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: _royalPurple),
          SizedBox(height: 16),
          Text(
            'Loading notifications...',
            style: TextStyle(
              color: _royalPurple,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 430),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _deleteRed.withValues(alpha: 0.2)),
            boxShadow: [
              BoxShadow(
                color: _darkPurple.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 70,
                height: 70,
                decoration: BoxDecoration(
                  color: _deleteRed.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cloud_off_rounded,
                  color: _deleteRed,
                  size: 35,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Unable to load notifications',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _darkPurple,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'Check your connection and try again.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF756C7D)),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _retryStream,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
                style: FilledButton.styleFrom(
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

class _WeddingDecoration extends StatelessWidget {
  const _WeddingDecoration();

  static const _gold = Color(0xFFE7C46A);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 178,
      height: 78,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 18,
            top: 6,
            child: Transform.rotate(
              angle: -0.5,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.92),
                    width: 3,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 48,
            top: 6,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.82),
                    width: 3,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 3,
            top: 4,
            child: Icon(
              Icons.local_florist_rounded,
              size: 27,
              color: Colors.white.withValues(alpha: 0.86),
            ),
          ),
          Positioned(
            right: 29,
            bottom: 1,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 18,
              color: _gold.withValues(alpha: 0.94),
            ),
          ),
          Positioned(
            left: 0,
            bottom: 0,
            child: Icon(
              Icons.favorite_rounded,
              size: 17,
              color: Colors.white.withValues(alpha: 0.52),
            ),
          ),
        ],
      ),
    );
  }
}
