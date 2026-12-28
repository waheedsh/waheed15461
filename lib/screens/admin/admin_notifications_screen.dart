import 'package:flutter/material.dart';

import '../../models/notification_model.dart';
import '../../services/notification_service.dart';

enum _AdminNotificationFilter { all, unread, read }

class AdminNotificationsScreen extends StatefulWidget {
  const AdminNotificationsScreen({super.key});

  @override
  State<AdminNotificationsScreen> createState() =>
      _AdminNotificationsScreenState();
}

class _AdminNotificationsScreenState extends State<AdminNotificationsScreen> {
  static const Color _darkPurple = Color(0xFF2D084B);
  static const Color _purple = Color(0xFF542080);
  static const Color _gold = Color(0xFFE7C46A);
  static const Color _starGold = Color(0xFFF5A623);
  static const Color _lightPurple = Color(0xFFF1E9FA);
  static const Color _background = Color(0xFFF8F6FA);
  static const Color _successGreen = Color(0xFF36A852);
  static const Color _errorRed = Color(0xFFE54848);

  final NotificationService _notificationService = NotificationService();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _processingIds = <String>{};

  late Stream<List<NotificationModel>> _notificationsStream;
  String _searchQuery = '';
  _AdminNotificationFilter _selectedFilter = _AdminNotificationFilter.all;
  bool _isMarkingAll = false;

  @override
  void initState() {
    super.initState();
    _notificationsStream = _notificationService.notificationsStream(
      admin: true,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshNotifications() async {
    try {
      await _notificationService.getNotifications(admin: true);
      if (!mounted) return;
      setState(() {
        _notificationsStream = _notificationService.notificationsStream(
          admin: true,
        );
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not refresh notifications: $error', isError: true);
    }
  }

  void _retryStream() {
    setState(() {
      _notificationsStream = _notificationService.notificationsStream(
        admin: true,
      );
    });
  }

  Future<void> _toggleReadStatus(NotificationModel notification) async {
    if (_processingIds.contains(notification.id)) return;
    setState(() => _processingIds.add(notification.id));
    try {
      if (notification.isRead) {
        await _notificationService.markAsUnread(
          notification.id,
          admin: true,
        );
      } else {
        await _notificationService.markAsRead(
          notification.id,
          admin: true,
        );
      }
      if (!mounted) return;
      _showMessage(
        notification.isRead
            ? 'Notification marked as unread.'
            : 'Notification marked as read.',
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not update notification: $error', isError: true);
    } finally {
      if (mounted) setState(() => _processingIds.remove(notification.id));
    }
  }

  Future<void> _markAllAsRead(int unreadCount) async {
    if (unreadCount == 0 || _isMarkingAll) return;
    setState(() => _isMarkingAll = true);
    try {
      await _notificationService.markAllAsRead(admin: true);
      if (!mounted) return;
      _showMessage('All notifications marked as read.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not update notifications: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isMarkingAll = false);
    }
  }

  Future<void> _deleteNotification(NotificationModel notification) async {
    if (_processingIds.contains(notification.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.delete_outline_rounded, color: _errorRed),
        title: const Text('Delete notification?'),
        content: Text(
          'Delete "${notification.title.isEmpty ? 'this notification' : notification.title}" permanently?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _errorRed),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _processingIds.add(notification.id));
    try {
      await _notificationService.deleteNotification(
        notification.id,
        admin: true,
      );
      if (!mounted) return;
      _showMessage('Notification deleted.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not delete notification: $error', isError: true);
    } finally {
      if (mounted) setState(() => _processingIds.remove(notification.id));
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? _errorRed : _darkPurple,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  List<NotificationModel> _visibleNotifications(
    List<NotificationModel> notifications,
  ) {
    return notifications.where((notification) {
      final matchesFilter = switch (_selectedFilter) {
        _AdminNotificationFilter.all => true,
        _AdminNotificationFilter.unread => !notification.isRead,
        _AdminNotificationFilter.read => notification.isRead,
      };
      final searchable = [
        notification.title,
        notification.message,
        notification.type,
      ].join(' ').toLowerCase();
      return matchesFilter && searchable.contains(_searchQuery);
    }).toList();
  }

  IconData _iconForType(String type) {
    switch (type.trim().toLowerCase()) {
      case 'booking':
      case 'booking_created':
      case 'booking_cancelled':
        return Icons.calendar_month_rounded;
      case 'user':
      case 'registration':
        return Icons.person_add_alt_1_rounded;
      case 'hall':
        return Icons.apartment_rounded;
      case 'review':
        return Icons.star_rounded;
      case 'payment':
        return Icons.payments_rounded;
      default:
        return Icons.notifications_active_rounded;
    }
  }

  String _typeLabel(String type) {
    if (type.trim().isEmpty) return 'General';
    return type
        .replaceAll('_', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  String _dateLabel(DateTime? value) {
    if (value == null) return 'Date unavailable';
    final date = value.toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  String _timeLabel(DateTime? value) {
    if (value == null) return 'Time unavailable';
    final date = value.toLocal();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _background,
      child: StreamBuilder<List<NotificationModel>>(
        stream: _notificationsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error.toString());
          }
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return _buildLoadingState();
          }

          final notifications = snapshot.data ?? const <NotificationModel>[];
          final unreadCount = notifications
              .where((notification) => !notification.isRead)
              .length;
          final readCount = notifications.length - unreadCount;
          final visible = _visibleNotifications(notifications);

          return RefreshIndicator(
            color: _purple,
            onRefresh: _refreshNotifications,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final contentWidth = constraints.maxWidth >= 1240
                    ? 1160.0
                    : constraints.maxWidth;
                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: contentWidth),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
                            child: _buildPageHeader(),
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: contentWidth),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                            child: _buildStatistics(
                              notifications.length,
                              unreadCount,
                              readCount,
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
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                            child: _buildSearch(),
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: contentWidth),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 15, 20, 8),
                            child: _buildControls(
                              notifications,
                              unreadCount,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (visible.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: contentWidth),
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: _buildEmptyState(
                                allNotificationsEmpty: notifications.isEmpty,
                                unreadCount: unreadCount,
                                searchActive: _searchQuery.isNotEmpty,
                                filter: _selectedFilter,
                              ),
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
                              return _notificationCard(visible[index]);
                            },
                            childCount: visible.length,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildPageHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Admin Notifications',
          style: TextStyle(
            color: _darkPurple,
            fontSize: 28,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'View and manage all system notifications.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 15),
        ),
      ],
    );
  }

  Widget _buildStatistics(int total, int unread, int read) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760
            ? 3
            : constraints.maxWidth >= 370
                ? 2
                : 1;
        final items = [
          _NotificationStat(
            title: 'Total Notifications',
            count: total,
            icon: Icons.notifications_none_rounded,
            color: _purple,
            fill: const Color(0xFFF1E4FA),
          ),
          _NotificationStat(
            title: 'Unread',
            count: unread,
            icon: Icons.mark_email_unread_rounded,
            color: const Color(0xFF9A6A00),
            fill: const Color(0xFFFFF5DF),
          ),
          _NotificationStat(
            title: 'Read',
            count: read,
            icon: Icons.visibility_outlined,
            color: _darkPurple,
            fill: const Color(0xFFF4EDFA),
          ),
        ];
        return GridView.builder(
          itemCount: items.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 92,
          ),
          itemBuilder: (context, index) => _statCard(items[index]),
        );
      },
    );
  }

  Widget _statCard(_NotificationStat stat) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: stat.fill,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: stat.color.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.78),
              shape: BoxShape.circle,
            ),
            child: Icon(stat.icon, color: stat.color, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${stat.count}',
                  style: TextStyle(
                    color: _darkPurple,
                    fontSize: 22,
                    height: 1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  stat.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: stat.color,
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

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onChanged: (value) => setState(() {
        _searchQuery = value.trim().toLowerCase();
      }),
      decoration: InputDecoration(
        hintText: 'Search notifications...',
        prefixIcon: const Icon(Icons.search_rounded, color: _purple),
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: Color(0xFFE5D3F2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: _purple, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildControls(
    List<NotificationModel> notifications,
    int unreadCount,
  ) {
    final readCount = notifications.length - unreadCount;
    final counts = {
      _AdminNotificationFilter.all: notifications.length,
      _AdminNotificationFilter.unread: unreadCount,
      _AdminNotificationFilter.read: readCount,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final tabs = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in _AdminNotificationFilter.values)
              _filterButton(filter, counts[filter]!),
          ],
        );
        final markAll = OutlinedButton.icon(
          onPressed: unreadCount == 0 || _isMarkingAll
              ? null
              : () => _markAllAsRead(unreadCount),
          icon: _isMarkingAll
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.done_all_rounded, size: 18),
          label: Text(_isMarkingAll ? 'Marking...' : 'Mark All Read'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _darkPurple,
            side: BorderSide(color: _purple.withValues(alpha: 0.65)),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          ),
        );

        if (constraints.maxWidth < 590) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              tabs,
              const SizedBox(height: 10),
              markAll,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: tabs),
            const SizedBox(width: 10),
            markAll,
          ],
        );
      },
    );
  }

  Widget _filterButton(_AdminNotificationFilter filter, int count) {
    final selected = filter == _selectedFilter;
    final (label, icon) = switch (filter) {
      _AdminNotificationFilter.all => ('All', Icons.notifications_none_rounded),
      _AdminNotificationFilter.unread => (
          'Unread',
          Icons.mark_email_unread_rounded,
        ),
      _AdminNotificationFilter.read => ('Read', Icons.visibility_outlined),
    };
    return Material(
      color: selected ? _purple : Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => setState(() => _selectedFilter = filter),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: selected
                ? const LinearGradient(
                    colors: [_purple, Color(0xFF762AA0)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            border: Border.all(
              color: selected ? _purple : const Color(0xFFE9DDF2),
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _purple.withValues(alpha: 0.18),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: selected ? Colors.white : _purple),
              const SizedBox(width: 7),
              Text(
                '$label ($count)',
                style: TextStyle(
                  color: selected ? Colors.white : _darkPurple,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notificationCard(NotificationModel notification) {
    final unread = !notification.isRead;
    final processing = _processingIds.contains(notification.id);
    final date = notification.createdAt;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: unread
              ? _purple.withValues(alpha: 0.16)
              : const Color(0xFFECE5F2),
        ),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.075),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 560;
                    final icon = Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: notification.type.toLowerCase() == 'review'
                            ? const Color(0xFFFFF4D8)
                            : _lightPurple,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _iconForType(notification.type),
                        color: notification.type.toLowerCase() == 'review'
                            ? _starGold
                            : _purple,
                        size: 26,
                      ),
                    );
                    final content = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                notification.title.isEmpty
                                    ? 'System Notification'
                                    : notification.title,
                                style: TextStyle(
                                  color: _darkPurple,
                                  fontSize: 17,
                                  fontWeight: unread
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                ),
                              ),
                            ),
                            if (unread) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 9,
                                height: 9,
                                margin: const EdgeInsets.only(top: 6),
                                decoration: const BoxDecoration(
                                  color: _purple,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          notification.message.isEmpty
                              ? 'No message available.'
                              : notification.message,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 11),
                        Wrap(
                          spacing: 8,
                          runSpacing: 7,
                          children: [
                            _metadataChip(
                              _iconForType(notification.type),
                              _typeLabel(notification.type),
                            ),
                            _metadataChip(
                              Icons.calendar_month_rounded,
                              _dateLabel(date),
                            ),
                            _metadataChip(
                              Icons.schedule_rounded,
                              _timeLabel(date),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Tooltip(
                              message:
                                  unread ? 'Mark as read' : 'Mark as unread',
                              child: Material(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(18),
                                child: InkWell(
                                  onTap: processing
                                      ? null
                                      : () => _toggleReadStatus(notification),
                                  mouseCursor: SystemMouseCursors.click,
                                  borderRadius: BorderRadius.circular(18),
                                  child: _statusBadge(
                                    unread ? 'Unread' : 'Read',
                                    unread: unread,
                                    processing: processing,
                                  ),
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: processing
                                  ? null
                                  : () => _deleteNotification(notification),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 17,
                              ),
                              label: const Text('Delete'),
                              style: TextButton.styleFrom(
                                foregroundColor: _errorRed,
                              ),
                            ),
                          ],
                        ),
                      ],
                    );

                    if (compact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              icon,
                              const SizedBox(width: 12),
                              Expanded(child: content),
                            ],
                          ),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        icon,
                        const SizedBox(width: 15),
                        Expanded(child: content),
                      ],
                    );
                  },
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 6,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: unread
                        ? [_purple, const Color(0xFFAF52C2)]
                        : [_lightPurple, const Color(0xFFD8C5E8)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metadataChip(IconData icon, String label) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 280),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _lightPurple,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: _darkPurple),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _darkPurple,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(
    String label, {
    required bool unread,
    bool processing = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: unread ? _lightPurple : const Color(0xFFEAF7ED),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unread ? _gold.withValues(alpha: 0.65) : _successGreen,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (processing)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: unread ? _purple : _successGreen,
              ),
            )
          else
            Icon(
              unread ? Icons.mark_email_unread_rounded : Icons.done_all_rounded,
              size: 15,
              color: unread ? _purple : _successGreen,
            ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: unread ? _purple : _successGreen,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required bool allNotificationsEmpty,
    required int unreadCount,
    required bool searchActive,
    required _AdminNotificationFilter filter,
  }) {
    final String title;
    final String message;
    if (allNotificationsEmpty) {
      title = 'No notifications yet';
      message = 'New system notifications will appear here.';
    } else if (searchActive) {
      title = 'No matching notifications';
      message = 'Try a different title, message or notification type.';
    } else if (filter == _AdminNotificationFilter.unread ||
        (filter == _AdminNotificationFilter.all && unreadCount == 0)) {
      title = 'No unread notifications';
      message = 'You are all caught up.';
    } else {
      title = 'No read notifications';
      message = 'Read notifications will appear here.';
    }
    return Container(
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
          Icon(
            Icons.notifications_off_outlined,
            size: 48,
            color: _purple.withValues(alpha: 0.75),
          ),
          const SizedBox(height: 13),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _darkPurple,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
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
          CircularProgressIndicator(color: _purple),
          SizedBox(height: 14),
          Text(
            'Loading notifications...',
            style: TextStyle(color: _darkPurple, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String error) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(25),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE9E2EF)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 46, color: _purple),
              const SizedBox(height: 13),
              const Text(
                'Unable to load notifications',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _darkPurple,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _retryStream,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationStat {
  const _NotificationStat({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
    required this.fill,
  });

  final String title;
  final int count;
  final IconData icon;
  final Color color;
  final Color fill;
}
