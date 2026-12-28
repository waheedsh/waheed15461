import 'dart:async';

import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../models/hall_model.dart';
import '../../services/favorite_service.dart';
import '../../services/hall_service.dart';
import '../../utils/hall_image_resolver.dart';
import '../../widgets/hall_image.dart';
import 'hall_details_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _richPurple = Color(0xFF542080);
  static const Color _luxuryGold = Color(0xFFE7C46A);
  static const Color _softLavender = Color(0xFFF7F1FC);

  final TextEditingController _searchController = TextEditingController();

  final HallService _hallService = HallService();
  final FavoriteService _favoriteService = FavoriteService();

  static const int _hallPageSize = 20;

  final List<HallModel> _loadedHalls = [];
  late Future<List<HallModel>> _searchResultsFuture;
  HallPage? _lastHallPage;
  bool _isLoadingMore = false;
  bool _isInitialLoading = true;
  bool _hasMoreHalls = true;
  String? _loadError;

  String _searchQuery = '';

  String _selectedCity = '';

  int? _minPrice;
  int? _maxPrice;
  int? _minCapacity;
  double? _minRating;

  int _activeFilterCount = 0;
  final Set<String> _favoriteIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _searchResultsFuture = Future.value(const <HallModel>[]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadMoreHalls();
    });
    _loadFavorites();
  }

  Future<void> _loadMoreHalls() async {
    if (_isLoadingMore || !_hasMoreHalls) return;

    setState(() {
      _isLoadingMore = true;
      _loadError = null;
    });

    try {
      final page = await _hallService
          .getActiveHallsPage(
            after: _lastHallPage,
            limit: _hallPageSize,
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;

      setState(() {
        _loadedHalls.addAll(page.halls);
        _lastHallPage = page;
        _hasMoreHalls = page.hasMore;
        _isLoadingMore = false;
        _isInitialLoading = false;
        _loadError = null;
        _searchResultsFuture = _getSearchResults();
      });
    } catch (error) {
      if (!mounted) return;
      debugPrint('Failed to load a Search Halls page: $error');
      setState(() {
        _isLoadingMore = false;
        _isInitialLoading = false;
        _loadError =
            'Check your connection or Firebase access, then try again.';
      });
    }
  }

  Future<void> _loadFavorites() async {
    try {
      final favorites = await _favoriteService.getFavorites();
      if (!mounted) return;
      setState(() {
        _favoriteIds
          ..clear()
          ..addAll(
            favorites
                .map((item) => (item['hallId'] ?? '').toString())
                .where((id) => id.isNotEmpty),
          );
      });
    } catch (_) {
      // Loading search results does not depend on favorites.
    }
  }

  // ============================================================
  // OPEN HALL DETAILS
  // ============================================================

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

  Future<void> _toggleFavorite(HallModel hall) async {
    try {
      final isFavorite = await _favoriteService.toggleFavorite(
        hallId: hall.id,
        hallName: hall.name,
        imageUrl: resolveHallImage(hall.name, imageUrl: hall.imageUrl),
        location: hall.location,
        city: hall.city,
        price: hall.price,
        capacity: hall.capacity,
        rating: hall.rating,
      );
      if (!mounted) return;
      setState(() {
        if (isFavorite) {
          _favoriteIds.add(hall.id);
        } else {
          _favoriteIds.remove(hall.id);
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  // ============================================================
  // FORMAT PRICE
  // ============================================================

  String _formatPrice(int price) {
    return 'Rs. ${_formatNumber(price)}';
  }

  String _formatNumber(int number) {
    final value = number.toString();
    final buffer = StringBuffer();

    for (int i = 0; i < value.length; i++) {
      if (i > 0 && (value.length - i) % 3 == 0) {
        buffer.write(',');
      }

      buffer.write(value[i]);
    }

    return buffer.toString();
  }

  // ============================================================
  // UPDATE FILTER COUNT
  // ============================================================

  void _updateFilterCount() {
    int count = 0;

    if (_selectedCity.isNotEmpty) {
      count++;
    }

    if (_minPrice != null) {
      count++;
    }

    if (_maxPrice != null) {
      count++;
    }

    if (_minCapacity != null) {
      count++;
    }

    if (_minRating != null) {
      count++;
    }
    setState(() {
      _activeFilterCount = count;
    });
  }

  // ============================================================
  // CLEAR SEARCH
  // ============================================================

  void _clearSearch() {
    _searchController.clear();

    setState(() {
      _searchQuery = '';
      _searchResultsFuture = _getSearchResults();
    });
  }

  // ============================================================
  // RESET FILTERS
  // ============================================================

  void _resetFilters() {
    setState(() {
      _selectedCity = '';
      _minPrice = null;
      _maxPrice = null;
      _minCapacity = null;
      _minRating = null;
      _activeFilterCount = 0;
      _searchResultsFuture = _getSearchResults();
    });
  }

  // ============================================================
  // OPEN FILTER SHEET
  // ============================================================

  Future<void> _openFilterSheet() async {
    String tempCity = _selectedCity;
    int? tempMinPrice = _minPrice;
    int? tempMaxPrice = _maxPrice;
    int? tempMinCapacity = _minCapacity;
    double? tempMinRating = _minRating;

    final minPriceController = TextEditingController(
      text: tempMinPrice?.toString() ?? '',
    );

    final maxPriceController = TextEditingController(
      text: tempMaxPrice?.toString() ?? '',
    );

    final capacityController = TextEditingController(
      text: tempMinCapacity?.toString() ?? '',
    );

    final cities = await _getCities();

    if (!mounted) {
      minPriceController.dispose();
      maxPriceController.dispose();
      capacityController.dispose();
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: SafeArea(
                child: Column(
                  children: [
                    // ==================================================
                    // HEADER
                    // ==================================================

                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        20,
                        18,
                        12,
                        12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: _richPurple.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              color: _richPurple,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Filter Halls',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              Navigator.pop(sheetContext);
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Divider(
                      color: Colors.grey.shade200,
                    ),

                    // ==================================================
                    // FILTER CONTENT
                    // ==================================================

                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          20,
                          12,
                          20,
                          20,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ==========================================
                            // CITY
                            // ==========================================

                            _buildFilterTitle(
                              icon: Icons.location_city_rounded,
                              title: 'Location',
                            ),

                            const SizedBox(height: 10),

                            DropdownButtonFormField<String>(
                              initialValue: tempCity.isEmpty ? null : tempCity,
                              decoration: InputDecoration(
                                hintText: 'Select location',
                                prefixIcon: const Icon(
                                  Icons.location_on_outlined,
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade50,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                              ),
                              items: [
                                const DropdownMenuItem<String>(
                                  value: '',
                                  child: Text('All Cities'),
                                ),
                                ...cities.map(
                                  (city) {
                                    return DropdownMenuItem<String>(
                                      value: city,
                                      child: Text(city),
                                    );
                                  },
                                ),
                              ],
                              onChanged: (value) {
                                setSheetState(() {
                                  tempCity = value ?? '';
                                });
                              },
                            ),

                            const SizedBox(height: 26),

                            // ==========================================
                            // PRICE
                            // ==========================================

                            _buildFilterTitle(
                              icon: Icons.payments_outlined,
                              title: 'Price Range',
                            ),

                            const SizedBox(height: 10),

                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: minPriceController,
                                    keyboardType: TextInputType.number,
                                    decoration: _inputDecoration(
                                      'Minimum Price',
                                      Icons.arrow_downward_rounded,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextField(
                                    controller: maxPriceController,
                                    keyboardType: TextInputType.number,
                                    decoration: _inputDecoration(
                                      'Maximum Price',
                                      Icons.arrow_upward_rounded,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 8),

                            Text(
                              'Example: 500000',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),

                            const SizedBox(height: 26),

                            // ==========================================
                            // CAPACITY
                            // ==========================================

                            _buildFilterTitle(
                              icon: Icons.groups_outlined,
                              title: 'Minimum Capacity',
                            ),

                            const SizedBox(height: 10),

                            TextField(
                              controller: capacityController,
                              keyboardType: TextInputType.number,
                              decoration: _inputDecoration(
                                'Minimum Guests',
                                Icons.groups_outlined,
                              ),
                            ),

                            const SizedBox(height: 26),

                            // ==========================================
                            // RATING
                            // ==========================================

                            _buildFilterTitle(
                              icon: Icons.star_rounded,
                              title: 'Minimum Rating',
                            ),

                            const SizedBox(height: 10),

                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                _ratingChoice(
                                  label: 'Any',
                                  value: null,
                                  selected: tempMinRating == null,
                                  onTap: () {
                                    setSheetState(() {
                                      tempMinRating = null;
                                    });
                                  },
                                ),
                                _ratingChoice(
                                  label: '3+',
                                  value: 3,
                                  selected: tempMinRating == 3,
                                  onTap: () {
                                    setSheetState(() {
                                      tempMinRating = 3;
                                    });
                                  },
                                ),
                                _ratingChoice(
                                  label: '4+',
                                  value: 4,
                                  selected: tempMinRating == 4,
                                  onTap: () {
                                    setSheetState(() {
                                      tempMinRating = 4;
                                    });
                                  },
                                ),
                                _ratingChoice(
                                  label: '4.5+',
                                  value: 4.5,
                                  selected: tempMinRating == 4.5,
                                  onTap: () {
                                    setSheetState(() {
                                      tempMinRating = 4.5;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ==================================================
                    // BOTTOM BUTTONS
                    // ==================================================

                    Container(
                      padding: const EdgeInsets.fromLTRB(
                        20,
                        12,
                        20,
                        16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: 0.06,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, -4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                setSheetState(() {
                                  tempCity = '';
                                  tempMinPrice = null;
                                  tempMaxPrice = null;
                                  tempMinCapacity = null;
                                  tempMinRating = null;

                                  minPriceController.clear();
                                  maxPriceController.clear();
                                  capacityController.clear();
                                });
                              },
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(
                                  0,
                                  52,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    14,
                                  ),
                                ),
                              ),
                              child: const Text(
                                'Reset',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () {
                                final minPrice = int.tryParse(
                                  minPriceController.text.trim(),
                                );

                                final maxPrice = int.tryParse(
                                  maxPriceController.text.trim(),
                                );

                                final capacity = int.tryParse(
                                  capacityController.text.trim(),
                                );

                                if (minPrice != null &&
                                    maxPrice != null &&
                                    minPrice > maxPrice) {
                                  ScaffoldMessenger.of(
                                    context,
                                  ).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Minimum price cannot be greater than maximum price.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                tempMinPrice = minPrice;
                                tempMaxPrice = maxPrice;
                                tempMinCapacity = capacity;

                                Navigator.pop(
                                  sheetContext,
                                );

                                if (!mounted) {
                                  return;
                                }

                                setState(() {
                                  _selectedCity = tempCity;
                                  _minPrice = tempMinPrice;
                                  _maxPrice = tempMaxPrice;
                                  _minCapacity = tempMinCapacity;
                                  _minRating = tempMinRating;
                                  _searchResultsFuture = _getSearchResults();
                                });

                                _updateFilterCount();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _richPurple,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(
                                  0,
                                  52,
                                ),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    14,
                                  ),
                                ),
                              ),
                              child: const Text(
                                'Apply Filters',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    minPriceController.dispose();
    maxPriceController.dispose();
    capacityController.dispose();
  }

  // ============================================================
  // GET CITIES
  // ============================================================

  Future<List<String>> _getCities() async {
    final halls = await _hallService.getActiveHalls();

    final cities = halls
        .map(
          (hall) => hall.city.trim(),
        )
        .where(
          (city) => city.isNotEmpty,
        )
        .toSet()
        .toList();

    cities.sort();

    return cities;
  }

  // ============================================================
  // FILTER TITLE
  // ============================================================

  Widget _buildFilterTitle({
    required IconData icon,
    required String title,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: _richPurple,
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // INPUT DECORATION
  // ============================================================

  InputDecoration _inputDecoration(
    String hint,
    IconData icon,
  ) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: _richPurple),
      filled: true,
      fillColor: Colors.grey.shade50,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Colors.grey.shade200,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Colors.grey.shade200,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: _richPurple,
          width: 1.5,
        ),
      ),
    );
  }

  // ============================================================
  // RATING CHOICE
  // ============================================================

  Widget _ratingChoice({
    required String label,
    required double? value,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 11,
        ),
        decoration: BoxDecoration(
          color: selected ? _richPurple : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _luxuryGold : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (value != null) ...[
              const Icon(
                Icons.star_rounded,
                size: 18,
                color: Colors.amber,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.black87,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // SEARCH RESULTS
  // ============================================================

  Future<List<HallModel>> _getSearchResults() async {
    final searchText = _searchQuery.trim().toLowerCase();
    final cityText = _selectedCity.trim().toLowerCase();
    var filtered = _loadedHalls.where((hall) {
      final name = hall.name.trim().toLowerCase();
      final location = hall.location.trim().toLowerCase();
      final city = hall.city.trim().toLowerCase();
      final matchesSearch = searchText.isEmpty ||
          name.contains(searchText) ||
          location.contains(searchText) ||
          city.contains(searchText);
      final matchesCity = cityText.isEmpty || city.contains(cityText);
      final matchesMinPrice = _minPrice == null || hall.price >= _minPrice!;
      final matchesMaxPrice = _maxPrice == null || hall.price <= _maxPrice!;
      final matchesCapacity =
          _minCapacity == null || hall.capacity >= _minCapacity!;
      final matchesRating = _minRating == null || hall.rating >= _minRating!;

      return matchesSearch &&
          matchesCity &&
          matchesMinPrice &&
          matchesMaxPrice &&
          matchesCapacity &&
          matchesRating;
    }).toList();

    filtered.sort((a, b) => b.rating.compareTo(a.rating));
    return filtered;
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _softLavender,
      body: Column(
        children: [
          Container(
            color: _deepPurple,
            child: SafeArea(
              bottom: false,
              child: _buildPremiumHeader(),
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSearchControls(),
                    if (_activeFilterCount > 0) ...[
                      const SizedBox(height: 12),
                      _buildActiveFilters(),
                    ],
                    const SizedBox(height: 16),
                    Expanded(child: _buildSearchResults()),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 430;

        return SizedBox(
          height: compact ? 78 : 90,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/images/banners/login_wedding_bg.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.center,
                cacheWidth: 1200,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      _deepPurple,
                      Color(0xF22D084B),
                      Color(0xB3542080),
                    ],
                    stops: [0, 0.53, 1],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 22),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back to dashboard',
                      onPressed: () {
                        final navigator = Navigator.of(context);
                        if (navigator.canPop()) navigator.pop();
                      },
                      color: Colors.white,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 4),
                    const Flexible(
                      child: Text(
                        'Search Halls',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _buildBranding(compact: compact),
                  ],
                ),
              ),
              const Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: SizedBox(
                  height: 2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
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
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBranding({required bool compact}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact) ...[
          SizedBox(
            width: 42,
            height: 28,
            child: Stack(
              children: [
                Positioned(
                  left: 1,
                  top: 2,
                  child: _buildWeddingRing(),
                ),
                Positioned(
                  left: 16,
                  top: 2,
                  child: _buildWeddingRing(),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
        ],
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SMART WEDDING',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
              ),
            ),
            if (!compact)
              const Text(
                'Wedding Hall Management',
                style: TextStyle(color: Colors.white70, fontSize: 9),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildWeddingRing() {
    return Container(
      width: 23,
      height: 23,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _luxuryGold, width: 2.5),
      ),
    );
  }

  Widget _buildSearchControls() {
    final searchField = TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search_rounded, color: _richPurple),
        hintText: 'Search by hall name or city',
        suffixIcon: _searchQuery.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: _clearSearch,
                icon: const Icon(Icons.close_rounded),
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFDCC9EA)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: Color(0xFFDCC9EA)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: _richPurple, width: 1.6),
        ),
      ),
      onChanged: (value) {
        setState(() {
          _searchQuery = value.trim();
          _searchResultsFuture = _getSearchResults();
        });
      },
    );

    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: _deepPurple.withValues(alpha: 0.09),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: searchField,
          ),
        ),
        const SizedBox(width: 10),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: _richPurple,
              borderRadius: BorderRadius.circular(17),
              child: InkWell(
                onTap: _openFilterSheet,
                borderRadius: BorderRadius.circular(17),
                child: Container(
                  width: 56,
                  height: 58,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_richPurple, _deepPurple],
                    ),
                    border: Border.all(
                      color: _luxuryGold.withValues(alpha: 0.8),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _deepPurple.withValues(alpha: 0.17),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
              ),
            ),
            if (_activeFilterCount > 0)
              Positioned(
                top: -6,
                right: -6,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: _luxuryGold,
                  child: Text(
                    '$_activeFilterCount',
                    style: const TextStyle(
                      color: _deepPurple,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildActiveFilters() {
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          if (_selectedCity.isNotEmpty)
            _buildActiveFilterChip('City: $_selectedCity'),
          if (_minPrice != null)
            _buildActiveFilterChip('Min: ${_formatPrice(_minPrice!)}'),
          if (_maxPrice != null)
            _buildActiveFilterChip('Max: ${_formatPrice(_maxPrice!)}'),
          if (_minCapacity != null)
            _buildActiveFilterChip('${_minCapacity!}+ Guests'),
          if (_minRating != null)
            _buildActiveFilterChip('${_minRating!}+ Rating'),
          TextButton(
            onPressed: _resetFilters,
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    return FutureBuilder<List<HallModel>>(
      future: _searchResultsFuture,
      builder: (context, snapshot) {
        if ((_isInitialLoading || _isLoadingMore) && _loadedHalls.isEmpty) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }
        if (snapshot.hasError) {
          return _buildErrorState();
        }
        final halls = snapshot.data ?? <HallModel>[];

        if (halls.isEmpty && _loadError != null) {
          return _buildPageLoadError();
        }

        final hasFooter = _hasMoreHalls || _isLoadingMore || _loadError != null;
        if (halls.isEmpty) {
          return Column(
            children: [
              Expanded(child: _buildEmptyState()),
              if (hasFooter) _buildPageFooter(),
            ],
          );
        }

        return Column(
          children: [
            _buildResultsHeader(halls.length),
            Expanded(
              child: ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemCount: halls.length + (hasFooter ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (index == halls.length) return _buildPageFooter();
                  return _buildHallCard(halls[index]);
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildResultsHeader(int hallCount) {
    final compact = MediaQuery.sizeOf(context).width < 380;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _richPurple.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.apartment_rounded,
              color: _richPurple,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Available Wedding Halls',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _deepPurple,
                fontSize: compact ? 16 : 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFEFE4F7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _luxuryGold.withValues(alpha: 0.7)),
            ),
            child: Text(
              _hasMoreHalls
                  ? compact
                      ? '$hallCount+'
                      : '$hallCount+ loaded'
                  : '$hallCount Found',
              style: const TextStyle(
                color: _deepPurple,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageFooter() {
    if (_loadError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Column(
          children: [
            Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loadMoreHalls,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    if (_isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    if (_hasMoreHalls) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: _loadMoreHalls,
            icon: const Icon(Icons.expand_more_rounded),
            label: const Text('Load More Halls'),
          ),
        ),
      );
    }

    return const SizedBox(height: 12);
  }

  Widget _buildPageLoadError() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, color: AppColors.primary, size: 52),
          const SizedBox(height: 14),
          const Text(
            'Unable to load wedding halls.',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 8),
          Text(
            _loadError ?? 'Please check your connection and try again.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _loadMoreHalls,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ACTIVE FILTER CHIP
  // ============================================================

  Widget _buildActiveFilterChip(
    String label,
  ) {
    return Container(
      margin: const EdgeInsets.only(
        right: 8,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFEFE4F7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.6)),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: TextStyle(
          color: _richPurple,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ============================================================
  // HALL CARD
  // ============================================================

  Widget _buildHallCard(HallModel hall) {
    final hallName =
        hall.name.trim().isEmpty ? 'Wedding Hall' : hall.name.trim();
    final location = [hall.location.trim(), hall.city.trim()]
        .where((part) => part.isNotEmpty)
        .join(' • ');

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 650;
        final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
        final imageWidth = compact ? constraints.maxWidth - 20 : 230.0;
        final imageHeight = compact ? 174.0 : 142.0;
        final image = ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: SizedBox(
            width: compact ? double.infinity : 230,
            height: compact ? 174 : 142,
            child: Stack(
              fit: StackFit.expand,
              children: [
                HallImage(
                  imageUrl: resolveHallImage(
                    hall.name,
                    imageUrl: hall.imageUrl,
                  ),
                  cacheWidth: (imageWidth * devicePixelRatio).round(),
                  cacheHeight: (imageHeight * devicePixelRatio).round(),
                ),
                Positioned(
                  top: 7,
                  right: 7,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.94),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: _favoriteIds.contains(hall.id)
                          ? 'Remove favorite'
                          : 'Add favorite',
                      onPressed: () => _toggleFavorite(hall),
                      icon: Icon(
                        _favoriteIds.contains(hall.id)
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: _favoriteIds.contains(hall.id)
                            ? Colors.redAccent
                            : AppColors.primary,
                        size: 20,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        final detailContent = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hallName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: _richPurple,
              ),
            ),
            const SizedBox(height: 7),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_rounded,
                    size: 16, color: _richPurple),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    location.isEmpty ? 'Location not provided' : location,
                    maxLines: compact ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _buildHallInfoPill(
                  Icons.groups_rounded,
                  '${hall.capacity} Guests',
                ),
                _buildHallInfoPill(
                  Icons.star_rounded,
                  hall.rating > 0 ? hall.rating.toStringAsFixed(1) : 'New',
                  iconColor: _luxuryGold,
                ),
              ],
            ),
          ],
        );

        final action = ElevatedButton.icon(
          onPressed: () => _openHallDetails(hall),
          icon: const Icon(
            Icons.arrow_forward_rounded,
            color: _luxuryGold,
            size: 16,
          ),
          label: const Text('View Details'),
          style: ElevatedButton.styleFrom(
            backgroundColor: _richPurple,
            foregroundColor: Colors.white,
            elevation: 2,
            side: const BorderSide(color: _luxuryGold),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        );

        final price = Column(
          crossAxisAlignment:
              compact ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(
              _formatPrice(hall.price),
              maxLines: 1,
              style: TextStyle(
                color: _richPurple,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Starting Price',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 11,
              ),
            ),
          ],
        );

        return Card(
          margin: EdgeInsets.zero,
          color: Colors.white,
          elevation: 3,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: _luxuryGold.withValues(alpha: 0.72)),
          ),
          child: InkWell(
            onTap: () => _openHallDetails(hall),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        image,
                        const SizedBox(height: 12),
                        detailContent,
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: price),
                            action,
                          ],
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        image,
                        const SizedBox(width: 16),
                        Expanded(child: detailContent),
                        const SizedBox(width: 14),
                        SizedBox(
                          width: 170,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              price,
                              const SizedBox(height: 8),
                              action,
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHallInfoPill(
    IconData icon,
    String label, {
    Color? iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: _richPurple.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 15,
            color: iconColor ?? _richPurple,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // EMPTY STATE
  // ============================================================

  Widget _buildEmptyState() {
    final hasFilters = _activeFilterCount > 0;

    return Center(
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
              hasFilters
                  ? Icons.filter_alt_off_rounded
                  : Icons.search_off_rounded,
              size: 42,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(
            height: 20,
          ),
          Text(
            hasFilters ? 'No Matching Halls' : 'No Halls Found',
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(
            height: 8,
          ),
          Text(
            hasFilters
                ? 'Try changing or clearing your filters.'
                : _searchQuery.isEmpty
                    ? 'No wedding halls are available yet.'
                    : 'No hall matches "$_searchQuery".',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(
            height: 18,
          ),
          if (hasFilters)
            OutlinedButton.icon(
              onPressed: _resetFilters,
              icon: const Icon(
                Icons.refresh_rounded,
              ),
              label: const Text(
                'Clear Filters',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(
                  color: AppColors.primary,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                ),
              ),
            )
          else if (_searchQuery.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _clearSearch,
              icon: const Icon(
                Icons.clear_rounded,
              ),
              label: const Text(
                'Clear Search',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(
                  color: AppColors.primary,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // ERROR STATE
  // ============================================================

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 55,
              color: Colors.red.shade400,
            ),
            const SizedBox(
              height: 16,
            ),
            const Text(
              'Something went wrong',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(
              height: 8,
            ),
            Text(
              'Unable to load halls right now.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(
              height: 16,
            ),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _searchResultsFuture = _getSearchResults();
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
