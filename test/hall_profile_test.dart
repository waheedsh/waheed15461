import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/models/hall_model.dart';
import 'package:smart_wedding_hall/models/hall_profile.dart';

void main() {
  test('Eden Marquee draft contains supplied details without invented facts',
      () {
    final profile = HallProfile.edenMarqueeDraft();

    expect(profile.category, 'Wedding & Event Hall');
    expect(profile.province, 'Khyber Pakhtunkhwa');
    expect(profile.country, 'Pakistan');
    expect(profile.area, 'Pakha Ghulam');
    expect(profile.landmark, 'Kabootar Chowk');
    expect(profile.road, 'Peshawar Ring Road');
    expect(profile.plusCode, '2JJ5+MF6');
    expect(profile.servicesVerified, isFalse);
    expect(profile.services, contains('Wedding Stage Decoration'));
    expect(profile.serviceCatalog, isEmpty);
    expect(profile.pricing.hasPrices, isFalse);
    expect(profile.minimumCapacity, 100);
    expect(profile.maximumCapacity, 300);
    expect(profile.numberOfHalls, 2);
    expect(profile.indoorOutdoor, 'Indoor Only');
    expect(profile.parkingAvailable, isTrue);
    expect(profile.parkingCapacity, 150);
    expect(profile.airConditioning, isTrue);
    expect(
      profile.stageAvailabilityNote,
      'Available depending on decoration package',
    );
    expect(
      profile.cateringAvailabilityNote,
      'Available depending on selected menu',
    );
    expect(profile.openingHours, '10:00 AM – 10:00 PM');
    expect(profile.venueDetailsVerified, isFalse);
    expect(profile.gallery, isEmpty);
    expect(profile.phoneNumbers, isEmpty);
    expect(profile.whatsappNumber, isEmpty);
    expect(profile.email, isEmpty);
    expect(profile.contactVerified, isFalse);
    expect(profile.publicLinksVerified, isFalse);
  });

  test('pending Eden details fill missing fields without replacing saved data',
      () {
    final profile =
        HallProfile(area: 'Owner-entered area').withPendingEdenMarqueeDetails();

    expect(profile.minimumCapacity, 100);
    expect(profile.maximumCapacity, 300);
    expect(profile.numberOfHalls, 2);
    expect(profile.parkingCapacity, 150);
    expect(profile.area, 'Owner-entered area');
    expect(profile.venueDetailsVerified, isFalse);
  });

  test('Eden catalogue starts enabled but never Owner-confirmed', () {
    final catalog = HallServiceItem.edenMarqueeDefaults();

    expect(catalog, hasLength(41));
    expect(
      catalog.map((service) => service.category).toSet(),
      containsAll(HallServiceItem.categories),
    );
    expect(catalog.every((service) => service.enabled), isTrue);
    expect(catalog.every((service) => !service.ownerConfirmed), isTrue);
    expect(
      catalog.where((service) => service.category == 'Catering').every(
          (service) =>
              service.condition ==
              'Availability depends on the selected menu.'),
      isTrue,
    );
  });

  test('complete Eden catalogue preserves existing Owner selections', () {
    final catalog = HallServiceItem.withEdenMarqueeDefaults([
      const HallServiceItem(
        id: 'wedding_reception',
        category: 'Wedding Events',
        name: 'Wedding Reception',
        enabled: false,
      ),
    ]);

    expect(catalog, hasLength(41));
    expect(catalog.first.id, 'wedding_reception');
    expect(catalog.first.enabled, isFalse);
    expect(catalog.last.ownerConfirmed, isFalse);
  });

  test('confirmed venue details are not replaced with the Eden draft', () {
    final profile = HallProfile(
      area: 'Owner-entered area',
      venueDetailsVerified: true,
    ).withPendingEdenMarqueeDetails();

    expect(profile.minimumCapacity, isNull);
    expect(profile.area, 'Owner-entered area');
    expect(profile.venueDetailsVerified, isTrue);
  });

  test('pending Eden capacity is not treated as confirmed for booking', () {
    expect(
      HallModel.hasPendingEdenVenueDetails(
        name: 'Eden Marquee',
        city: 'Peshawar',
        location: '',
        plusCode: '',
        venueDetailsVerified: false,
      ),
      isTrue,
    );
    expect(
      HallModel.hasPendingEdenVenueDetails(
        name: 'Other Hall',
        city: 'Peshawar',
        location: '',
        plusCode: '',
        venueDetailsVerified: false,
      ),
      isFalse,
    );
    expect(
      HallModel.hasPendingEdenVenueDetails(
        name: 'Eden Marquee',
        city: 'Peshawar',
        location: '',
        plusCode: '',
        venueDetailsVerified: true,
      ),
      isFalse,
    );
  });

  test('profile serialization preserves owner-set pricing and approved photos',
      () {
    final profile = HallProfile(
      services: const ['Wedding Reception'],
      servicesVerified: true,
      serviceCatalog: const [
        HallServiceItem(
          id: 'wedding_reception',
          category: 'Wedding Events',
          name: 'Wedding Reception',
          enabled: true,
          description: 'Reception setup',
          ownerConfirmed: true,
        ),
      ],
      pricing: const HallPricing(
        perHeadCatering: 2500,
        hallRental: 100000,
        packages: [
          HallPackage(
            name: 'Owner confirmed package',
            price: 250000,
            description: 'Owner-entered package details',
          ),
        ],
      ),
      maximumCapacity: 400,
      parkingCapacity: 150,
      venueDetailsVerified: true,
      gallery: const [
        HallGalleryPhoto(
          url: 'https://example.test/venue.jpg',
          category: 'Exterior',
          ownerApproved: true,
        ),
      ],
    );

    final restored = HallProfile.fromMap(profile.toMap());

    expect(restored.servicesVerified, isTrue);
    expect(restored.serviceCatalog.single.ownerConfirmed, isTrue);
    expect(restored.serviceCatalog.single.description, 'Reception setup');
    expect(restored.pricing.perHeadCatering, 2500);
    expect(restored.pricing.hallRental, 100000);
    expect(restored.pricing.packages.single.name, 'Owner confirmed package');
    expect(restored.maximumCapacity, 400);
    expect(restored.parkingCapacity, 150);
    expect(restored.venueDetailsVerified, isTrue);
    expect(restored.gallery.single.ownerApproved, isTrue);
  });
}
