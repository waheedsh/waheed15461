import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../models/hall_model.dart';
import '../../services/favorite_service.dart';
import '../../services/hall_service.dart';
import '../../services/notification_service.dart';
import '../../utils/hall_image_resolver.dart';
import '../../widgets/hall_image.dart';
import 'favorites_screen.dart';
import 'hall_details_screen.dart';
import 'my_bookings_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';
import '../chat_inbox_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HallService _hallService = HallService();
  final FavoriteService _favoriteService = FavoriteService();
  final NotificationService _notificationService = NotificationService();

  List<HallModel> _halls = [];

  final Set<String> _favoriteIds = {};
  final Set<String> _favoriteLoadingIds = {};

  bool _isLoading = true;
  String? _errorMessage;
  int _selectedIndex = 0;

  static const Color _background = Color(0xFFF8F5FA);
  static const Color _darkPurple = Color(0xFF302044);
  static const Color _purple = Color(0xFF7041B5);
  static const Color _lightPurple = Color(0xFFF1EAF8);
  static const Color _gold = Color(0xFFFFDFA0);

  @override
  void initState() {
    super.initState();
    _loadHalls();
  }

  // ============================================================
  // LOAD HALLS
  // ============================================================

  Future<void> _loadHalls() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final halls = await _hallService
          .getActiveHalls()
          .timeout(const Duration(seconds: 20));

      if (!mounted) return;

      setState(() {
        _halls = halls;
        _isLoading = false;
      });

      await _loadFavoriteIds();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = e is TimeoutException
            ? 'Loading wedding halls timed out. Please check your connection and try again.'
            : e.toString();
      });
    }
  }

  Future<void> _loadFavoriteIds() async {
    try {
      final favorites = await _favoriteService.getFavorites();

      final ids = favorites
          .map((item) => (item['hallId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();

      if (!mounted) return;

      setState(() {
        _favoriteIds
          ..clear()
          ..addAll(ids);
      });
    } catch (_) {
      // Favorites should not stop the dashboard.
    }
  }

  // ============================================================
  // FAVORITES
  // ============================================================

  Future<void> _toggleFavorite(HallModel hall) async {
    final hallId = hall.id;

    if (hallId.trim().isEmpty || _favoriteLoadingIds.contains(hallId)) {
      return;
    }

    setState(() {
      _favoriteLoadingIds.add(hallId);
    });

    try {
      final isFavorite = await _favoriteService.toggleFavorite(
        hallId: hall.id,
        hallName: hall.name,
        imageUrl: resolveHallImage(
          hall.name,
          imageUrl: hall.imageUrl,
        ),
        location: hall.location,
        city: hall.city,
        price: hall.price,
        capacity: hall.capacity,
        rating: hall.rating,
      );

      if (!mounted) return;

      setState(() {
        if (isFavorite) {
          _favoriteIds.add(hallId);
        } else {
          _favoriteIds.remove(hallId);
        }
      });

      _showMessage(
        isFavorite
            ? '${hall.name} added to favorites.'
            : '${hall.name} removed from favorites.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _favoriteLoadingIds.remove(hallId);
        });
      }
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.redAccent : AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  String _formatPrice(int price) {
    return 'Rs. ${price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match.group(1)},',
        )}';
  }

  // ============================================================
  // NAVIGATION
  // ============================================================

  void _openSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SearchScreen()),
    ).then((_) {
      if (mounted) setState(() => _selectedIndex = 0);
    });
  }

  Future<void> _openFavorites() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const FavoritesScreen(),
      ),
    );

    if (!mounted) return;
    await _loadFavoriteIds();
    setState(() => _selectedIndex = 0);
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NotificationsScreen(),
      ),
    );

    if (!mounted) return;
    setState(() => _selectedIndex = 0);
  }

  void _openBookings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MyBookingsScreen()),
    ).then((_) {
      if (mounted) setState(() => _selectedIndex = 0);
    });
  }

  void _openChats() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const ChatInboxScreen(isOwner: false),
      ),
    ).then((_) {
      if (mounted) setState(() => _selectedIndex = 0);
    });
  }

  void _openProfile() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    ).then((_) {
      if (mounted) setState(() => _selectedIndex = 0);
    });
  }

  void _openHallDetails(HallModel hall) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HallDetailsScreen(
          hallId: hall.id,
          hallName: hall.name,
          imageUrl: resolveHallImage(
            hall.name,
            imageUrl: hall.imageUrl,
          ),
          location: '${hall.location}, ${hall.city}',
          price: _formatPrice(hall.price),
          capacity: hall.capacity.toString(),
          rating: hall.rating.toStringAsFixed(1),
        ),
      ),
    );
  }

  void _onNavigationChanged(int index) {
    setState(() => _selectedIndex = index);

    switch (index) {
      case 0:
        break;
      case 1:
        _openSearch();
        break;
      case 2:
        _openBookings();
        break;
      case 3:
        _openFavorites();
        break;
      case 4:
        _openNotifications();
        break;
      case 5:
        _openProfile();
        break;
      case 6:
        _openChats();
        break;
    }
  }

  int get _compactSelectedIndex {
    if (_selectedIndex == 6) return 4;
    if (_selectedIndex == 5) return 3;
    if (_selectedIndex >= 3) return 0;
    return _selectedIndex;
  }

  void _onCompactNavigationChanged(int index) {
    const destinations = [0, 1, 2, 5, 6];
    _onNavigationChanged(destinations[index]);
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _sectionTitle(
    String title, {
    String? subtitle,
    Widget? action,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _gold,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF28202F),
                      letterSpacing: -0.5,
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 7),
                Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (action != null) action,
      ],
    );
  }

  // ============================================================
  // NOTIFICATION BUTTON
  // ============================================================

  Widget _buildNotificationButton({bool light = false}) {
    return StreamBuilder<int>(
      stream: _notificationService.unreadCountStream(),
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color:
                  light ? Colors.white.withValues(alpha: 0.16) : Colors.white,
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: _openNotifications,
                tooltip: 'Notifications',
                icon: Icon(
                  Icons.notifications_none_rounded,
                  color: light ? Colors.white : _darkPurple,
                  size: 25,
                ),
              ),
            ),
            if (count > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(
                    minWidth: 19,
                    minHeight: 19,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: light ? _darkPurple : Colors.white,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // ============================================================
  // LUXURY WEDDING HEADER
  // ============================================================

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 490),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF35164F).withValues(alpha: 0.28),
            blurRadius: 35,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: [
            // Wedding background image
            Positioned.fill(
              child: Image.asset(
                'assets/images/banners/login_wedding_bg.jpg',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFF281044),
                          Color(0xFF6034A0),
                          Color(0xFF9364D5),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  );
                },
              ),
            ),

            // Purple overlay
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF210D35).withValues(alpha: 0.76),
                      const Color(0xFF43205F).withValues(alpha: 0.60),
                      const Color(0xFF7041B5).withValues(alpha: 0.40),
                    ],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
              ),
            ),

            // Decorative gold circle
            Positioned(
              right: -65,
              top: -85,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _gold.withValues(alpha: 0.17),
                    width: 32,
                  ),
                ),
              ),
            ),

            // Decorative glow
            Positioned(
              right: 110,
              bottom: -100,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _gold.withValues(alpha: 0.09),
                ),
              ),
            ),

            // Header content
            Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(19),
                          border: Border.all(
                            color: _gold.withValues(alpha: 0.42),
                          ),
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color: _gold,
                          size: 29,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SMART WEDDING HALL',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              'A beautiful beginning to forever',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _buildNotificationButton(light: true),
                    ],
                  ),

                  const SizedBox(height: 55),

                  // Gold label
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: _gold.withValues(alpha: 0.65),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          color: _gold,
                          size: 17,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'YOUR DREAM WEDDING STARTS HERE',
                          style: TextStyle(
                            color: Color(0xFFFFE5AD),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 19),

                  const Text(
                    'Celebrate Love.\nCreate Memories.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      height: 1.12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.1,
                    ),
                  ),

                  const SizedBox(height: 13),

                  Text(
                    'Discover extraordinary wedding venues and\n'
                    'make your special day truly unforgettable.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),

                  const SizedBox(height: 25),

                  // Search bar
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(19),
                    child: InkWell(
                      onTap: _openSearch,
                      borderRadius: BorderRadius.circular(19),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(
                          children: [
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.search_rounded,
                              color: _purple,
                              size: 27,
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Text(
                                'Find your dream wedding venue...',
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Container(
                              width: 47,
                              height: 47,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF6034A0),
                                    Color(0xFF9364D5),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.tune_rounded,
                                color: Colors.white,
                                size: 23,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  Wrap(
                    spacing: 10,
                    runSpacing: 9,
                    children: [
                      _headerInfo(
                        Icons.verified_rounded,
                        'Verified Venues',
                      ),
                      _headerInfo(
                        Icons.diamond_rounded,
                        'Premium Experience',
                      ),
                      _headerInfo(
                        Icons.favorite_rounded,
                        'Made for Memories',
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

  Widget _headerInfo(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.23),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: _gold,
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // QUICK ACTIONS
  // ============================================================

  Widget _buildQuickActions() {
    final actions = [
      (
        'Find a Hall',
        Icons.search_rounded,
        _openSearch,
        const Color(0xFF7041B5),
        'Explore venues',
      ),
      (
        'My Bookings',
        Icons.event_available_rounded,
        _openBookings,
        const Color(0xFFB47A36),
        'Track your events',
      ),
      (
        'Saved Halls',
        Icons.favorite_rounded,
        _openFavorites,
        const Color(0xFFCA5D83),
        'Your shortlist',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;

        return Row(
          children: List.generate(actions.length, (index) {
            final item = actions[index];

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: index == 2 ? 0 : 12,
                ),
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: item.$3,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: 112,
                      ),
                      padding: EdgeInsets.symmetric(
                        vertical: 17,
                        horizontal: compact ? 5 : 15,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFEDE5F4),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _darkPurple.withValues(alpha: .035),
                            blurRadius: 15,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 43,
                            height: 43,
                            decoration: BoxDecoration(
                              color: item.$4.withValues(alpha: .11),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              item.$2,
                              color: item.$4,
                              size: 23,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF30263B),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.$5,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  // ============================================================
  // EVENT CATEGORIES
  // ============================================================

  Widget _buildCategories() {
    final categories = [
      (
        'Wedding',
        'https://images.unsplash.com/photo-1519741497674-611481863552?w=700',
        Icons.favorite_rounded,
        const Color(0xFFB34E78),
      ),
      (
        'Mehndi',
        'https://images.unsplash.com/photo-1511285560929-80b456fea0bc?w=700',
        Icons.spa_rounded,
        const Color(0xFFB78A35),
      ),
      (
        'Barat',
        'https://images.unsplash.com/photo-1464366400600-7168b8af9bc3?w=700',
        Icons.auto_awesome_rounded,
        const Color(0xFF7041B5),
      ),
      (
        'Walima',
        'https://images.unsplash.com/photo-1511795409834-ef04bbd61622?w=700',
        Icons.local_dining_rounded,
        const Color(0xFF4D8A83),
      ),
      (
        'Birthday',
        'https://images.unsplash.com/photo-1530103862676-de8c9debad1d?w=700',
        Icons.cake_rounded,
        const Color(0xFFCE7650),
      ),
      (
        'Corporate',
        'https://images.unsplash.com/photo-1497366754035-f200968a6e72?w=700',
        Icons.business_center_rounded,
        const Color(0xFF5575A7),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Show all six cards without horizontal clipping.
        final int columns = constraints.maxWidth >= 1100
            ? 6
            : constraints.maxWidth >= 700
                ? 3
                : 2;
        const double spacing = 12;
        final double cardWidth =
            (constraints.maxWidth - (spacing * (columns - 1))) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: categories.map((item) {
            return SizedBox(
              width: cardWidth,
              height: 132,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _openSearch,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        item.$2,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            color: item.$4.withValues(alpha: .13),
                            alignment: Alignment.center,
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: item.$4,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  item.$4.withValues(alpha: .30),
                                  item.$4.withValues(alpha: .12),
                                ],
                              ),
                            ),
                            child: Icon(
                              item.$3,
                              color: item.$4,
                              size: 38,
                            ),
                          );
                        },
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: .02),
                              Colors.black.withValues(alpha: .72),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 11,
                        child: Text(
                          item.$1,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(color: Colors.black54, blurRadius: 5),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  // ============================================================
  // HALL IMAGE
  // ============================================================

  Widget _buildHallImage(HallModel hall) {
    return SizedBox(
      width: double.infinity,
      height: 190,
      child: HallImage(
        imageUrl: resolveHallImage(
          hall.name,
          imageUrl: hall.imageUrl,
        ),
      ),
    );
  }

  // ============================================================
  // FAVORITE BUTTON
  // ============================================================

  Widget _buildFavoriteButton(HallModel hall) {
    final isFavorite = _favoriteIds.contains(hall.id);
    final isLoading = _favoriteLoadingIds.contains(hall.id);

    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: isLoading ? null : () => _toggleFavorite(hall),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : Icon(
                    isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: isFavorite ? Colors.redAccent : _purple,
                    size: 22,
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
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openHallDetails(hall),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFECE7F1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  _buildHallImage(hall),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _buildFavoriteButton(hall),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFFB800),
                            size: 18,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            hall.rating > 0
                                ? hall.rating.toStringAsFixed(1)
                                : 'New',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hall.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF29232F),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: Colors.grey.shade600,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            hall.city.isNotEmpty ? hall.city : hall.location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(
                          Icons.people_alt_outlined,
                          color: Colors.grey.shade600,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${hall.capacity} guests',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatPrice(hall.price),
                            style: const TextStyle(
                              color: _purple,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: _lightPurple,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'View Details',
                                style: TextStyle(
                                  color: _purple,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 14,
                                color: _purple,
                              ),
                            ],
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
      ),
    );
  }

  // ============================================================
  // HALL LIST
  // ============================================================

  Widget _buildHallList() {
    if (_isLoading) {
      return const SizedBox(
        height: 260,
        child: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_errorMessage != null) {
      return _buildEmptyState(
        icon: Icons.cloud_off_rounded,
        title: 'Unable to load wedding halls',
        subtitle: _errorMessage ??
            'Please check your internet connection and try again.',
        buttonText: 'Try Again',
        onPressed: _loadHalls,
      );
    }

    if (_halls.isEmpty) {
      return _buildEmptyState(
        icon: Icons.home_work_outlined,
        title: 'No wedding halls available',
        subtitle: 'Wedding halls added by hall owners will appear here.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        int columns = 1;

        // Responsive hall cards:
        // Desktop: 3 columns, tablet: 2 columns, mobile: 1 column.
        if (width >= 900) {
          columns = 3;
        } else if (width >= 620) {
          columns = 2;
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _halls.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 18,
            mainAxisSpacing: 18,
            mainAxisExtent: 390,
          ),
          itemBuilder: (context, index) {
            return _buildHallCard(_halls[index]);
          },
        );
      },
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    String? buttonText,
    VoidCallback? onPressed,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFECE7F1),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 75,
            height: 75,
            decoration: const BoxDecoration(
              color: _lightPurple,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: _purple,
              size: 37,
            ),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 13,
            ),
          ),
          if (buttonText != null && onPressed != null) ...[
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(buttonText),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWhyChooseUs() {
    final features = [
      (
        Icons.verified_rounded,
        'Verified Venues',
        'Explore trusted wedding halls and beautiful venues.'
      ),
      (
        Icons.event_available_rounded,
        'Easy Booking',
        'Find your venue and manage bookings in one place.'
      ),
      (
        Icons.favorite_rounded,
        'Special Memories',
        'Make every celebration truly unforgettable.'
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2B103F), Color(0xFF63318A), Color(0xFF8653B8)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
              color: _darkPurple.withValues(alpha: .15),
              blurRadius: 22,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('WHY CHOOSE US',
              style: TextStyle(
                  color: _gold,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2)),
          const SizedBox(height: 9),
          const Text('Making Your Special Day Extraordinary',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 20),
          LayoutBuilder(builder: (context, constraints) {
            final compact = constraints.maxWidth < 650;
            final cards = features
                .map((feature) => Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: .18)),
                      ),
                      child: Row(children: [
                        Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                                color: _gold.withValues(alpha: .16),
                                borderRadius: BorderRadius.circular(14)),
                            child: Icon(feature.$1, color: _gold, size: 25)),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(feature.$2,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13)),
                              const SizedBox(height: 5),
                              Text(feature.$3,
                                  style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10,
                                      height: 1.4)),
                            ])),
                      ]),
                    ))
                .toList();
            if (compact) {
              return Column(
                children: cards
                    .map(
                      (card) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: card,
                      ),
                    )
                    .toList(),
              );
            }

            return Row(children: [
              for (int i = 0; i < cards.length; i++)
                Expanded(
                    child: Padding(
                        padding: EdgeInsets.only(
                            right: i == cards.length - 1 ? 0 : 12),
                        child: cards[i]))
            ]);
          }),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
      decoration: BoxDecoration(
          color: const Color(0xFF2B103F),
          borderRadius: BorderRadius.circular(17)),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 10,
        children: const [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.favorite_rounded, color: Color(0xFFFFDFA0), size: 18),
            SizedBox(width: 9),
            Text('Smart Wedding Hall',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 12))
          ]),
          Text('© 2026 Smart Wedding Hall. All rights reserved.',
              style: TextStyle(color: Colors.white70, fontSize: 10)),
        ],
      ),
    );
  }

  // ============================================================
  // DASHBOARD CONTENT
  // ============================================================

  Widget _buildDashboardContent() {
    return RefreshIndicator(
      onRefresh: _loadHalls,
      color: _purple,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(26, 26, 26, 34),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 1450,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 32),
                _sectionTitle(
                  'Quick Actions',
                  subtitle: 'Everything you need in one place',
                ),
                const SizedBox(height: 16),
                _buildQuickActions(),
                const SizedBox(height: 34),
                _sectionTitle(
                  'Explore by Event',
                  subtitle: 'Find the perfect venue for every celebration',
                ),
                const SizedBox(height: 16),
                _buildCategories(),
                const SizedBox(height: 34),
                _sectionTitle(
                  'Popular Wedding Halls',
                  subtitle: 'Find a beautiful hall for your special day',
                  action: TextButton(
                    onPressed: _openSearch,
                    child: const Text(
                      'View All',
                      style: TextStyle(
                        color: _purple,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 17),
                _buildHallList(),
                const SizedBox(height: 28),
                _buildWhyChooseUs(),
                const SizedBox(height: 22),
                _buildFooter(),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // DESKTOP SIDEBAR
  // Custom Material + InkWell instead of ListTile
  // ============================================================

  Widget _buildDesktopSidebar() {
    final items = [
      ('Home', Icons.home_outlined, Icons.home_rounded),
      ('Search', Icons.search_outlined, Icons.search_rounded),
      (
        'My Bookings',
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded
      ),
      ('Favorites', Icons.favorite_border_rounded, Icons.favorite_rounded),
      (
        'Notifications',
        Icons.notifications_none_rounded,
        Icons.notifications_rounded
      ),
      ('Profile', Icons.person_outline_rounded, Icons.person_rounded),
      ('Chats', Icons.chat_bubble_outline_rounded, Icons.chat_rounded),
    ];

    return Container(
      width: 270,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B103F), Color(0xFF4A1D64), Color(0xFF2B103F)],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 28, 16, 25),
              child: Row(
                children: [
                  Container(
                    width: 53,
                    height: 53,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFF0D2), Color(0xFFE9D7FF)],
                      ),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Icon(Icons.favorite_rounded,
                        color: Color(0xFF7041B5), size: 28),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'SMART WEDDING',
                      maxLines: 2,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: Colors.white.withValues(alpha: .18)),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final selected = _selectedIndex == index;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: selected
                          ? const Color(0xFFFFDFA0).withValues(alpha: .18)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _onNavigationChanged(index),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 15),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: selected
                                ? Border.all(
                                    color: const Color(0xFFFFDFA0)
                                        .withValues(alpha: .75),
                                    width: 1.2)
                                : null,
                          ),
                          child: Row(
                            children: [
                              Icon(selected ? item.$3 : item.$2,
                                  color: selected
                                      ? const Color(0xFFFFDFA0)
                                      : Colors.white70,
                                  size: 23),
                              const SizedBox(width: 15),
                              Expanded(
                                child: Text(
                                  item.$1,
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : Colors.white70,
                                    fontSize: 14,
                                    fontWeight: selected
                                        ? FontWeight.w900
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (selected)
                                const Icon(Icons.circle,
                                    size: 7, color: Color(0xFFFFDFA0)),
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
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7041B5), Color(0xFF4A1D64)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border:
                      Border.all(color: Colors.white.withValues(alpha: .13)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.favorite_rounded,
                        color: Color(0xFFFFDFA0), size: 25),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Make your special day memorable!',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800),
                      ),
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

  // ============================================================
  // TABLET NAVIGATION
  // ============================================================

  Widget _buildTabletNavigation() {
    return NavigationRail(
      selectedIndex: _compactSelectedIndex,
      onDestinationSelected: _onCompactNavigationChanged,
      labelType: NavigationRailLabelType.all,
      backgroundColor: Colors.white,
      indicatorColor: _lightPurple,
      selectedIconTheme: const IconThemeData(
        color: _purple,
      ),
      selectedLabelTextStyle: const TextStyle(
        color: _purple,
        fontWeight: FontWeight.bold,
      ),
      destinations: const [
        NavigationRailDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: Text('Home'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.search_outlined),
          selectedIcon: Icon(Icons.search_rounded),
          label: Text('Search'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month_rounded),
          label: Text('Bookings'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: Text('Profile'),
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
  // MOBILE NAVIGATION
  // ============================================================

  Widget _buildMobileNavigation() {
    return NavigationBar(
      selectedIndex: _compactSelectedIndex,
      onDestinationSelected: _onCompactNavigationChanged,
      backgroundColor: Colors.white,
      indicatorColor: _lightPurple,
      elevation: 8,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.search_outlined),
          selectedIcon: Icon(Icons.search_rounded),
          label: 'Search',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_month_outlined),
          selectedIcon: Icon(Icons.calendar_month_rounded),
          label: 'Bookings',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profile',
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
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1100;
        final isTablet =
            constraints.maxWidth >= 700 && constraints.maxWidth < 1100;

        if (isDesktop) {
          return Scaffold(
            backgroundColor: _background,
            body: Row(
              children: [
                _buildDesktopSidebar(),
                Expanded(
                  child: _buildDashboardContent(),
                ),
              ],
            ),
          );
        }

        if (isTablet) {
          return Scaffold(
            backgroundColor: _background,
            body: Row(
              children: [
                _buildTabletNavigation(),
                const VerticalDivider(width: 1),
                Expanded(
                  child: _buildDashboardContent(),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: _background,
          body: _buildDashboardContent(),
          bottomNavigationBar: _buildMobileNavigation(),
        );
      },
    );
  }
}
