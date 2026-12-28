import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/services/hall_service.dart';

void main() {
  test('normalizes a local Pakistani number to +92 format', () {
    expect(
      HallService.normalizeWhatsappNumber('03339674325'),
      '+923339674325',
    );
  });

  test('accepts formatted Pakistani numbers and international prefixes', () {
    expect(
      HallService.normalizeWhatsappNumber('0333 967-4325'),
      '+923339674325',
    );
    expect(
      HallService.normalizeWhatsappNumber('+92 333 967 4325'),
      '+923339674325',
    );
    expect(
      HallService.normalizeWhatsappNumber('0092 333 967 4325'),
      '+923339674325',
    );
  });

  test('accepts international UAE numbers without forcing a Pakistan code', () {
    expect(
      HallService.normalizeWhatsappNumber('+971 50 123 4567'),
      '+971501234567',
    );
    expect(
      HallService.normalizeWhatsappNumber('[+971] (50) 123-4567'),
      '+971501234567',
    );
  });

  test('rejects invalid numbers instead of saving them', () {
    expect(
      () => HallService.normalizeWhatsappNumber('12345'),
      throwsArgumentError,
    );
  });
}
