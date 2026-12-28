import 'package:flutter_test/flutter_test.dart';

import 'package:smart_wedding_hall/utils/hall_image_resolver.dart';

void main() {
  test('uses approved local images including the supplied Eden exterior', () {
    expect(
      resolveHallImage('Anfal Marriage Hall'),
      'assets/images/halls/anfal_hall.webp',
    );
    expect(
      resolveHallImage('EDEN MARQUEE'),
      'assets/images/halls/eden_marquee_exterior.png',
    );
    expect(
      resolveHallImage('Samana Wedding Hall'),
      'assets/images/halls/samana_hall.webp',
    );
  });

  test('preserves Firebase image URLs for other halls', () {
    expect(
      resolveHallImage('Other Hall',
          imageUrl: ' https://example.com/hall.jpg '),
      'https://example.com/hall.jpg',
    );
  });

  test('prefers the saved Firebase image for halls with local fallbacks', () {
    expect(
      resolveHallImage(
        'Anfal Marriage Hall',
        imageUrl: ' https://firebasestorage.googleapis.com/hall.jpg ',
      ),
      'https://firebasestorage.googleapis.com/hall.jpg',
    );
  });
}
