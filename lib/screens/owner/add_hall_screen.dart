import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/hall_model.dart';
import '../../models/hall_profile.dart';
import '../../services/hall_service.dart';

class AddHallScreen extends StatefulWidget {
  final HallModel? hall;

  const AddHallScreen({
    super.key,
    this.hall,
  });

  @override
  State<AddHallScreen> createState() => _AddHallScreenState();
}

class _AddHallScreenState extends State<AddHallScreen> {
  final _formKey = GlobalKey<FormState>();

  final _hallNameController = TextEditingController();
  final _cityController = TextEditingController();
  final _locationController = TextEditingController();
  final _capacityController = TextEditingController();
  final _priceController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final Map<String, TextEditingController> _profileControllers = {};
  final Map<String, String> _facilityStates = {};
  List<HallServiceItem> _serviceCatalog = [];

  final HallService _hallService = HallService();

  bool _isLoading = false;
  bool _isActive = true;
  bool _servicesVerified = false;
  bool _contactVerified = false;
  bool _publicLinksVerified = false;
  bool _galleryApproved = false;
  bool _venueDetailsVerified = false;
  final Set<String> _confirmedSections = {};

  static const Color _darkPurple = Color(0xFF260B45);
  static const Color _purple = Color(0xFF572080);
  static const Color _gold = Color(0xFFE7C36F);
  static const Color _lightBackground = Color(0xFFF8F5FC);

  bool get _isEdenMarqueeHall {
    final hall = widget.hall;
    return hall != null &&
        HallModel.isEdenMarqueeRecord(
          name: hall.name,
          city: hall.city,
          location: hall.location,
          plusCode: hall.profile.plusCode,
        );
  }

  bool get _canConfirmVenueDetails =>
      widget.hall != null &&
      _hallService.currentOwnerId == widget.hall!.ownerId;

  bool get _canManageEdenServices =>
      widget.hall != null &&
      _hallService.currentOwnerId == widget.hall!.ownerId;

  @override
  void initState() {
    super.initState();

    final hall = widget.hall;

    if (hall != null) {
      _hallNameController.text = hall.name;
      _cityController.text = hall.city;
      _locationController.text = hall.location;
      _capacityController.text =
          hall.capacity > 0 ? hall.capacity.toString() : '';
      _priceController.text = hall.price > 0 ? hall.price.toString() : '';
      _descriptionController.text = hall.description;
      _imageUrlController.text = hall.imageUrl;
      _isActive = hall.isActive;
      _initializeProfileFields(hall.profile);
      if (_hallService.currentOwnerId == hall.ownerId) {
        _loadSavedOwnerWhatsapp();
      }
    } else {
      _initializeProfileFields(const HallProfile());
    }
  }

  Future<void> _loadSavedOwnerWhatsapp() async {
    try {
      final savedNumber = await _hallService.getOwnerWhatsapp();
      final controller = _profileControllers['whatsappNumber'];
      if (!mounted || controller == null || controller.text.trim().isNotEmpty) {
        return;
      }
      controller.text = savedNumber;
    } on FirebaseException catch (error) {
      if (mounted) {
        _showMessage(
          'Could not load the saved Owner WhatsApp contact (${error.code}). '
          'You can enter it manually.',
          isError: true,
        );
      }
    }
  }

  void _initializeProfileFields(HallProfile profile) {
    final pricing = profile.pricing;
    final values = <String, String>{
      'category': profile.category,
      'province': profile.province,
      'country': profile.country,
      'area': profile.area,
      'landmark': profile.landmark,
      'road': profile.road,
      'plusCode': profile.plusCode,
      'phoneNumbers': profile.phoneNumbers.join('\n'),
      'whatsappNumber': profile.whatsappNumber,
      'email': profile.email,
      'facebookUrl': profile.facebookUrl,
      'tiktokUrl': profile.tiktokUrl,
      'venueListingUrl': profile.venueListingUrl,
      'services': profile.services.join('\n'),
      'eventTypes': profile.eventTypes.join('\n'),
      'openingHours': profile.openingHours,
      'indoorOutdoor': profile.indoorOutdoor,
      'minimumCapacity': profile.minimumCapacity?.toString() ?? '',
      'maximumCapacity': profile.maximumCapacity?.toString() ?? '',
      'numberOfHalls': profile.numberOfHalls?.toString() ?? '',
      'parkingCapacity': profile.parkingCapacity?.toString() ?? '',
      'stageAvailabilityNote': profile.stageAvailabilityNote,
      'cateringAvailabilityNote': profile.cateringAvailabilityNote,
      'perHeadCatering': pricing.perHeadCatering?.toString() ?? '',
      'hallRental': pricing.hallRental?.toString() ?? '',
      'decoration': pricing.decoration?.toString() ?? '',
      'serviceCharges': pricing.serviceCharges?.toString() ?? '',
      'taxCharges': pricing.taxCharges?.toString() ?? '',
      'advanceBooking': pricing.advanceBooking?.toString() ?? '',
      'totalPackage': pricing.totalPackage?.toString() ?? '',
      'packages': pricing.packages
          .map((package) =>
              '${package.name} | ${package.price ?? ''} | ${package.description}')
          .join('\n'),
      'cancellationPolicy': profile.cancellationPolicy,
      'gallery': profile.gallery
          .map((photo) => '${photo.category} | ${photo.url}')
          .join('\n'),
    };
    for (final entry in values.entries) {
      _profileControllers[entry.key] = TextEditingController(text: entry.value);
    }

    _facilityStates.addAll({
      'parkingAvailable': _boolLabel(profile.parkingAvailable),
      'airConditioning': _boolLabel(profile.airConditioning),
      'stageAvailable': _boolLabel(profile.stageAvailable),
      'cateringAvailable': _boolLabel(profile.cateringAvailable),
      'decorationAvailable': _boolLabel(profile.decorationAvailable),
    });
    _serviceCatalog = profile.serviceCatalog;
    if (_isEdenMarqueeHall && _canManageEdenServices) {
      _serviceCatalog =
          HallServiceItem.withEdenMarqueeDefaults(_serviceCatalog);
    }
    _servicesVerified = profile.servicesVerified;
    _contactVerified = profile.contactVerified;
    _publicLinksVerified = profile.publicLinksVerified;
    _venueDetailsVerified =
        _isEdenMarqueeHall ? false : profile.venueDetailsVerified;
    _galleryApproved = profile.gallery.isNotEmpty &&
        profile.gallery.every((photo) => photo.ownerApproved);
  }

  String _boolLabel(bool? value) => value == null
      ? 'Not verified'
      : value
          ? 'Yes'
          : 'No';

  @override
  void dispose() {
    _hallNameController.dispose();
    _cityController.dispose();
    _locationController.dispose();
    _capacityController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _imageUrlController.dispose();
    for (final controller in _profileControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  // ADD HALL

  Future<void> _addHall() async {
    if (!_formKey.currentState!.validate()) return;

    final capacity = int.tryParse(_capacityController.text.trim()) ?? 0;
    final price = int.tryParse(_priceController.text.trim()) ?? 0;

    if (capacity < 0 || price < 0) {
      _showMessage(
        'Capacity and price cannot be negative.',
        isError: true,
      );
      return;
    }
    if (widget.hall == null && capacity == 0) {
      _showMessage(
        'Enter the confirmed maximum capacity before creating a hall.',
        isError: true,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final profile = _buildProfile();
      if (widget.hall == null) {
        await _hallService.addHall(
          name: _hallNameController.text.trim(),
          city: _cityController.text.trim(),
          location: _locationController.text.trim(),
          description: _descriptionController.text.trim(),
          capacity: capacity,
          price: price,
          imageUrl: _imageUrlController.text.trim(),
          isActive: _isActive,
          profile: profile,
        );
      } else {
        await _hallService.updateHall(
          hallId: widget.hall!.id,
          name: _hallNameController.text.trim(),
          city: _cityController.text.trim(),
          location: _locationController.text.trim(),
          description: _descriptionController.text.trim(),
          capacity: capacity,
          price: price,
          imageUrl: _imageUrlController.text.trim(),
          isActive: _isActive,
          profile: profile,
          confirmedSections: _canConfirmVenueDetails
              ? Set<String>.from(_confirmedSections)
              : const {},
        );
      }
      if (!mounted) return;

      _showMessage(
        widget.hall == null
            ? 'Hall added successfully!'
            : 'Hall updated successfully!',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Failed to save hall: $e',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _profileValue(String key) =>
      _profileControllers[key]?.text.trim() ?? '';

  int? _optionalAmount(String key) {
    final value = _profileValue(key);
    if (value.isEmpty) return null;
    final parsed = int.tryParse(value);
    if (parsed == null || parsed < 0) {
      throw FormatException('Enter a valid non-negative amount for $key.');
    }
    return parsed;
  }

  int? _optionalCount(String key) {
    final value = _profileValue(key);
    if (value.isEmpty) return null;
    final parsed = int.tryParse(value);
    if (parsed == null || parsed < 0) {
      throw FormatException('Enter a valid non-negative number for $key.');
    }
    return parsed;
  }

  List<String> _lines(String key) => _profileValue(key)
      .split(RegExp(r'[\r\n,]+'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  bool? _facilityValue(String key) {
    switch (_facilityStates[key]) {
      case 'Yes':
        return true;
      case 'No':
        return false;
      default:
        return null;
    }
  }

  HallProfile _buildProfile() {
    final minimumCapacity = _optionalCount('minimumCapacity');
    final maximumCapacity = _optionalCount('maximumCapacity');
    if (minimumCapacity != null &&
        maximumCapacity != null &&
        minimumCapacity > maximumCapacity) {
      throw const FormatException(
        'Minimum guest capacity cannot exceed maximum guest capacity.',
      );
    }

    final packages = <HallPackage>[];
    for (final line in _lines('packages')) {
      final parts = line.split('|').map((part) => part.trim()).toList();
      if (parts.first.isEmpty) continue;
      final price = parts.length > 1 && parts[1].isNotEmpty
          ? int.tryParse(parts[1])
          : null;
      if (parts.length > 1 &&
          parts[1].isNotEmpty &&
          (price == null || price < 0)) {
        throw const FormatException('Package prices must be valid amounts.');
      }
      packages.add(HallPackage(
        name: parts.first,
        price: price,
        description: parts.length > 2 ? parts[2] : '',
      ));
    }

    final gallery = <HallGalleryPhoto>[];
    for (final line in _lines('gallery')) {
      final separator = line.indexOf('|');
      if (separator <= 0 || separator == line.length - 1) {
        throw const FormatException(
          'Gallery entries must use “Category | image URL”.',
        );
      }
      gallery.add(HallGalleryPhoto(
        category: line.substring(0, separator).trim(),
        url: line.substring(separator + 1).trim(),
        ownerApproved: _galleryApproved,
      ));
    }

    final phones = _lines('phoneNumbers');
    final contactVerified = _contactVerified &&
        (phones.isNotEmpty ||
            _profileValue('whatsappNumber').isNotEmpty ||
            _profileValue('email').isNotEmpty);
    final serviceCatalog = _isEdenMarqueeHall
        ? _canManageEdenServices
            ? _serviceCatalog
            : widget.hall?.profile.serviceCatalog ?? const <HallServiceItem>[]
        : _serviceCatalog;
    return HallProfile(
      category: _profileValue('category'),
      province: _profileValue('province'),
      country: _profileValue('country'),
      area: _profileValue('area'),
      landmark: _profileValue('landmark'),
      road: _profileValue('road'),
      plusCode: _profileValue('plusCode'),
      phoneNumbers: contactVerified ? phones : const [],
      whatsappNumber: contactVerified ? _profileValue('whatsappNumber') : '',
      email: contactVerified ? _profileValue('email') : '',
      facebookUrl: _profileValue('facebookUrl'),
      tiktokUrl: _profileValue('tiktokUrl'),
      venueListingUrl: _profileValue('venueListingUrl'),
      publicLinksVerified: _publicLinksVerified,
      services: _lines('services'),
      serviceCatalog: _confirmedSections.contains('services')
          ? serviceCatalog
              .map((service) => service.copyWith(
                    ownerConfirmed: service.enabled,
                  ))
              .toList()
          : serviceCatalog,
      servicesVerified: _servicesVerified,
      pricing: HallPricing(
        perHeadCatering: _optionalAmount('perHeadCatering'),
        hallRental: _optionalAmount('hallRental'),
        decoration: _optionalAmount('decoration'),
        serviceCharges: _optionalAmount('serviceCharges'),
        taxCharges: _optionalAmount('taxCharges'),
        advanceBooking: _optionalAmount('advanceBooking'),
        totalPackage: _optionalAmount('totalPackage'),
        packages: packages,
      ),
      minimumCapacity: minimumCapacity,
      maximumCapacity: maximumCapacity,
      numberOfHalls: _optionalCount('numberOfHalls'),
      indoorOutdoor: _profileValue('indoorOutdoor'),
      parkingAvailable: _facilityValue('parkingAvailable'),
      parkingCapacity: _optionalCount('parkingCapacity'),
      airConditioning: _facilityValue('airConditioning'),
      stageAvailable: _facilityValue('stageAvailable'),
      stageAvailabilityNote: _profileValue('stageAvailabilityNote'),
      cateringAvailable: _facilityValue('cateringAvailable'),
      cateringAvailabilityNote: _profileValue('cateringAvailabilityNote'),
      decorationAvailable: _facilityValue('decorationAvailable'),
      eventTypes: _lines('eventTypes'),
      openingHours: _profileValue('openingHours'),
      gallery: gallery,
      contactVerified: contactVerified,
      cancellationPolicy: _profileValue('cancellationPolicy'),
      venueDetailsVerified: _isEdenMarqueeHall
          ? _canConfirmVenueDetails && _venueDetailsVerified
          : widget.hall?.profile.venueDetailsVerified ?? false,
    );
  }

  // MESSAGE

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: isError ? Colors.red.shade700 : _purple,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  // VALIDATORS

  String? _requiredValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  String? _numberValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    final number = int.tryParse(value.trim());

    if (number == null || number <= 0) {
      return 'Enter a valid $fieldName';
    }

    return null;
  }

  String? _optionalNumberValidator(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) return null;
    final number = int.tryParse(value.trim());
    if (number == null || number < 0) {
      return 'Enter a valid $fieldName';
    }
    return null;
  }

  // PREMIUM INPUT DECORATION

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    int? maxLines,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: _purple, size: 21),
      alignLabelWithHint: maxLines != null && maxLines > 1,
      filled: true,
      fillColor: const Color(0xFFF9F7FC),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 17,
      ),
      labelStyle: const TextStyle(
        color: Color(0xFF655773),
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      hintStyle: TextStyle(
        color: Colors.grey.shade400,
        fontSize: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: _purple.withValues(alpha: 0.12),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: _purple.withValues(alpha: 0.16),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(
          color: _purple,
          width: 1.7,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(
          color: Colors.red,
          width: 1.5,
        ),
      ),
    );
  }

  // TEXT FIELD

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      textInputAction:
          maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
      validator: validator,
      decoration: _inputDecoration(
        label: label,
        hint: hint,
        icon: icon,
        maxLines: maxLines,
      ),
    );
  }

  Widget _buildProfileField(
    String key,
    String label,
    String hint,
    IconData icon, {
    int maxLines = 1,
    bool numeric = false,
    bool url = false,
  }) {
    return _buildTextField(
      controller: _profileControllers[key]!,
      label: label,
      hint: hint,
      icon: icon,
      keyboardType: numeric
          ? TextInputType.number
          : url
              ? TextInputType.url
              : null,
      maxLines: maxLines,
      validator:
          numeric ? (value) => _optionalNumberValidator(value, label) : null,
    );
  }

  Widget _buildFacilitySelector(String key, String title) {
    return DropdownButtonFormField<String>(
      initialValue: _facilityStates[key] ?? 'Not verified',
      decoration: InputDecoration(
        labelText: title,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      items: const ['Not verified', 'Yes', 'No']
          .map((value) => DropdownMenuItem(value: value, child: Text(value)))
          .toList(),
      onChanged: _isLoading
          ? null
          : (value) {
              if (value != null) {
                setState(() => _facilityStates[key] = value);
              }
            },
    );
  }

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

  void _setServiceEnabled(HallServiceItem item, bool enabled) {
    setState(() {
      _serviceCatalog = _serviceCatalog
          .map(
            (service) => service.id == item.id
                ? service.copyWith(
                    enabled: enabled,
                    ownerConfirmed: enabled && service.ownerConfirmed,
                  )
                : service,
          )
          .toList();
    });
  }

  Future<void> _editServiceItem(HallServiceItem item) async {
    if (!_canManageEdenServices) return;
    final descriptionController = TextEditingController(text: item.description);
    final conditionController = TextEditingController(text: item.condition);
    var ownerConfirmed = item.ownerConfirmed;
    try {
      final updated = await showDialog<HallServiceItem>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text('Edit ${item.name}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: descriptionController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      hintText: 'Optional service description',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: conditionController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Conditions',
                      hintText: 'Optional availability conditions',
                    ),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: ownerConfirmed,
                    onChanged: !item.enabled
                        ? null
                        : (value) => setDialogState(
                              () => ownerConfirmed = value == true,
                            ),
                    title: const Text('I confirm this service is available'),
                    subtitle: const Text(
                      'Only enabled, Owner-confirmed services show as Verified.',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(
                  dialogContext,
                  item.copyWith(
                    description: descriptionController.text.trim(),
                    condition: conditionController.text.trim(),
                    ownerConfirmed: item.enabled && ownerConfirmed,
                  ),
                ),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );
      if (updated != null && mounted) {
        setState(() {
          _serviceCatalog = _serviceCatalog
              .map((service) => service.id == updated.id ? updated : service)
              .toList();
        });
      }
    } finally {
      descriptionController.dispose();
      conditionController.dispose();
    }
  }

  Widget _buildEdenServiceCatalogEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Services & Facilities',
          'Enable items and edit their details. They remain pending until the Owner confirms availability.',
        ),
        if (!_canManageEdenServices)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child:
                Text('Only the assigned Hall Owner can edit this catalogue.'),
          ),
        const SizedBox(height: 12),
        for (final category in HallServiceItem.categories)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: _purple.withValues(alpha: 0.1)),
            ),
            child: ExpansionTile(
              leading: CircleAvatar(
                backgroundColor: _purple.withValues(alpha: 0.08),
                child: Icon(_serviceCategoryIcon(category), color: _purple),
              ),
              title: Text(
                category,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${_serviceCatalog.where((item) => item.category == category && item.enabled).length} enabled',
              ),
              children: [
                for (final item in _serviceCatalog
                    .where((service) => service.category == category))
                  SwitchListTile(
                    value: item.enabled,
                    onChanged: !_isLoading && _canManageEdenServices
                        ? (enabled) => _setServiceEnabled(item, enabled)
                        : null,
                    title: Text(item.name),
                    subtitle: Text(
                      !item.enabled
                          ? 'Disabled'
                          : item.ownerConfirmed
                              ? 'Verified'
                              : 'Pending Owner Confirmation',
                    ),
                    secondary: IconButton(
                      tooltip: 'Edit description and conditions',
                      onPressed: _isLoading || !_canManageEdenServices
                          ? null
                          : () => _editServiceItem(item),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHallProfileEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Venue Profile',
          'Leave unknown details blank. Only publish details confirmed by hall management.',
        ),
        const SizedBox(height: 18),
        _buildProfileField('category', 'Category', 'Wedding & Event Hall',
            Icons.category_outlined),
        const SizedBox(height: 12),
        _buildProfileField(
          'area',
          'Area / Neighborhood',
          'Pakha Ghulam',
          Icons.location_city_outlined,
        ),
        const SizedBox(height: 12),
        _buildProfileField(
          'landmark',
          'Nearby landmark',
          'Kabootar Chowk',
          Icons.place_outlined,
        ),
        const SizedBox(height: 12),
        _buildProfileField(
          'road',
          'Road',
          'Peshawar Ring Road',
          Icons.add_road_outlined,
        ),
        const SizedBox(height: 12),
        _buildProfileField(
          'province',
          'Province',
          'Khyber Pakhtunkhwa',
          Icons.map_outlined,
        ),
        const SizedBox(height: 12),
        _buildProfileField(
          'country',
          'Country',
          'Pakistan',
          Icons.public_outlined,
        ),
        const SizedBox(height: 12),
        _buildProfileField(
          'plusCode',
          'Plus Code',
          '2JJ5+MF6',
          Icons.pin_drop_outlined,
        ),
        const SizedBox(height: 18),
        if (_isEdenMarqueeHall)
          _buildEdenServiceCatalogEditor()
        else ...[
          _buildProfileField(
            'services',
            'Services (one per line)',
            'List services offered by this venue',
            Icons.celebration_outlined,
            maxLines: 5,
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _servicesVerified,
            onChanged: _isLoading
                ? null
                : (value) => setState(() => _servicesVerified = value == true),
            title: const Text('Hall management confirms these services'),
            subtitle:
                const Text('Otherwise, customers see them as unverified.'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ],
        const SizedBox(height: 12),
        _buildProfileField(
          'eventTypes',
          'Available event types (one per line)',
          'Wedding Reception, Mehndi, Walima',
          Icons.event_available_outlined,
          maxLines: 4,
        ),
        const SizedBox(height: 12),
        _buildProfileField(
          'openingHours',
          'Opening hours',
          'Leave blank until confirmed',
          Icons.schedule_outlined,
        ),
        const SizedBox(height: 12),
        _buildProfileField(
          'indoorOutdoor',
          'Indoor / outdoor arrangement',
          'Not verified',
          Icons.meeting_room_outlined,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: itemWidth,
                  child: _buildFacilitySelector(
                    'parkingAvailable',
                    'Parking available',
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildFacilitySelector(
                    'airConditioning',
                    'Air conditioning',
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildFacilitySelector(
                    'stageAvailable',
                    'Stage available',
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildFacilitySelector(
                    'cateringAvailable',
                    'Catering available',
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildFacilitySelector(
                    'decorationAvailable',
                    'Decoration available',
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: itemWidth,
                  child: _buildProfileField(
                    'minimumCapacity',
                    'Minimum guests',
                    'Not verified',
                    Icons.people_outline,
                    numeric: true,
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildProfileField(
                    'maximumCapacity',
                    'Maximum guests',
                    'Not verified',
                    Icons.groups_outlined,
                    numeric: true,
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: _buildProfileField(
                    'numberOfHalls',
                    'Number of halls',
                    'Not verified',
                    Icons.domain_outlined,
                    numeric: true,
                  ),
                ),
              ],
            );
          },
        ),
        if (_isEdenMarqueeHall) ...[
          const SizedBox(height: 12),
          _buildProfileField(
            'parkingCapacity',
            'Parking capacity (cars)',
            '150',
            Icons.local_parking_outlined,
            numeric: true,
          ),
          const SizedBox(height: 12),
          _buildProfileField(
            'stageAvailabilityNote',
            'Stage availability details',
            'Available depending on decoration package',
            Icons.event_available_outlined,
          ),
          const SizedBox(height: 12),
          _buildProfileField(
            'cateringAvailabilityNote',
            'Catering availability details',
            'Available depending on selected menu',
            Icons.restaurant_outlined,
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _venueDetailsVerified,
            onChanged: _isLoading || !_canConfirmVenueDetails
                ? null
                : (value) => setState(
                      () => _venueDetailsVerified = value == true,
                    ),
            title: const Text('I confirm these venue details for customers'),
            subtitle: Text(
              _canConfirmVenueDetails
                  ? 'Customers see Pending Owner Confirmation until you save this as confirmed.'
                  : 'Only the assigned Hall Owner can confirm these details.',
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ],
        const SizedBox(height: 22),
        _buildSectionTitle(
          'Pricing & Packages',
          'Unknown prices stay blank. Amounts are in PKR.',
        ),
        const SizedBox(height: 14),
        for (final entry in const [
          ('perHeadCatering', 'Per-head catering price'),
          ('hallRental', 'Hall rental price'),
          ('decoration', 'Decoration charges'),
          ('serviceCharges', 'Service charges'),
          ('taxCharges', 'Tax charges'),
          ('advanceBooking', 'Advance booking amount'),
          ('totalPackage', 'Total package price'),
        ]) ...[
          _buildProfileField(
            entry.$1,
            '${entry.$2} (PKR)',
            'Leave blank if not confirmed',
            Icons.payments_outlined,
            numeric: true,
          ),
          const SizedBox(height: 10),
        ],
        _buildProfileField(
          'packages',
          'Packages (one per line: Name | Price | Description)',
          'Leave price blank for quote-only packages',
          Icons.card_giftcard_outlined,
          maxLines: 4,
        ),
        const SizedBox(height: 10),
        _buildProfileField(
          'cancellationPolicy',
          'Cancellation policy',
          'Enter the Owner-approved cancellation policy',
          Icons.event_busy_outlined,
          maxLines: 3,
        ),
        const SizedBox(height: 22),
        _buildSectionTitle(
          'Owner-Confirmed Contact & Links',
          'Phone and email are hidden from customers until hall management confirms them.',
        ),
        const SizedBox(height: 14),
        _buildProfileField(
          'phoneNumbers',
          'Public phone numbers (one per line)',
          'Enter only numbers confirmed by the hall Owner',
          Icons.phone_outlined,
          maxLines: 2,
        ),
        const SizedBox(height: 10),
        _buildProfileField(
          'whatsappNumber',
          'WhatsApp number',
          'Leave blank until confirmed',
          Icons.chat_outlined,
        ),
        const SizedBox(height: 10),
        _buildProfileField(
          'email',
          'Public email',
          'Leave blank until confirmed',
          Icons.email_outlined,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _contactVerified,
          onChanged: _isLoading
              ? null
              : (value) => setState(() => _contactVerified = value == true),
          title:
              const Text('I confirm these contact details belong to this hall'),
          subtitle:
              const Text('Customers only see them after this confirmation.'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        const SizedBox(height: 10),
        _buildProfileField(
          'facebookUrl',
          'Facebook URL',
          'https://facebook.com/...',
          Icons.facebook_outlined,
          url: true,
        ),
        const SizedBox(height: 10),
        _buildProfileField(
          'tiktokUrl',
          'TikTok URL',
          'https://tiktok.com/@...',
          Icons.link_outlined,
          url: true,
        ),
        const SizedBox(height: 10),
        _buildProfileField(
          'venueListingUrl',
          'Venue listing URL',
          'https://...',
          Icons.public_outlined,
          url: true,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _publicLinksVerified,
          onChanged: _isLoading
              ? null
              : (value) => setState(() => _publicLinksVerified = value == true),
          title: const Text('I confirm these public links are for this hall'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        const SizedBox(height: 18),
        _buildSectionTitle(
          'Owner-Approved Gallery',
          'Add actual venue photo URLs only. No sample or unrelated images.',
        ),
        const SizedBox(height: 14),
        _buildProfileField(
          'gallery',
          'Photo entries (one per line: Category | image URL)',
          'Exterior | https://...',
          Icons.photo_library_outlined,
          maxLines: 4,
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _galleryApproved,
          onChanged: _isLoading
              ? null
              : (value) => setState(() => _galleryApproved = value == true),
          title: const Text('I confirm all listed photos show this venue'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        const SizedBox(height: 12),
        if (widget.hall != null && _canConfirmVenueDetails)
          _buildOwnerSectionConfirmations(),
      ],
    );
  }

  String _verificationStatusLabel(String section) {
    final status = widget.hall?.profile.verificationSections[section]?.status ??
        'not_submitted';
    switch (status) {
      case 'admin_verification_pending':
        return 'Admin Verification Pending';
      case 'verified':
        return 'Verified by Admin';
      case 'rejected':
        return 'Rejected';
      case 'needs_correction':
        return 'Needs Correction';
      case 'pending_reconfirmation':
        return 'Pending Reconfirmation';
      case 'owner_confirmed':
        return 'Owner Confirmed';
      case 'pending_owner_confirmation':
        return 'Pending Owner Confirmation';
      default:
        return 'Not Submitted';
    }
  }

  Widget _buildOwnerSectionConfirmations() {
    const sections = <(String, String, IconData)>[
      ('basicInfo', 'Basic Information', Icons.badge_outlined),
      ('venueDetails', 'Venue Details & Facilities', Icons.apartment_outlined),
      ('services', 'Services', Icons.celebration_outlined),
      ('pricing', 'Pricing & Packages', Icons.payments_outlined),
      ('gallery', 'Gallery', Icons.photo_library_outlined),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _lightBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _purple.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Complete Your Hall Profile',
            style: TextStyle(
              color: _darkPurple,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Review each section, select Confirm & Submit, then save. Admin approval is still required before customers see it as verified.',
            style: TextStyle(height: 1.4),
          ),
          const SizedBox(height: 10),
          for (final section in sections)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _confirmedSections.contains(section.$1),
              onChanged: _isLoading
                  ? null
                  : (value) => setState(() {
                        if (value == true) {
                          _confirmedSections.add(section.$1);
                        } else {
                          _confirmedSections.remove(section.$1);
                        }
                      }),
              secondary: Icon(section.$3, color: _purple),
              title: Text(
                '${section.$2} — ${_verificationStatusLabel(section.$1)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('I reviewed and confirm this information.'),
              controlAffinity: ListTileControlAffinity.leading,
            ),
        ],
      ),
    );
  }

  // LUXURY HEADER

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: _gold, width: 1.3),
        gradient: const LinearGradient(
          colors: [
            Color(0xFF702BA4),
            Color(0xFF42136D),
            _darkPurple,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.22),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -25,
            top: -40,
            child: Icon(
              Icons.diamond_rounded,
              size: 150,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Row(
            children: [
              Container(
                width: 65,
                height: 65,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: _gold, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: _gold.withValues(alpha: 0.25),
                      blurRadius: 15,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.add_business_rounded,
                  color: _purple,
                  size: 32,
                ),
              ),
              const SizedBox(width: 17),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.hall == null
                          ? 'ADD NEW WEDDING HALL'
                          : 'EDIT WEDDING HALL',
                      style: TextStyle(
                        color: _gold,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.8,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      widget.hall == null
                          ? 'Create Your Venue'
                          : 'Update Your Venue',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Add your wedding venue and start receiving bookings.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // SECTION TITLE

  Widget _buildSectionTitle(String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 43,
          height: 43,
          decoration: BoxDecoration(
            color: _purple.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: _gold.withValues(alpha: 0.55),
            ),
          ),
          child: const Icon(
            Icons.diamond_rounded,
            color: _purple,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _darkPurple,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // FORM CARD

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(23),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(
          color: _gold.withValues(alpha: 0.48),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.07),
            blurRadius: 23,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // BASIC INFORMATION

            _buildSectionTitle(
              'Basic Information',
              'Enter the main details of your wedding venue.',
            ),

            const SizedBox(height: 22),

            _buildTextField(
              controller: _hallNameController,
              label: 'Hall Name',
              hint: 'e.g. Royal Wedding Hall',
              icon: Icons.business_rounded,
              validator: (value) => _requiredValidator(value, 'Hall name'),
            ),

            const SizedBox(height: 17),

            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 550) {
                  return Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          controller: _cityController,
                          label: 'City',
                          hint: 'e.g. Hangu',
                          icon: Icons.location_city_rounded,
                          validator: (value) =>
                              _requiredValidator(value, 'City'),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: _buildTextField(
                          controller: _locationController,
                          label: 'Full Location',
                          hint: 'Main Road, Hangu',
                          icon: Icons.location_on_rounded,
                          validator: (value) =>
                              _requiredValidator(value, 'Location'),
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    _buildTextField(
                      controller: _cityController,
                      label: 'City',
                      hint: 'e.g. Hangu',
                      icon: Icons.location_city_rounded,
                      validator: (value) => _requiredValidator(value, 'City'),
                    ),
                    const SizedBox(height: 17),
                    _buildTextField(
                      controller: _locationController,
                      label: 'Full Location',
                      hint: 'Main Road, Hangu',
                      icon: Icons.location_on_rounded,
                      validator: (value) =>
                          _requiredValidator(value, 'Location'),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 30),
            Divider(color: _gold.withValues(alpha: 0.35)),
            const SizedBox(height: 24),

            // CAPACITY AND PRICE

            _buildSectionTitle(
              'Capacity & Pricing',
              'Set your venue guest capacity and booking price.',
            ),

            const SizedBox(height: 22),

            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 550) {
                  return Row(
                    children: [
                      Expanded(
                        child: _buildTextField(
                          controller: _capacityController,
                          label: 'Guest Capacity',
                          hint: 'e.g. 500',
                          icon: Icons.people_alt_rounded,
                          keyboardType: TextInputType.number,
                          validator: (value) => widget.hall == null
                              ? _numberValidator(value, 'capacity')
                              : _optionalNumberValidator(value, 'capacity'),
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: _buildTextField(
                          controller: _priceController,
                          label: 'Hall Price (PKR)',
                          hint: 'e.g. 100000',
                          icon: Icons.payments_rounded,
                          keyboardType: TextInputType.number,
                          validator: (value) =>
                              _optionalNumberValidator(value, 'price'),
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    _buildTextField(
                      controller: _capacityController,
                      label: 'Guest Capacity',
                      hint: 'e.g. 500',
                      icon: Icons.people_alt_rounded,
                      keyboardType: TextInputType.number,
                      validator: (value) => widget.hall == null
                          ? _numberValidator(value, 'capacity')
                          : _optionalNumberValidator(value, 'capacity'),
                    ),
                    const SizedBox(height: 17),
                    _buildTextField(
                      controller: _priceController,
                      label: 'Hall Price (PKR)',
                      hint: 'e.g. 100000',
                      icon: Icons.payments_rounded,
                      keyboardType: TextInputType.number,
                      validator: (value) =>
                          _optionalNumberValidator(value, 'price'),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 30),
            Divider(color: _gold.withValues(alpha: 0.35)),
            const SizedBox(height: 24),

            // DESCRIPTION

            _buildSectionTitle(
              'Hall Description',
              'Tell customers what makes your venue special.',
            ),

            const SizedBox(height: 22),

            _buildTextField(
              controller: _descriptionController,
              label: 'Description',
              hint: 'Describe your hall, facilities, parking, decoration, etc.',
              icon: Icons.description_rounded,
              maxLines: 5,
              validator: (value) => _requiredValidator(value, 'Description'),
            ),

            const SizedBox(height: 30),
            Divider(color: _gold.withValues(alpha: 0.35)),
            const SizedBox(height: 24),

            _buildHallProfileEditor(),

            const SizedBox(height: 30),
            Divider(color: _gold.withValues(alpha: 0.35)),
            const SizedBox(height: 24),

            // IMAGE URL

            _buildSectionTitle(
              'Hall Image',
              'Provide a photo URL for your wedding venue.',
            ),

            const SizedBox(height: 22),

            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: _purple.withValues(alpha: 0.045),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _gold.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_purple, _darkPurple],
                      ),
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: const Icon(
                      Icons.add_photo_alternate_rounded,
                      color: _gold,
                      size: 29,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Wedding Hall Image',
                    style: TextStyle(
                      color: _darkPurple,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Paste your hall image URL below',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 15),

            _buildTextField(
              controller: _imageUrlController,
              label: 'Image URL',
              hint: 'https://example.com/hall-image.jpg',
              icon: Icons.link_rounded,
              keyboardType: TextInputType.url,
            ),

            const SizedBox(height: 30),
            Divider(color: _gold.withValues(alpha: 0.35)),
            const SizedBox(height: 24),

            const SizedBox(height: 30),

            // SAVE BUTTON

            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _addHall,
                icon: _isLoading
                    ? const SizedBox(
                        width: 21,
                        height: 21,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _darkPurple,
                        ),
                      )
                    : const Icon(
                        Icons.add_business_rounded,
                        size: 22,
                      ),
                label: Text(
                  _isLoading
                      ? 'Saving Hall...'
                      : widget.hall == null
                          ? 'SAVE WEDDING HALL'
                          : 'UPDATE WEDDING HALL',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.7,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _darkPurple,
                  disabledBackgroundColor: _gold.withValues(alpha: 0.5),
                  elevation: 5,
                  shadowColor: _gold.withValues(alpha: 0.35),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 13),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _isLoading ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
                label: const Text(
                  'CANCEL',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.6,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _purple,
                  side: BorderSide(
                    color: _purple.withValues(alpha: 0.35),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // MAIN BUILD

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _lightBackground,
      appBar: AppBar(
        title: Text(
          widget.hall == null ? 'Add New Hall' : 'Edit Wedding Hall',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: _darkPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: _gold),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 22),
                  _buildFormCard(),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
