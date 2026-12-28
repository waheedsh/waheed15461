import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/hall_image_resolver.dart';
import 'hall_profile.dart';

class HallModel {
  final String id;
  final String ownerId;
  final String name;
  final String location;
  final String city;
  final String description;
  final String imageUrl;
  final int capacity;
  final int price;
  final double rating;
  final int reviewCount;
  final bool isVerified;
  final bool isActive;
  final bool isDeleted;
  final HallProfile profile;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const HallModel({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.location,
    required this.city,
    required this.description,
    required this.imageUrl,
    required this.capacity,
    required this.price,
    required this.rating,
    this.reviewCount = 0,
    this.isVerified = false,
    required this.isActive,
    this.isDeleted = false,
    this.profile = const HallProfile(),
    this.createdAt,
    this.updatedAt,
  });

  // ============================================================
  // FIRESTORE → HALL MODEL
  // ============================================================

  factory HallModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? {};
    final name = data['name']?.toString() ?? 'Unnamed Hall';
    final rawProfile = data['profile'];
    final hasProfile = rawProfile is Map;
    final storedCity = data['city']?.toString() ?? '';
    final storedLocation = data['location']?.toString() ?? '';
    final storedPlusCode =
        hasProfile ? rawProfile['plusCode']?.toString() ?? '' : '';
    final isEdenMarquee = isEdenMarqueeRecord(
      name: name,
      city: storedCity,
      location: storedLocation,
      plusCode: storedPlusCode,
    );
    const edenLocation =
        'Peshawar Ring Road, near Kabootar Chowk, Pakha Ghulam, Peshawar, Khyber Pakhtunkhwa, Pakistan';
    const edenDescription =
        'Eden Marquee is a wedding and event venue located on Peshawar Ring Road near Kabootar Chowk, Pakha Ghulam, Peshawar. The venue offers wedding event hosting, themed decorations, wedding stage decoration, catering services and family event hosting. Service details are pending confirmation by hall management.';
    final storedDescription = data['description']?.toString() ?? '';
    final storedProfile = hasProfile
        ? HallProfile.fromMap(Map<String, dynamic>.from(rawProfile))
        : const HallProfile();
    final profile = isEdenMarquee
        ? hasProfile
            ? storedProfile.withPendingEdenMarqueeDetails()
            : HallProfile.edenMarqueeDraft()
        : storedProfile;
    final approvedEdenPhotos = profile.gallery
        .where((photo) => photo.ownerApproved && photo.url.trim().isNotEmpty)
        .toList();
    final imageUrl = isEdenMarquee
        ? approvedEdenPhotos.isEmpty
            ? resolveHallImage(name)
            : approvedEdenPhotos.first.url
        : data['imageUrl']?.toString() ?? '';

    return HallModel(
      id: document.id,
      ownerId: data['ownerId']?.toString() ?? '',
      name: name,
      location: (data['location']?.toString().trim().isNotEmpty ?? false)
          ? data['location'].toString()
          : isEdenMarquee
              ? edenLocation
              : '',
      city: storedCity.trim().isNotEmpty
          ? storedCity
          : isEdenMarquee
              ? 'Peshawar'
              : '',
      description:
          isEdenMarquee && !hasProfile ? edenDescription : storedDescription,
      imageUrl: imageUrl,
      capacity: _toInt(data['capacity']),
      price: _toInt(data['price']),
      rating: _toDouble(data['rating']),
      reviewCount: _toInt(data['reviewCount']),
      isVerified: data['isVerified'] == true &&
          const [
            'basicInfo',
            'venueDetails',
            'services',
            'pricing',
            'gallery',
          ].every(
            (section) =>
                profile.verificationSections[section]?.status == 'verified',
          ),
      isActive: data['isActive'] == true,
      isDeleted: data['isDeleted'] == true,
      profile: profile,
      createdAt: _toDateTime(data['createdAt']),
      updatedAt: _toDateTime(data['updatedAt']),
    );
  }

  static bool isEdenMarqueeRecord({
    required String name,
    required String city,
    required String location,
    required String plusCode,
  }) {
    return name.trim().toLowerCase() == 'eden marquee' &&
        (city.trim().toLowerCase() == 'peshawar' ||
            location.toLowerCase().contains('peshawar') ||
            plusCode.trim().toUpperCase() == '2JJ5+MF6');
  }

  static bool hasPendingEdenVenueDetails({
    required String name,
    required String city,
    required String location,
    required String plusCode,
    required bool venueDetailsVerified,
  }) {
    return isEdenMarqueeRecord(
          name: name,
          city: city,
          location: location,
          plusCode: plusCode,
        ) &&
        !venueDetailsVerified;
  }

  // ============================================================
  // HALL MODEL → FIRESTORE
  // ============================================================

  Map<String, dynamic> toMap() {
    return {
      'ownerId': ownerId,
      'name': name,
      'location': location,
      'city': city,
      'description': description,
      'imageUrl': imageUrl,
      'ownerWhatsapp': '',
      'capacity': capacity,
      'price': price,
      'rating': rating,
      'profile': profile.toMap(),
      'isActive': isActive,
      'isDeleted': isDeleted,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': updatedAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt!),
    };
  }

  // ============================================================
  // HELPERS
  // ============================================================

  static int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is double) {
      return value.toInt();
    }

    if (value is String) {
      return int.tryParse(value) ?? 0;
    }

    return 0;
  }

  static double _toDouble(dynamic value) {
    if (value is double) {
      return value;
    }

    if (value is int) {
      return value.toDouble();
    }

    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }

    return 0.0;
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }
}
