import 'package:cloud_firestore/cloud_firestore.dart';

class HallPackage {
  const HallPackage({
    required this.name,
    this.price,
    this.description = '',
  });

  final String name;
  final int? price;
  final String description;

  factory HallPackage.fromMap(Map<String, dynamic> data) {
    return HallPackage(
      name: (data['name'] ?? '').toString(),
      price: _parseOptionalInt(data['price']),
      description: (data['description'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name.trim(),
        'price': price,
        'description': description.trim(),
      };
}

class HallGalleryPhoto {
  const HallGalleryPhoto({
    required this.url,
    required this.category,
    this.ownerApproved = false,
  });

  final String url;
  final String category;
  final bool ownerApproved;

  factory HallGalleryPhoto.fromMap(Map<String, dynamic> data) {
    return HallGalleryPhoto(
      url: (data['url'] ?? '').toString(),
      category: (data['category'] ?? 'Other').toString(),
      ownerApproved: data['ownerApproved'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'url': url.trim(),
        'category': category,
        'ownerApproved': ownerApproved,
      };
}

class HallServiceItem {
  const HallServiceItem({
    required this.id,
    required this.category,
    required this.name,
    this.enabled = true,
    this.description = '',
    this.condition = '',
    this.ownerConfirmed = false,
  });

  final String id;
  final String category;
  final String name;
  final bool enabled;
  final String description;
  final String condition;
  final bool ownerConfirmed;

  static const categories = [
    'Wedding Events',
    'Decoration',
    'Catering',
    'Additional Facilities',
  ];

  static List<HallServiceItem> withEdenMarqueeDefaults(
    List<HallServiceItem> existing,
  ) {
    final remaining = {for (final item in existing) item.id: item};
    final complete = <HallServiceItem>[];
    for (final item in edenMarqueeDefaults()) {
      complete.add(remaining.remove(item.id) ?? item);
    }
    complete.addAll(remaining.values);
    return complete;
  }

  factory HallServiceItem.fromMap(Map<String, dynamic> data) {
    return HallServiceItem(
      id: (data['id'] ?? '').toString(),
      category: (data['category'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      enabled: data['enabled'] == true,
      description: (data['description'] ?? '').toString(),
      condition: (data['condition'] ?? '').toString(),
      ownerConfirmed: data['ownerConfirmed'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'category': category,
        'name': name,
        'enabled': enabled,
        'description': description.trim(),
        'condition': condition.trim(),
        'ownerConfirmed': ownerConfirmed,
      };

  HallServiceItem copyWith({
    bool? enabled,
    String? description,
    String? condition,
    bool? ownerConfirmed,
  }) {
    return HallServiceItem(
      id: id,
      category: category,
      name: name,
      enabled: enabled ?? this.enabled,
      description: description ?? this.description,
      condition: condition ?? this.condition,
      ownerConfirmed: ownerConfirmed ?? this.ownerConfirmed,
    );
  }

  static List<HallServiceItem> edenMarqueeDefaults() => const [
        HallServiceItem(
          id: 'wedding_reception',
          category: 'Wedding Events',
          name: 'Wedding Reception',
        ),
        HallServiceItem(
          id: 'barat',
          category: 'Wedding Events',
          name: 'Barat',
        ),
        HallServiceItem(
          id: 'walima',
          category: 'Wedding Events',
          name: 'Walima',
        ),
        HallServiceItem(
          id: 'mehndi',
          category: 'Wedding Events',
          name: 'Mehndi',
        ),
        HallServiceItem(
          id: 'engagement',
          category: 'Wedding Events',
          name: 'Engagement',
        ),
        HallServiceItem(
          id: 'bridal_shower',
          category: 'Wedding Events',
          name: 'Bridal Shower',
        ),
        HallServiceItem(
          id: 'baby_shower',
          category: 'Wedding Events',
          name: 'Baby Shower',
        ),
        HallServiceItem(
          id: 'family_functions',
          category: 'Wedding Events',
          name: 'Family Functions',
        ),
        HallServiceItem(
          id: 'anniversary_celebrations',
          category: 'Wedding Events',
          name: 'Anniversary Celebrations',
        ),
        HallServiceItem(
          id: 'wedding_stage_decoration',
          category: 'Decoration',
          name: 'Wedding Stage Decoration',
          condition: 'Availability depends on the decoration package.',
        ),
        HallServiceItem(
          id: 'floral_decoration',
          category: 'Decoration',
          name: 'Floral Decoration',
        ),
        HallServiceItem(
          id: 'theme_based_decoration',
          category: 'Decoration',
          name: 'Theme-Based Decoration',
        ),
        HallServiceItem(
          id: 'entrance_decoration',
          category: 'Decoration',
          name: 'Entrance Decoration',
        ),
        HallServiceItem(
          id: 'table_decoration',
          category: 'Decoration',
          name: 'Table Decoration',
        ),
        HallServiceItem(
          id: 'lighting_decoration',
          category: 'Decoration',
          name: 'Lighting Decoration',
        ),
        HallServiceItem(
          id: 'bridal_stage_setup',
          category: 'Decoration',
          name: 'Bridal Stage Setup',
          condition: 'Availability depends on the decoration package.',
        ),
        HallServiceItem(
          id: 'traditional_pakistani_decoration',
          category: 'Decoration',
          name: 'Traditional Pakistani Decoration',
        ),
        HallServiceItem(
          id: 'luxury_wedding_decoration',
          category: 'Decoration',
          name: 'Luxury Wedding Decoration',
        ),
        HallServiceItem(
          id: 'pakistani_traditional_food',
          category: 'Catering',
          name: 'Pakistani Traditional Food',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'bbq',
          category: 'Catering',
          name: 'BBQ',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'biryani',
          category: 'Catering',
          name: 'Biryani',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'pulao',
          category: 'Catering',
          name: 'Pulao',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'karahi',
          category: 'Catering',
          name: 'Karahi',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'qorma',
          category: 'Catering',
          name: 'Qorma',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'chinese_food',
          category: 'Catering',
          name: 'Chinese Food',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'continental_food',
          category: 'Catering',
          name: 'Continental Food',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'desserts',
          category: 'Catering',
          name: 'Desserts',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'sweets',
          category: 'Catering',
          name: 'Sweets',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'drinks',
          category: 'Catering',
          name: 'Drinks',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'buffet',
          category: 'Catering',
          name: 'Buffet',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'customized_menu',
          category: 'Catering',
          name: 'Customized Menu',
          condition: 'Availability depends on the selected menu.',
        ),
        HallServiceItem(
          id: 'indoor_hall',
          category: 'Additional Facilities',
          name: 'Indoor Hall',
        ),
        HallServiceItem(
          id: 'air_conditioning',
          category: 'Additional Facilities',
          name: 'Air Conditioning',
        ),
        HallServiceItem(
          id: 'parking',
          category: 'Additional Facilities',
          name: 'Parking',
        ),
        HallServiceItem(
          id: 'guest_seating',
          category: 'Additional Facilities',
          name: 'Guest Seating',
        ),
        HallServiceItem(
          id: 'stage_setup',
          category: 'Additional Facilities',
          name: 'Stage Setup',
          condition: 'Availability depends on the decoration package.',
        ),
        HallServiceItem(
          id: 'lighting',
          category: 'Additional Facilities',
          name: 'Lighting',
        ),
        HallServiceItem(
          id: 'sound_system',
          category: 'Additional Facilities',
          name: 'Sound System',
        ),
        HallServiceItem(
          id: 'photography_area',
          category: 'Additional Facilities',
          name: 'Photography Area',
        ),
        HallServiceItem(
          id: 'bridal_room',
          category: 'Additional Facilities',
          name: 'Bridal Room',
        ),
        HallServiceItem(
          id: 'family_seating',
          category: 'Additional Facilities',
          name: 'Family Seating',
        ),
      ];
}

class HallVerificationSection {
  const HallVerificationSection({
    this.status = 'not_submitted',
    this.ownerId = '',
    this.adminId = '',
    this.reason = '',
    this.ownerConfirmedAt,
    this.decidedAt,
  });

  static const statuses = {
    'not_submitted',
    'pending_owner_confirmation',
    'owner_confirmed',
    'admin_verification_pending',
    'verified',
    'rejected',
    'needs_correction',
    'pending_reconfirmation',
  };

  final String status;
  final String ownerId;
  final String adminId;
  final String reason;
  final DateTime? ownerConfirmedAt;
  final DateTime? decidedAt;

  factory HallVerificationSection.fromMap(Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    final status = (data['status'] ?? 'not_submitted').toString();
    return HallVerificationSection(
      status: statuses.contains(status) ? status : 'not_submitted',
      ownerId: (data['ownerId'] ?? '').toString(),
      adminId: (data['adminId'] ?? '').toString(),
      reason: (data['reason'] ?? '').toString(),
      ownerConfirmedAt: _parseDate(data['ownerConfirmedAt']),
      decidedAt: _parseDate(data['decidedAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'status': status,
        'ownerId': ownerId,
        'adminId': adminId,
        'reason': reason,
        'ownerConfirmedAt': ownerConfirmedAt == null
            ? null
            : Timestamp.fromDate(ownerConfirmedAt!),
        'decidedAt': decidedAt == null ? null : Timestamp.fromDate(decidedAt!),
      };

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}

class HallPricing {
  const HallPricing({
    this.perHeadCatering,
    this.hallRental,
    this.decoration,
    this.serviceCharges,
    this.taxCharges,
    this.advanceBooking,
    this.totalPackage,
    this.packages = const [],
  });

  final int? perHeadCatering;
  final int? hallRental;
  final int? decoration;
  final int? serviceCharges;
  final int? taxCharges;
  final int? advanceBooking;
  final int? totalPackage;
  final List<HallPackage> packages;

  factory HallPricing.fromMap(Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    final rawPackages = data['packages'];
    return HallPricing(
      perHeadCatering: _parseOptionalInt(data['perHeadCatering']),
      hallRental: _parseOptionalInt(data['hallRental']),
      decoration: _parseOptionalInt(data['decoration']),
      serviceCharges: _parseOptionalInt(data['serviceCharges']),
      taxCharges: _parseOptionalInt(data['taxCharges']),
      advanceBooking: _parseOptionalInt(data['advanceBooking']),
      totalPackage: _parseOptionalInt(data['totalPackage']),
      packages: rawPackages is List
          ? rawPackages
              .whereType<Map>()
              .map((item) => HallPackage.fromMap(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
    );
  }

  Map<String, dynamic> toMap() => {
        'perHeadCatering': perHeadCatering,
        'hallRental': hallRental,
        'decoration': decoration,
        'serviceCharges': serviceCharges,
        'taxCharges': taxCharges,
        'advanceBooking': advanceBooking,
        'totalPackage': totalPackage,
        'packages': packages.map((package) => package.toMap()).toList(),
      };

  bool get hasPrices =>
      perHeadCatering != null ||
      hallRental != null ||
      decoration != null ||
      serviceCharges != null ||
      taxCharges != null ||
      advanceBooking != null ||
      totalPackage != null ||
      packages.any((package) => package.price != null);
}

int? _parseOptionalInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

class HallProfile {
  const HallProfile({
    this.category = '',
    this.province = '',
    this.country = '',
    this.area = '',
    this.landmark = '',
    this.road = '',
    this.plusCode = '',
    this.phoneNumbers = const [],
    this.whatsappNumber = '',
    this.email = '',
    this.facebookUrl = '',
    this.tiktokUrl = '',
    this.venueListingUrl = '',
    this.publicLinksVerified = false,
    this.services = const [],
    this.serviceCatalog = const [],
    this.servicesVerified = false,
    this.verificationSections = const {},
    this.cancellationPolicy = '',
    this.pricing = const HallPricing(),
    this.minimumCapacity,
    this.maximumCapacity,
    this.numberOfHalls,
    this.indoorOutdoor = '',
    this.parkingAvailable,
    this.parkingCapacity,
    this.airConditioning,
    this.stageAvailable,
    this.stageAvailabilityNote = '',
    this.cateringAvailable,
    this.cateringAvailabilityNote = '',
    this.decorationAvailable,
    this.eventTypes = const [],
    this.openingHours = '',
    this.gallery = const [],
    this.contactVerified = false,
    this.venueDetailsVerified = false,
  });

  final String category;
  final String province;
  final String country;
  final String area;
  final String landmark;
  final String road;
  final String plusCode;
  final List<String> phoneNumbers;
  final String whatsappNumber;
  final String email;
  final String facebookUrl;
  final String tiktokUrl;
  final String venueListingUrl;
  final bool publicLinksVerified;
  final List<String> services;
  final List<HallServiceItem> serviceCatalog;
  final bool servicesVerified;
  final Map<String, HallVerificationSection> verificationSections;
  final String cancellationPolicy;
  final HallPricing pricing;
  final int? minimumCapacity;
  final int? maximumCapacity;
  final int? numberOfHalls;
  final String indoorOutdoor;
  final bool? parkingAvailable;
  final int? parkingCapacity;
  final bool? airConditioning;
  final bool? stageAvailable;
  final String stageAvailabilityNote;
  final bool? cateringAvailable;
  final String cateringAvailabilityNote;
  final bool? decorationAvailable;
  final List<String> eventTypes;
  final String openingHours;
  final List<HallGalleryPhoto> gallery;
  final bool contactVerified;
  final bool venueDetailsVerified;

  factory HallProfile.fromMap(Map<String, dynamic>? map) {
    final data = map ?? const <String, dynamic>{};
    final rawGallery = data['gallery'];
    final rawServiceCatalog = data['serviceCatalog'];
    final rawVerification = data['verificationSections'];
    return HallProfile(
      category: (data['category'] ?? '').toString(),
      province: (data['province'] ?? '').toString(),
      country: (data['country'] ?? '').toString(),
      area: (data['area'] ?? '').toString(),
      landmark: (data['landmark'] ?? '').toString(),
      road: (data['road'] ?? '').toString(),
      plusCode: (data['plusCode'] ?? '').toString(),
      phoneNumbers: _stringList(data['phoneNumbers']),
      whatsappNumber: (data['whatsappNumber'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      facebookUrl: (data['facebookUrl'] ?? '').toString(),
      tiktokUrl: (data['tiktokUrl'] ?? '').toString(),
      venueListingUrl: (data['venueListingUrl'] ?? '').toString(),
      publicLinksVerified: data['publicLinksVerified'] == true,
      services: _stringList(data['services']),
      serviceCatalog: rawServiceCatalog is List
          ? rawServiceCatalog
              .whereType<Map>()
              .map((item) => HallServiceItem.fromMap(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
      servicesVerified: data['servicesVerified'] == true,
      verificationSections: rawVerification is Map
          ? rawVerification.map(
              (key, value) => MapEntry(
                key.toString(),
                HallVerificationSection.fromMap(
                  value is Map ? Map<String, dynamic>.from(value) : null,
                ),
              ),
            )
          : const {},
      cancellationPolicy: (data['cancellationPolicy'] ?? '').toString(),
      pricing: HallPricing.fromMap(
        data['pricing'] is Map
            ? Map<String, dynamic>.from(data['pricing'] as Map)
            : null,
      ),
      minimumCapacity: _optionalInt(data['minimumCapacity']),
      maximumCapacity: _optionalInt(data['maximumCapacity']),
      numberOfHalls: _optionalInt(data['numberOfHalls']),
      indoorOutdoor: (data['indoorOutdoor'] ?? '').toString(),
      parkingAvailable: _optionalBool(data['parkingAvailable']),
      parkingCapacity: _optionalInt(data['parkingCapacity']),
      airConditioning: _optionalBool(data['airConditioning']),
      stageAvailable: _optionalBool(data['stageAvailable']),
      stageAvailabilityNote: (data['stageAvailabilityNote'] ?? '').toString(),
      cateringAvailable: _optionalBool(data['cateringAvailable']),
      cateringAvailabilityNote:
          (data['cateringAvailabilityNote'] ?? '').toString(),
      decorationAvailable: _optionalBool(data['decorationAvailable']),
      eventTypes: _stringList(data['eventTypes']),
      openingHours: (data['openingHours'] ?? '').toString(),
      gallery: rawGallery is List
          ? rawGallery
              .whereType<Map>()
              .map((item) => HallGalleryPhoto.fromMap(
                    Map<String, dynamic>.from(item),
                  ))
              .toList()
          : const [],
      contactVerified: data['contactVerified'] == true,
      venueDetailsVerified: data['venueDetailsVerified'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'category': category.trim(),
        'province': province.trim(),
        'country': country.trim(),
        'area': area.trim(),
        'landmark': landmark.trim(),
        'road': road.trim(),
        'plusCode': plusCode.trim(),
        'phoneNumbers': phoneNumbers.map((phone) => phone.trim()).toList(),
        'whatsappNumber': whatsappNumber.trim(),
        'email': email.trim(),
        'facebookUrl': facebookUrl.trim(),
        'tiktokUrl': tiktokUrl.trim(),
        'venueListingUrl': venueListingUrl.trim(),
        'publicLinksVerified': publicLinksVerified,
        'services': services.map((service) => service.trim()).toList(),
        'serviceCatalog':
            serviceCatalog.map((service) => service.toMap()).toList(),
        'servicesVerified': servicesVerified,
        'verificationSections': verificationSections.map(
          (key, value) => MapEntry(key, value.toMap()),
        ),
        'cancellationPolicy': cancellationPolicy.trim(),
        'pricing': pricing.toMap(),
        'minimumCapacity': minimumCapacity,
        'maximumCapacity': maximumCapacity,
        'numberOfHalls': numberOfHalls,
        'indoorOutdoor': indoorOutdoor.trim(),
        'parkingAvailable': parkingAvailable,
        'parkingCapacity': parkingCapacity,
        'airConditioning': airConditioning,
        'stageAvailable': stageAvailable,
        'stageAvailabilityNote': stageAvailabilityNote.trim(),
        'cateringAvailable': cateringAvailable,
        'cateringAvailabilityNote': cateringAvailabilityNote.trim(),
        'decorationAvailable': decorationAvailable,
        'eventTypes': eventTypes.map((event) => event.trim()).toList(),
        'openingHours': openingHours.trim(),
        'gallery': gallery.map((photo) => photo.toMap()).toList(),
        'contactVerified': contactVerified,
        'venueDetailsVerified': venueDetailsVerified,
      };

  HallProfile copyWith({
    String? category,
    String? province,
    String? country,
    String? area,
    String? landmark,
    String? road,
    String? plusCode,
    List<String>? phoneNumbers,
    String? whatsappNumber,
    String? email,
    String? facebookUrl,
    String? tiktokUrl,
    String? venueListingUrl,
    bool? publicLinksVerified,
    List<String>? services,
    List<HallServiceItem>? serviceCatalog,
    bool? servicesVerified,
    Map<String, HallVerificationSection>? verificationSections,
    String? cancellationPolicy,
    HallPricing? pricing,
    int? minimumCapacity,
    int? maximumCapacity,
    int? numberOfHalls,
    String? indoorOutdoor,
    bool? parkingAvailable,
    int? parkingCapacity,
    bool? airConditioning,
    bool? stageAvailable,
    String? stageAvailabilityNote,
    bool? cateringAvailable,
    String? cateringAvailabilityNote,
    bool? decorationAvailable,
    List<String>? eventTypes,
    String? openingHours,
    List<HallGalleryPhoto>? gallery,
    bool? contactVerified,
    bool? venueDetailsVerified,
  }) {
    return HallProfile(
      category: category ?? this.category,
      province: province ?? this.province,
      country: country ?? this.country,
      area: area ?? this.area,
      landmark: landmark ?? this.landmark,
      road: road ?? this.road,
      plusCode: plusCode ?? this.plusCode,
      phoneNumbers: phoneNumbers ?? this.phoneNumbers,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      email: email ?? this.email,
      facebookUrl: facebookUrl ?? this.facebookUrl,
      tiktokUrl: tiktokUrl ?? this.tiktokUrl,
      venueListingUrl: venueListingUrl ?? this.venueListingUrl,
      publicLinksVerified: publicLinksVerified ?? this.publicLinksVerified,
      services: services ?? this.services,
      serviceCatalog: serviceCatalog ?? this.serviceCatalog,
      servicesVerified: servicesVerified ?? this.servicesVerified,
      verificationSections: verificationSections ?? this.verificationSections,
      cancellationPolicy: cancellationPolicy ?? this.cancellationPolicy,
      pricing: pricing ?? this.pricing,
      minimumCapacity: minimumCapacity ?? this.minimumCapacity,
      maximumCapacity: maximumCapacity ?? this.maximumCapacity,
      numberOfHalls: numberOfHalls ?? this.numberOfHalls,
      indoorOutdoor: indoorOutdoor ?? this.indoorOutdoor,
      parkingAvailable: parkingAvailable ?? this.parkingAvailable,
      parkingCapacity: parkingCapacity ?? this.parkingCapacity,
      airConditioning: airConditioning ?? this.airConditioning,
      stageAvailable: stageAvailable ?? this.stageAvailable,
      stageAvailabilityNote:
          stageAvailabilityNote ?? this.stageAvailabilityNote,
      cateringAvailable: cateringAvailable ?? this.cateringAvailable,
      cateringAvailabilityNote:
          cateringAvailabilityNote ?? this.cateringAvailabilityNote,
      decorationAvailable: decorationAvailable ?? this.decorationAvailable,
      eventTypes: eventTypes ?? this.eventTypes,
      openingHours: openingHours ?? this.openingHours,
      gallery: gallery ?? this.gallery,
      contactVerified: contactVerified ?? this.contactVerified,
      venueDetailsVerified: venueDetailsVerified ?? this.venueDetailsVerified,
    );
  }

  HallProfile withPendingEdenMarqueeDetails() {
    if (venueDetailsVerified) return this;
    final defaults = HallProfile.edenMarqueeDraft();
    return copyWith(
      minimumCapacity: minimumCapacity ?? defaults.minimumCapacity,
      maximumCapacity: maximumCapacity ?? defaults.maximumCapacity,
      numberOfHalls: numberOfHalls ?? defaults.numberOfHalls,
      indoorOutdoor:
          indoorOutdoor.trim().isEmpty ? defaults.indoorOutdoor : indoorOutdoor,
      parkingAvailable: parkingAvailable ?? defaults.parkingAvailable,
      parkingCapacity: parkingCapacity ?? defaults.parkingCapacity,
      airConditioning: airConditioning ?? defaults.airConditioning,
      stageAvailabilityNote: stageAvailabilityNote.trim().isEmpty
          ? defaults.stageAvailabilityNote
          : stageAvailabilityNote,
      cateringAvailabilityNote: cateringAvailabilityNote.trim().isEmpty
          ? defaults.cateringAvailabilityNote
          : cateringAvailabilityNote,
      openingHours:
          openingHours.trim().isEmpty ? defaults.openingHours : openingHours,
    );
  }

  static HallProfile edenMarqueeDraft() => const HallProfile(
        category: 'Wedding & Event Hall',
        province: 'Khyber Pakhtunkhwa',
        country: 'Pakistan',
        area: 'Pakha Ghulam',
        landmark: 'Kabootar Chowk',
        road: 'Peshawar Ring Road',
        plusCode: '2JJ5+MF6',
        facebookUrl: 'https://www.facebook.com/p/Eden-Marquee-61555957401072/',
        tiktokUrl: 'https://www.tiktok.com/@eden.marquee',
        venueListingUrl:
            'https://weddme.pk/vendors/marriage-halls/eden-marquee-peshawar',
        services: [
          'Wedding Reception',
          'Barat Ceremony',
          'Walima Ceremony',
          'Mehndi Events',
          'Engagement Functions',
          'Family Events',
          'Wedding Stage Decoration',
          'Themed Event Decoration',
          'Catering Services',
        ],
        eventTypes: [
          'Wedding Reception',
          'Barat Ceremony',
          'Walima Ceremony',
          'Mehndi Events',
          'Engagement Functions',
          'Family Events',
        ],
        minimumCapacity: 100,
        maximumCapacity: 300,
        numberOfHalls: 2,
        indoorOutdoor: 'Indoor Only',
        parkingAvailable: true,
        parkingCapacity: 150,
        airConditioning: true,
        stageAvailabilityNote: 'Available depending on decoration package',
        cateringAvailabilityNote: 'Available depending on selected menu',
        openingHours: '10:00 AM – 10:00 PM',
        venueDetailsVerified: false,
      );

  static List<String> _stringList(dynamic value) {
    if (value is! Iterable) return const [];
    return value.map((item) => item.toString()).toList();
  }

  static int? _optionalInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  static bool? _optionalBool(dynamic value) => value is bool ? value : null;
}
