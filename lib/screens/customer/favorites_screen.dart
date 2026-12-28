import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../models/hall_model.dart';
import '../../services/favorite_service.dart';
import '../../services/hall_service.dart';
import '../../utils/hall_image_resolver.dart';
import 'hall_details_screen.dart';
import 'search_screen.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _richPurple = Color(0xFF542080);
  static const Color _luxuryGold = Color(0xFFE7C46A);
  static const Color _softLavender = Color(0xFFF8F6FA);

  final FavoriteService _favoriteService = FavoriteService();
  final HallService _hallService = HallService();
  final Set<String> _removingHallIds = {};
  final Set<String> _openingHallIds = {};

  bool _isLoading = true;
  String? _loadError;
  List<Map<String, dynamic>> _favorites = [];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    if (!mounted) return;

    setState(() {
      _loadError = null;
      _isLoading = _favorites.isEmpty;
    });

    try {
      final savedFavorites = await _favoriteService.getFavorites();
      final seenHallIds = <String>{};
      final favorites = savedFavorites.where((favorite) {
        final hallId = _hallId(favorite);
        return hallId.isNotEmpty && seenHallIds.add(hallId);
      }).toList();
      final visibleFavorites = await Future.wait(
        favorites.map((favorite) async {
          final hall = await _hallService.getHallById(_hallId(favorite));
          return hall == null || hall.isDeleted ? null : favorite;
        }),
      );

      if (!mounted) return;
      setState(() {
        _favorites =
            visibleFavorites.whereType<Map<String, dynamic>>().toList();
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String _hallId(Map<String, dynamic> favorite) {
    return (favorite['hallId'] ?? favorite['id'] ?? '').toString().trim();
  }

  Future<void> _removeFavorite(String hallId) async {
    if (hallId.isEmpty || _removingHallIds.contains(hallId)) return;

    final index =
        _favorites.indexWhere((favorite) => _hallId(favorite) == hallId);
    if (index < 0) return;
    final removedFavorite = _favorites[index];

    setState(() {
      _removingHallIds.add(hallId);
      _favorites.removeAt(index);
    });

    try {
      await _favoriteService.removeFavorite(hallId);
      if (!mounted) return;
      _showMessage('Hall removed from favorites.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        if (!_favorites.any((favorite) => _hallId(favorite) == hallId)) {
          _favorites.insert(index.clamp(0, _favorites.length), removedFavorite);
        }
      });
      _showMessage(
        error.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _removingHallIds.remove(hallId));
      }
    }
  }

  Future<void> _openHallDetails(Map<String, dynamic> favorite) async {
    final hallId = _hallId(favorite);
    if (hallId.isEmpty || _openingHallIds.contains(hallId)) return;

    setState(() => _openingHallIds.add(hallId));
    try {
      final HallModel? hall = await _hallService.getHallById(hallId);
      if (!mounted) return;
      if (hall == null) {
        _showMessage('This hall is no longer available.', isError: true);
        return;
      }

      final imageUrl = resolveHallImage(hall.name, imageUrl: hall.imageUrl);
      final location = [hall.location.trim(), hall.city.trim()]
          .where((part) => part.isNotEmpty)
          .join(', ');

      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => HallDetailsScreen(
            hallId: hall.id,
            hallName: hall.name,
            imageUrl: imageUrl,
            location: location,
            price: _formatPrice(hall.price),
            capacity: hall.capacity.toString(),
            rating: hall.rating.toStringAsFixed(1),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        error.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _openingHallIds.remove(hallId));
      }
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.error : _richPurple,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
  }

  int _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.replaceAll(',', '')) ?? 0;
    return 0;
  }

  double _readDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  String _formatPrice(int price) {
    if (price <= 0) return 'Price unavailable';
    final digits = price.toString();
    final formatted = digits.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    );
    return 'Rs. $formatted';
  }

  Widget _imagePlaceholder() {
    return Container(
      color: const Color(0xFFEDE5F3),
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.apartment_rounded,
            color: _richPurple,
            size: 42,
          ),
          SizedBox(height: 7),
          Text(
            'Image unavailable',
            style: TextStyle(
              color: _deepPurple,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHallImage(String imageUrl) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const height = 150.0;
        final pixelRatio = MediaQuery.devicePixelRatioOf(context);
        final cacheWidth = (constraints.maxWidth * pixelRatio).round();
        final cacheHeight = (height * pixelRatio).round();
        final source = imageUrl.trim();

        if (source.isEmpty) {
          return SizedBox(
            width: double.infinity,
            height: height,
            child: _imagePlaceholder(),
          );
        }

        if (source.startsWith('assets/')) {
          return Image.asset(
            source,
            width: double.infinity,
            height: height,
            fit: BoxFit.cover,
            cacheWidth: cacheWidth,
            cacheHeight: cacheHeight,
            errorBuilder: (_, __, ___) => _imagePlaceholder(),
          );
        }

        return Image.network(
          source,
          width: double.infinity,
          height: height,
          fit: BoxFit.cover,
          cacheWidth: cacheWidth,
          cacheHeight: cacheHeight,
          errorBuilder: (_, __, ___) => _imagePlaceholder(),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return Stack(
              fit: StackFit.expand,
              children: [
                _imagePlaceholder(),
                const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _richPurple,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSavedHallsBanner() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 440;
        return Container(
          height: compact ? 148 : 158,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _luxuryGold.withValues(alpha: 0.6)),
            gradient: const LinearGradient(
              colors: [_deepPurple, _richPurple],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.15),
                blurRadius: 18,
                offset: const Offset(0, 7),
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
                width: constraints.maxWidth * 0.52,
                child: Image.asset(
                  'assets/images/banners/login_wedding_bg.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  cacheWidth: 850,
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
                      Color(0x502D084B),
                    ],
                    stops: [0, 0.67, 1],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 15 : 24),
                child: Row(
                  children: [
                    Container(
                      width: compact ? 54 : 64,
                      height: compact ? 54 : 64,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _luxuryGold.withValues(alpha: 0.7),
                        ),
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: Colors.white,
                        size: 31,
                      ),
                    ),
                    SizedBox(width: compact ? 12 : 18),
                    Container(
                      height: 72,
                      width: 1.5,
                      color: _luxuryGold.withValues(alpha: 0.85),
                    ),
                    SizedBox(width: compact ? 12 : 20),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Saved Halls',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: compact ? 20 : 26,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Your favorite wedding venues in one place.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontSize: compact ? 12 : 14,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${_favorites.length} '
                            '${_favorites.length == 1 ? 'hall' : 'halls'} saved',
                            style: const TextStyle(
                              color: _luxuryGold,
                              fontSize: 12,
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

  Widget _buildFavoriteCard(Map<String, dynamic> favorite) {
    final hallId = _hallId(favorite);
    final rawHallName = (favorite['hallName'] ?? '').toString().trim();
    final hallName =
        rawHallName.isEmpty ? 'Venue name unavailable' : rawHallName;
    final imageUrl = resolveHallImage(
      hallName,
      imageUrl: (favorite['imageUrl'] ?? '').toString(),
    );
    final location = (favorite['location'] ?? '').toString().trim();
    final city = (favorite['city'] ?? '').toString().trim();
    final address =
        [location, city].where((part) => part.isNotEmpty).join(', ');
    final price = _readInt(favorite['price']);
    final capacity = _readInt(favorite['capacity']);
    final rating = _readDouble(favorite['rating']);
    final isRemoving = _removingHallIds.contains(hallId);
    final isOpening = _openingHallIds.contains(hallId);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.78)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.075),
            blurRadius: 17,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _buildHallImage(imageUrl),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 3,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: isRemoving ? null : () => _removeFavorite(hallId),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: isRemoving
                            ? const SizedBox(
                                width: 23,
                                height: 23,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _richPurple,
                                ),
                              )
                            : const Icon(
                                Icons.favorite_rounded,
                                color: Color(0xFFE83E58),
                                size: 23,
                              ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: _luxuryGold.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: _luxuryGold,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          rating > 0
                              ? rating.toStringAsFixed(1)
                              : 'No ratings yet',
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
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hallName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _deepPurple,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: _richPurple,
                        size: 18,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          address.isEmpty ? 'Address unavailable' : address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textMedium,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _infoChip(
                          icon: Icons.groups_rounded,
                          text: capacity > 0
                              ? '$capacity Guests'
                              : 'Capacity unavailable',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _infoChip(
                          icon: Icons.payments_rounded,
                          text: _formatPrice(price),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: hallId.isEmpty || isOpening
                          ? null
                          : () => _openHallDetails(favorite),
                      icon: isOpening
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.visibility_outlined, size: 18),
                      label: Text(
                        isOpening ? 'Loading Hall...' : 'View Hall Details',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _richPurple,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor:
                            _richPurple.withValues(alpha: 0.65),
                        elevation: 2,
                        side: const BorderSide(color: _luxuryGold),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip({required IconData icon, required String text}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF2EAF8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: _richPurple, size: 17),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _deepPurple,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                color: _richPurple.withValues(alpha: 0.09),
                shape: BoxShape.circle,
                border: Border.all(color: _luxuryGold.withValues(alpha: 0.65)),
              ),
              child: const Icon(
                Icons.favorite_border_rounded,
                color: _richPurple,
                size: 58,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'No Favorite Halls Yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _deepPurple,
                fontSize: 23,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 9),
            const Text(
              'Save your favorite wedding venues to find them easily.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textMedium,
                fontSize: 14,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const SearchScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.search_rounded),
              label: const Text('Explore Halls'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _richPurple,
                foregroundColor: Colors.white,
                side: const BorderSide(color: _luxuryGold),
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              color: _richPurple,
              size: 50,
            ),
            const SizedBox(height: 14),
            const Text(
              'Unable to load favorites',
              style: TextStyle(
                color: _deepPurple,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              _loadError ?? 'Please try again.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMedium),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadFavorites,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _richPurple,
                side: const BorderSide(color: _richPurple),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    return RefreshIndicator(
      color: _richPurple,
      onRefresh: _loadFavorites,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
            sliver: SliverToBoxAdapter(child: _buildSavedHallsBanner()),
          ),
          if (_loadError != null && _favorites.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
              sliver: SliverToBoxAdapter(
                child: Material(
                  color: const Color(0xFFFFF2F1),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: Colors.red.shade700),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            _loadError!,
                            style: TextStyle(color: Colors.red.shade800),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Retry',
                          onPressed: _loadFavorites,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_isLoading && _favorites.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: CircularProgressIndicator(color: _richPurple),
              ),
            )
          else if (_loadError != null && _favorites.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildLoadError(),
            )
          else if (_favorites.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.crossAxisExtent >= 700 ? 2 : 1;
                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: columns == 2 ? 390 : 405,
                      crossAxisSpacing: 18,
                      mainAxisSpacing: 18,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildFavoriteCard(_favorites[index]),
                      childCount: _favorites.length,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _softLavender,
      appBar: AppBar(
        title: const Text(
          'My Favorites',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        flexibleSpace: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_deepPurple, _richPurple],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
            const Positioned.fill(
              child: CustomPaint(painter: _GoldHeaderCurvePainter()),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: Container(
            height: 2,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0x00E7C46A),
                  _luxuryGold,
                  Color(0x00E7C46A),
                ],
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: _buildBranding(
              compact: MediaQuery.sizeOf(context).width < 430,
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildBranding({required bool compact}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact) ...[
          SizedBox(
            width: 37,
            height: 25,
            child: Stack(
              children: [
                _ring(left: 0),
                _ring(left: 14),
              ],
            ),
          ),
          const SizedBox(width: 6),
        ],
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SMART WEDDING',
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.35,
              ),
            ),
            if (!compact)
              const Text(
                'Wedding Hall Management',
                style: TextStyle(color: Colors.white70, fontSize: 8),
              ),
          ],
        ),
      ],
    );
  }

  Widget _ring({required double left}) {
    return Positioned(
      left: left,
      top: 2,
      child: Container(
        width: 21,
        height: 21,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: _luxuryGold, width: 2.2),
        ),
      ),
    );
  }
}

class _GoldHeaderCurvePainter extends CustomPainter {
  const _GoldHeaderCurvePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.43, 0)
      ..cubicTo(
        size.width * 0.53,
        size.height * 0.9,
        size.width * 0.58,
        size.height * 0.9,
        size.width * 0.72,
        size.height,
      );
    final paint = Paint()
      ..color = const Color(0xFFE7C46A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GoldHeaderCurvePainter oldDelegate) => false;
}
