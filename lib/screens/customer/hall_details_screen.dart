import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../models/hall_model.dart';
import '../../models/hall_profile.dart';
import '../../services/booking_service.dart';
import '../../services/chat_service.dart';
import '../../services/favorite_service.dart';
import '../../services/hall_service.dart';
import '../../widgets/hall_image.dart';
import '../chat_screen.dart';
import 'booking_screen.dart';
import 'reviews_screen.dart';

class HallDetailsScreen extends StatefulWidget {
  final String hallId;
  final String hallName;
  final String imageUrl;
  final String location;
  final String price;
  final String capacity;
  final String rating;

  const HallDetailsScreen({
    super.key,
    required this.hallId,
    required this.hallName,
    required this.imageUrl,
    required this.location,
    required this.price,
    required this.capacity,
    required this.rating,
  });

  @override
  State<HallDetailsScreen> createState() => _HallDetailsScreenState();
}

class _HallDetailsScreenState extends State<HallDetailsScreen> {
  final FavoriteService _favoriteService = FavoriteService();
  final HallService _hallService = HallService();
  final BookingService _bookingService = BookingService();
  final ChatService _chatService = ChatService();

  HallModel? _hall;
  bool _isHallLoading = true;
  bool _isFavorite = false;
  bool _isFavoriteLoading = false;

  @override
  void initState() {
    super.initState();
    _loadHall();
    _loadFavoriteStatus();
  }

  Future<void> _loadHall() async {
    try {
      final hall = await _hallService.getHallById(widget.hallId);
      if (!mounted) return;
      setState(() {
        _hall = hall;
        _isHallLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isHallLoading = false);
      _showMessage('Could not load hall profile: $error', isError: true);
    }
  }

  HallProfile get _profile => _hall?.profile ?? const HallProfile();

  String get _hallName => _hall?.name ?? widget.hallName;

  String _sectionStatus(String section) =>
      _profile.verificationSections[section]?.status ?? 'not_submitted';

  bool _sectionVerified(String section) =>
      _sectionStatus(section) == 'verified';

  String _customerSectionStatus(String section) {
    final status = _sectionStatus(section);
    if (status == 'verified') return 'Verified';
    if (status == 'rejected') return 'Rejected';
    if (status == 'needs_correction') return 'Needs Correction';
    if (const {
      'owner_confirmed',
      'admin_verification_pending',
      'pending_reconfirmation',
    }.contains(status)) {
      return 'Pending Verification';
    }
    return 'Not Verified';
  }

  bool get _venueDetailsApproved => _sectionVerified('venueDetails');

  bool get _pricingApproved => _sectionVerified('pricing');

  bool get _servicesApproved => _sectionVerified('services');

  bool get _basicInfoApproved => _sectionVerified('basicInfo');

  bool get _galleryApproved => _sectionVerified('gallery');

  List<HallPackage> get _customerPackages =>
      _pricingApproved ? _profile.pricing.packages : const <HallPackage>[];

  List<String> get _customerEventTypes {
    if (!_servicesApproved) return const [];
    if (_isEdenMarquee) {
      return _profile.serviceCatalog
          .where((service) =>
              service.category == 'Wedding Events' &&
              service.enabled &&
              service.ownerConfirmed)
          .map((service) => service.name)
          .toList();
    }
    return _profile.eventTypes;
  }

  bool get _isEdenMarquee => HallModel.isEdenMarqueeRecord(
        name: _hallName,
        city: _hall?.city ?? _getCity(),
        location: _hall?.location ?? widget.location,
        plusCode: _profile.plusCode,
      );

  String get _displayLocation {
    if (!_basicInfoApproved) return 'Location pending verification';
    final profile = _profile;
    final parts = [
      profile.road,
      profile.landmark.isEmpty ? '' : 'near ${profile.landmark}',
      profile.area,
      _hall?.city ?? _getCity(),
      profile.province,
      profile.country,
    ].where((part) => part.trim().isNotEmpty).toList();
    return parts.isEmpty ? widget.location : parts.join(', ');
  }

  String get _effectiveImageUrl {
    if (!_galleryApproved) return '';
    final approvedPhotos = _profile.gallery
        .where((photo) => photo.ownerApproved && photo.url.trim().isNotEmpty)
        .toList();
    return approvedPhotos.isNotEmpty ? approvedPhotos.first.url : '';
  }

  Widget _buildHeroImage() {
    if (_isEdenMarquee && _effectiveImageUrl.isEmpty) {
      return Container(
        color: const Color(0xFF2D084B),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.apartment_rounded, color: AppColors.gold, size: 54),
            SizedBox(height: 10),
            Text(
              'Photos await Admin verification',
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      );
    }
    return HallImage(imageUrl: _effectiveImageUrl);
  }

  // ============================================================
  // LOAD FAVORITE STATUS
  // ============================================================

  Future<void> _loadFavoriteStatus() async {
    if (widget.hallId.trim().isEmpty) {
      return;
    }

    try {
      final result = await _favoriteService.isFavorite(
        widget.hallId,
      );

      if (!mounted) return;

      setState(() {
        _isFavorite = result;
      });
    } catch (_) {
      // Favorite status is optional.
    }
  }

  // ============================================================
  // TOGGLE FAVORITE
  // ============================================================

  Future<void> _toggleFavorite() async {
    if (_isFavoriteLoading) {
      return;
    }

    if (widget.hallId.trim().isEmpty) {
      _showMessage(
        'Invalid hall ID.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isFavoriteLoading = true;
    });

    try {
      final result = await _favoriteService.toggleFavorite(
        hallId: widget.hallId,
        hallName: _hallName,
        imageUrl: _effectiveImageUrl,
        location: _displayLocation,
        city: _getCity(),
        price: _hall?.price ?? _priceValue(),
        capacity: _hall?.capacity ?? _capacityValue(),
        rating: _hall?.rating ?? _ratingValue(),
      );

      if (!mounted) return;

      setState(() {
        _isFavorite = result;
      });

      _showMessage(
        result
            ? '$_hallName added to favorites.'
            : '$_hallName removed from favorites.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst(
              'Exception: ',
              '',
            ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isFavoriteLoading = false;
        });
      }
    }
  }

  // ============================================================
  // GET PRICE VALUE
  // ============================================================

  int _priceValue() {
    final cleaned = widget.price
        .replaceAll('Rs.', '')
        .replaceAll('Rs', '')
        .replaceAll(',', '')
        .trim();

    return int.tryParse(cleaned) ?? 0;
  }

  // ============================================================
  // GET CAPACITY VALUE
  // ============================================================

  int _capacityValue() {
    final cleaned = widget.capacity
        .replaceAll(',', '')
        .replaceAll('Guests', '')
        .replaceAll('Guest', '')
        .trim();

    return int.tryParse(cleaned) ?? 0;
  }

  // ============================================================
  // GET RATING VALUE
  // ============================================================

  double _ratingValue() {
    return double.tryParse(
          widget.rating.replaceAll('⭐', '').trim(),
        ) ??
        0.0;
  }

  // ============================================================
  // GET CITY
  // ============================================================

  String _getCity() {
    final hallCity = _hall?.city.trim() ?? '';
    if (hallCity.isNotEmpty) return hallCity;
    final parts = widget.location.split(',');

    if (parts.length > 1) {
      return parts.last.trim();
    }

    return widget.location.trim();
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : AppColors.primary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // ============================================================
  // OPEN BOOKING
  // ============================================================

  void _openBooking() {
    if (widget.hallId.trim().isEmpty) {
      _showMessage(
        'This hall does not have a valid ID.',
        isError: true,
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingScreen(
          hallId: widget.hallId,
          hallName: _hallName,
          hallPrice: _bookingPriceText,
          hallImageUrl: _effectiveImageUrl,
          hallLocation: _displayLocation,
          eventTypes: _customerEventTypes,
          packages: _customerPackages,
          minimumGuestCapacity: _isEdenMarquee && !_venueDetailsApproved
              ? null
              : _profile.minimumCapacity,
          maximumGuestCapacity: _isEdenMarquee && !_venueDetailsApproved
              ? null
              : _profile.maximumCapacity ??
                  (_isEdenMarquee ? null : _hall?.capacity),
          eventTypesVerified: _profile.servicesVerified,
        ),
      ),
    );
  }

  String get _bookingPriceText {
    final profile = _profile.pricing;
    if (!_pricingApproved) return '';
    if (profile.hallRental != null) return profile.hallRental.toString();
    if (profile.totalPackage != null) return profile.totalPackage.toString();
    if (_isEdenMarquee) return '';
    return (_hall?.price ?? _priceValue()).toString();
  }

  Future<void> _launchExternal(Uri uri) async {
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        _showMessage('Could not open this link.', isError: true);
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not open this link: $error', isError: true);
      }
    }
  }

  Future<void> _openChat() async {
    try {
      final bookings = await _bookingService.getMyBookings();
      final eligible = bookings
          .where((booking) =>
              booking.hallId == widget.hallId &&
              const {'approved', 'confirmed', 'completed'}
                  .contains(booking.status.toLowerCase()))
          .toList();
      if (eligible.isEmpty) {
        _showMessage(
          'Chat is available from an approved booking. Submit a booking request first.',
          isError: true,
        );
        return;
      }
      final booking = eligible.first;
      await _chatService.ensureCustomerChat(booking);
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: booking.id,
            hallName: booking.hallName,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage('Could not open the owner chat: $error', isError: true);
      }
    }
  }

  void _openReviews() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ReviewsScreen(hallId: widget.hallId, hallName: _hallName),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;

    final isDesktop = width >= 1000;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          _buildAppBar(),
          if (_isHallLoading)
            const SliverToBoxAdapter(child: LinearProgressIndicator()),
          SliverToBoxAdapter(
            child: isDesktop ? _buildDesktopContent() : _buildMobileContent(),
          ),
          const SliverToBoxAdapter(
            child: SizedBox(height: 100),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop ? null : _buildMobileBookButton(),
    );
  }

  // ============================================================
  // APP BAR
  // ============================================================

  Widget _buildAppBar() {
    return SliverAppBar(
      expandedHeight: 390,
      pinned: true,
      elevation: 0,
      backgroundColor: AppColors.primary,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(
              alpha: 0.28,
            ),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            onPressed: () {
              Navigator.pop(context);
            },
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
            ),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(
                alpha: 0.28,
              ),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              onPressed: _isFavoriteLoading ? null : _toggleFavorite,
              icon: _isFavoriteLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      _isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _isFavorite ? Colors.pinkAccent : Colors.white,
                    ),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            _buildHeroImage(),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(
                      alpha: 0.10,
                    ),
                    Colors.black.withValues(
                      alpha: 0.84,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 28,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold,
                      borderRadius: BorderRadius.circular(
                        20,
                      ),
                    ),
                    child: Text(
                      _profile.category.isEmpty
                          ? 'WEDDING & EVENT HALL'
                          : _profile.category.toUpperCase(),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _hallName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      height: 1.12,
                      letterSpacing: -0.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: Colors.white,
                        size: 17,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          _displayLocation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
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

  // ============================================================
  // MOBILE CONTENT
  // ============================================================

  Widget _buildMobileContent() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        20,
        20,
        20,
        35,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildQuickInfo(),
          const SizedBox(height: 25),
          _buildGallery(),
          const SizedBox(height: 25),
          _buildSectionTitle(
            'About This Hall',
            'Venue information supplied for this listing',
          ),
          const SizedBox(height: 12),
          _buildDescription(),
          const SizedBox(height: 25),
          _buildSectionTitle(
            'Services',
            _customerSectionStatus('services'),
          ),
          const SizedBox(height: 13),
          _buildFacilities(),
          const SizedBox(height: 25),
          _buildSectionTitle(
            'Venue Details',
            'Unknown details are shown as not verified',
          ),
          const SizedBox(height: 12),
          _buildVenueDetails(),
          const SizedBox(height: 25),
          _buildLocationCard(),
          const SizedBox(height: 25),
          _buildContactCard(),
          const SizedBox(height: 25),
          _buildReviewsCard(),
          const SizedBox(height: 25),
          _buildSectionTitle(
            'Availability',
            'Choose your perfect date',
          ),
          const SizedBox(height: 13),
          _buildAvailability(),
          const SizedBox(height: 25),
          _buildSectionTitle(
            'Pricing & Packages',
            _profile.pricing.hasPrices
                ? 'Prices set by hall management'
                : 'Public pricing is currently unavailable',
          ),
          const SizedBox(height: 13),
          _buildPriceCard(),
          const SizedBox(height: 15),
          _buildInfoNote(),
        ],
      ),
    );
  }

  // ============================================================
  // DESKTOP CONTENT
  // ============================================================

  Widget _buildDesktopContent() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 1100,
        ),
        child: Padding(
          padding: const EdgeInsets.all(35),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildQuickInfo(),
                    const SizedBox(height: 30),
                    _buildGallery(),
                    const SizedBox(height: 30),
                    _buildSectionTitle(
                      'About This Hall',
                      'Venue information supplied for this listing',
                    ),
                    const SizedBox(height: 12),
                    _buildDescription(),
                    const SizedBox(height: 28),
                    _buildSectionTitle(
                      'Services',
                      _customerSectionStatus('services'),
                    ),
                    const SizedBox(height: 13),
                    _buildFacilities(),
                    const SizedBox(height: 28),
                    _buildSectionTitle(
                      'Venue Details',
                      'Unknown details are shown as not verified',
                    ),
                    const SizedBox(height: 12),
                    _buildVenueDetails(),
                    const SizedBox(height: 20),
                    _buildLocationCard(),
                    const SizedBox(height: 20),
                    _buildContactCard(),
                    const SizedBox(height: 20),
                    _buildReviewsCard(),
                  ],
                ),
              ),
              const SizedBox(width: 35),
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    _buildAvailability(),
                    const SizedBox(height: 18),
                    _buildLocationCard(),
                    const SizedBox(height: 18),
                    _buildPriceCard(),
                    const SizedBox(height: 18),
                    _buildContactCard(),
                    const SizedBox(height: 18),
                    _buildReviewsCard(),
                    const SizedBox(height: 15),
                    _buildInfoNote(),
                    const SizedBox(height: 20),
                    _buildDesktopBookButton(),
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
  // QUICK INFORMATION
  // ============================================================

  Widget _buildQuickInfo() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.border.withValues(alpha: 0.75),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _infoItem(
              icon: Icons.star_rounded,
              value: _hall == null
                  ? widget.rating
                  : _hall!.reviewCount == 0
                      ? 'No reviews'
                      : _hall!.rating.toStringAsFixed(1),
              label: 'Rating',
              iconColor: AppColors.gold,
            ),
          ),
          _verticalDivider(),
          Expanded(
            child: _infoItem(
              icon: Icons.people_alt_rounded,
              value: !_venueDetailsApproved
                  ? _customerSectionStatus('venueDetails')
                  : _profile.maximumCapacity != null
                  ? '${_profile.maximumCapacity} guests'
                  : !_isEdenMarquee && (_hall?.capacity ?? 0) > 0
                      ? '${_hall!.capacity} guests'
                      : 'Not verified',
              label: 'Capacity',
              iconColor: AppColors.primary,
            ),
          ),
          _verticalDivider(),
          Expanded(
            child: _infoItem(
              icon: Icons.verified_rounded,
              value: _hall?.isVerified == true ? 'Verified' : 'Not verified',
              label: 'Venue',
              iconColor:
                  _hall?.isVerified == true ? Colors.green : Colors.orange,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // INFO ITEM
  // ============================================================

  Widget _infoItem({
    required IconData icon,
    required String value,
    required String label,
    required Color iconColor,
  }) {
    return Column(
      children: [
        Icon(
          icon,
          color: iconColor,
          size: 22,
        ),
        const SizedBox(height: 7),
        Text(
          value,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: AppColors.textLight,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // DIVIDER
  // ============================================================

  Widget _verticalDivider() {
    return Container(
      height: 55,
      width: 1,
      color: AppColors.border,
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(
    String title,
    String subtitle,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 21,
            letterSpacing: -0.35,
            fontWeight: FontWeight.w900,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 11,
            color: AppColors.textLight,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // DESCRIPTION
  // ============================================================

  Widget _buildDescription() {
    return Text(
      !_basicInfoApproved
          ? 'Hall description: ${_customerSectionStatus('basicInfo')}'
          : _hall?.description.trim().isNotEmpty == true
              ? _hall!.description
              : 'Venue description has not been provided by hall management.',
      style: TextStyle(
        fontSize: 14,
        height: 1.85,
        color: AppColors.textMedium,
      ),
    );
  }

  // ============================================================
  // FACILITIES
  // ============================================================

  IconData _serviceCategoryIcon(String category) {
    switch (category) {
      case 'Wedding Events':
        return Icons.celebration_outlined;
      case 'Decoration':
        return Icons.auto_awesome_outlined;
      case 'Catering':
        return Icons.restaurant_outlined;
      default:
        return Icons.meeting_room_outlined;
    }
  }

  Widget _buildEdenServiceCatalog() {
    final catalog =
        HallServiceItem.withEdenMarqueeDefaults(_profile.serviceCatalog);
    final enabledServices = catalog.where((service) => service.enabled);
    if (enabledServices.isEmpty) {
      return const Text('No services are currently enabled.');
    }

    return Column(
      children: [
        for (final category in HallServiceItem.categories)
          Builder(
            builder: (context) {
              final items = enabledServices
                  .where((service) => service.category == category)
                  .toList();
              if (items.isEmpty) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.035),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 19,
                          backgroundColor:
                              AppColors.primary.withValues(alpha: 0.08),
                          child: Icon(
                            _serviceCategoryIcon(category),
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            category,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          '${items.length} items',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textLight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (var index = 0; index < items.length; index++) ...[
                      if (index > 0)
                        Divider(
                          color: AppColors.border.withValues(alpha: 0.65),
                          height: 18,
                        ),
                      _buildServiceCatalogItem(items[index]),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildServiceCatalogItem(HallServiceItem service) {
    final isVerified =
        service.enabled && service.ownerConfirmed && _servicesApproved;
    final serviceStatus = !service.ownerConfirmed
        ? _customerSectionStatus('services') == 'Pending Verification'
            ? 'Pending Verification'
            : 'Not Verified'
        : _customerSectionStatus('services');
    final statusColor = isVerified
        ? Colors.green.shade700
        : serviceStatus == 'Rejected' || serviceStatus == 'Needs Correction'
            ? Colors.red.shade700
            : Colors.orange.shade800;
    final details = [
      if (service.description.trim().isNotEmpty) service.description.trim(),
      if (service.condition.trim().isNotEmpty) service.condition.trim(),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isVerified ? Icons.check_circle_outline : Icons.pending_outlined,
          size: 19,
          color: statusColor,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                service.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  details.join(' • '),
                  style: TextStyle(
                    color: AppColors.textMedium,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isVerified ? 'Verified' : serviceStatus,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFacilities() {
    if (_isEdenMarquee) return _buildEdenServiceCatalog();
    final facilities = _profile.services;
    if (facilities.isEmpty) {
      return const Text('No services have been listed yet.');
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: facilities.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.9,
      ),
      itemBuilder: (context, index) {
        final facility = facilities[index];

        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
          ),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(
              15,
            ),
            border: Border.all(
              color: AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                height: 34,
                width: 34,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(
                    alpha: 0.08,
                  ),
                  borderRadius: BorderRadius.circular(
                    10,
                  ),
                ),
                child: Icon(
                  Icons.celebration_rounded,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      facility,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMedium,
                      ),
                    ),
                    Text(
                      _servicesApproved
                          ? 'Verified'
                          : _customerSectionStatus('services'),
                      style: TextStyle(
                        color: _servicesApproved
                            ? Colors.green.shade700
                            : Colors.orange.shade800,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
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

  Widget _buildGallery() {
    final photos = _profile.gallery
        .where((photo) =>
            _galleryApproved &&
            photo.ownerApproved &&
            photo.url.trim().isNotEmpty)
        .toList();
    if (photos.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          _customerSectionStatus('gallery') == 'Pending Verification'
              ? 'Venue photographs are pending Admin verification.'
              : 'No Admin-verified venue photographs are available.',
          style: const TextStyle(height: 1.45),
        ),
      );
    }

    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photos.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final photo = photos[index];
          return SizedBox(
            width: 250,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    photo.url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppColors.primaryLight,
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Container(
                      width: double.infinity,
                      color: Colors.black54,
                      padding: const EdgeInsets.all(10),
                      child: Text(
                        photo.category,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildVenueDetails() {
    String verifiedValue(bool? value) => value == null
        ? 'Not verified'
        : value
            ? 'Yes'
            : 'No';
    final isEdenMarquee = _isEdenMarquee;
    final capacityMaximum = _profile.maximumCapacity ??
        (!_isEdenMarquee && (_hall?.capacity ?? 0) > 0
            ? _hall!.capacity
            : null);
    String venueValue(String value) =>
        _venueDetailsApproved ? value : _customerSectionStatus('venueDetails');
    final rows = <(String, String)>[
      (
        isEdenMarquee ? 'Minimum guest capacity' : 'Minimum guests',
        venueValue(_profile.minimumCapacity?.toString() ?? 'Not verified')
      ),
      (
        isEdenMarquee ? 'Maximum guest capacity' : 'Maximum guests',
        venueValue(capacityMaximum?.toString() ?? 'Not verified')
      ),
      (
        'Number of halls',
        venueValue(_profile.numberOfHalls?.toString() ?? 'Not verified')
      ),
      (
        isEdenMarquee ? 'Venue type' : 'Indoor / outdoor',
        venueValue(_profile.indoorOutdoor.trim().isEmpty
            ? 'Not verified'
            : _profile.indoorOutdoor)
      ),
      (
        'Parking',
        isEdenMarquee &&
                _profile.parkingAvailable == true &&
                _profile.parkingCapacity != null
            ? venueValue(
                'Parking Available – Up to ${_profile.parkingCapacity} Cars')
            : venueValue(verifiedValue(_profile.parkingAvailable))
      ),
      (
        'Air conditioning',
        isEdenMarquee && _profile.airConditioning == true
            ? venueValue('Available')
            : venueValue(verifiedValue(_profile.airConditioning))
      ),
      (
        'Stage',
        isEdenMarquee && _profile.stageAvailabilityNote.trim().isNotEmpty
            ? venueValue(_profile.stageAvailabilityNote)
            : venueValue(verifiedValue(_profile.stageAvailable))
      ),
      (
        'Catering',
        isEdenMarquee && _profile.cateringAvailabilityNote.trim().isNotEmpty
            ? venueValue(_profile.cateringAvailabilityNote)
            : venueValue(verifiedValue(_profile.cateringAvailable))
      ),
      ('Decoration', venueValue(verifiedValue(_profile.decorationAvailable))),
      (
        'Opening hours',
        venueValue(_profile.openingHours.trim().isEmpty
            ? 'Not verified'
            : _profile.openingHours)
      ),
      (
        'Event types',
        _servicesApproved
            ? _profile.eventTypes.isEmpty
                ? 'Not verified'
                : _profile.eventTypes.join(', ')
            : _customerSectionStatus('services')
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          if (isEdenMarquee)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: _venueDetailsApproved
                    ? Colors.green.withValues(alpha: 0.08)
                    : Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    _venueDetailsApproved
                        ? Icons.verified_rounded
                        : Icons.pending_outlined,
                    size: 18,
                    color: _venueDetailsApproved
                        ? Colors.green.shade700
                        : Colors.orange.shade800,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _customerSectionStatus('venueDetails'),
                    style: TextStyle(
                      color: _venueDetailsApproved
                          ? Colors.green.shade700
                          : Colors.orange.shade800,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          for (var index = 0; index < rows.length; index++) ...[
            if (isEdenMarquee && index > 0)
              Divider(
                color: AppColors.border.withValues(alpha: 0.6),
                height: 1,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      rows[index].$1,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      rows[index].$2,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: rows[index].$2 == 'Not verified'
                            ? Colors.orange.shade800
                            : AppColors.textMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLocationCard() {
    final address = _displayLocation;
    final plusCode = _basicInfoApproved ? _profile.plusCode : '';
    final query = [
      address,
      if (plusCode.trim().isNotEmpty) plusCode,
    ].join(' ');
    final mapUri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _profile.category.isEmpty
                ? 'Wedding & Event Hall'
                : _profile.category,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(address),
          if (plusCode.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Plus Code: $plusCode'),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed:
                query.trim().isEmpty ? null : () => _launchExternal(mapUri),
            icon: const Icon(Icons.directions_outlined),
            label: const Text('Directions'),
          ),
        ],
      ),
    );
  }

  Widget _buildContactCard() {
    final profile = _profile;
    final showContact = _basicInfoApproved && profile.contactVerified;
    final phones = showContact
        ? profile.phoneNumbers
            .where((phone) => phone.trim().isNotEmpty)
            .toList()
        : const <String>[];
    final whatsapp = showContact ? profile.whatsappNumber.trim() : '';
    final email = showContact ? profile.email.trim() : '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Contact Hall Management',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          if (!showContact)
            const Text(
              'Owner-confirmed phone, WhatsApp, and email details are not available yet.',
              style: TextStyle(height: 1.45),
            )
          else if (phones.isEmpty && whatsapp.isEmpty && email.isEmpty)
            const Text('No public contact details have been added.')
          else ...[
            for (var index = 0; index < phones.length; index++)
              OutlinedButton.icon(
                onPressed: () => _launchExternal(
                  Uri(scheme: 'tel', path: phones[index]),
                ),
                icon: const Icon(Icons.call_outlined),
                label: Text(
                  '${index == 0 ? 'Call Hall' : 'Alternate number'} • ${phones[index]}',
                ),
              ),
            if (whatsapp.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () {
                  final digits = whatsapp.replaceAll(RegExp(r'\D'), '');
                  _launchExternal(Uri.parse('https://wa.me/$digits'));
                },
                icon: const Icon(Icons.chat_outlined),
                label: const Text('Contact Owner on WhatsApp'),
              ),
            if (email.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => _launchExternal(Uri(
                  scheme: 'mailto',
                  path: email,
                )),
                icon: const Icon(Icons.email_outlined),
                label: const Text('Email Hall'),
              ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _openChat,
            icon: const Icon(Icons.forum_outlined),
            label: const Text('Chat with Owner'),
          ),
          if (_basicInfoApproved && profile.publicLinksVerified)
            Wrap(
              spacing: 8,
              children: [
                if (profile.facebookUrl.isNotEmpty)
                  TextButton(
                    onPressed: () =>
                        _launchExternal(Uri.parse(profile.facebookUrl)),
                    child: const Text('Facebook'),
                  ),
                if (profile.tiktokUrl.isNotEmpty)
                  TextButton(
                    onPressed: () =>
                        _launchExternal(Uri.parse(profile.tiktokUrl)),
                    child: const Text('TikTok'),
                  ),
                if (profile.venueListingUrl.isNotEmpty)
                  TextButton(
                    onPressed: () =>
                        _launchExternal(Uri.parse(profile.venueListingUrl)),
                    child: const Text('Venue listing'),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildReviewsCard() {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.reviews_outlined, color: AppColors.gold),
        title: const Text('Customer reviews'),
        subtitle: Text(
          _hall == null || _hall!.reviewCount == 0
              ? 'No reviews yet'
              : '${_hall!.reviewCount} review(s) • ${_hall!.rating.toStringAsFixed(1)} / 5',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: _openReviews,
      ),
    );
  }

  // ============================================================
  // AVAILABILITY
  // ============================================================

  Widget _buildAvailability() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 40,
                width: 40,
                decoration: BoxDecoration(
                  color: Colors.green.withValues(
                    alpha: 0.09,
                  ),
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.green,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Check Availability',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Availability is checked when you select a booking date.',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppColors.textLight,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(
                alpha: 0.07,
              ),
              borderRadius: BorderRadius.circular(
                13,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  color: AppColors.primary,
                  size: 19,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Select your date in the booking form to check whether this hall is available.',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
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

  // ============================================================
  // PRICE CARD
  // ============================================================

  Widget _buildPriceCard() {
    final pricing = _pricingApproved ? _profile.pricing : const HallPricing();
    final legacyPrice = _pricingApproved &&
            !_isEdenMarquee &&
            (_hall?.price ?? 0) > 0
        ? _hall!.price
        : null;
    final hasPricing = pricing.hasPrices || legacyPrice != null;
    String amount(int? value) =>
        value == null ? 'Not published' : 'Rs. ${_formatPrice(value)}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primaryDark,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(
              alpha: 0.22,
            ),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.payments_rounded, color: AppColors.gold),
              SizedBox(width: 9),
              Text(
                'Pricing & Packages',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!_pricingApproved)
            Text(
              'Pricing & packages: ${_customerSectionStatus('pricing')}',
              style: const TextStyle(color: Colors.white70, height: 1.45),
            )
          else if (!hasPricing)
            const Text(
              'Public pricing is currently unavailable. Request a quote from hall management.',
              style: TextStyle(color: Colors.white70, height: 1.45),
            )
          else ...[
            _pricingRow('Per-head catering', amount(pricing.perHeadCatering)),
            _pricingRow(
              'Hall rental',
              amount(pricing.hallRental ?? legacyPrice),
            ),
            _pricingRow('Decoration', amount(pricing.decoration)),
            _pricingRow('Service charges', amount(pricing.serviceCharges)),
            _pricingRow('Tax charges', amount(pricing.taxCharges)),
            _pricingRow('Advance booking', amount(pricing.advanceBooking)),
            _pricingRow('Total package', amount(pricing.totalPackage)),
            for (final package in pricing.packages)
              _pricingRow(
                package.name,
                package.price == null
                    ? 'Request a quote'
                    : 'Rs. ${_formatPrice(package.price!)}',
              ),
          ],
        ],
      ),
    );
  }

  Widget _pricingRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: const TextStyle(color: Colors.white70)),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );

  String _formatPrice(int price) => price.toString().replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
        (match) => '${match.group(1)},',
      );

  // ============================================================
  // INFORMATION NOTE
  // ============================================================

  Widget _buildInfoNote() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppColors.primary,
            size: 18,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Booking availability and any unlisted pricing are confirmed by hall management after your request.',
              style: TextStyle(
                fontSize: 10,
                height: 1.5,
                color: AppColors.textMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MOBILE BOOK BUTTON
  // ============================================================

  Widget _buildMobileBookButton() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          20,
          12,
          20,
          12,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: 0.08,
              ),
              blurRadius: 15,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: _buildBookButton(),
      ),
    );
  }

  // ============================================================
  // DESKTOP BOOK BUTTON
  // ============================================================

  Widget _buildDesktopBookButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: _buildBookButton(),
    );
  }

  // ============================================================
  // BOOK BUTTON
  // ============================================================

  Widget _buildBookButton() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primaryDark,
          ],
        ),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(
              alpha: 0.25,
            ),
            blurRadius: 15,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _openBooking,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              19,
            ),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.calendar_month_rounded,
              size: 20,
            ),
            SizedBox(width: 9),
            Text(
              'Book This Hall',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              size: 19,
            ),
          ],
        ),
      ),
    );
  }
}
