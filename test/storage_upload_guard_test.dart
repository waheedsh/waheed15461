import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smart_wedding_hall/utils/storage_upload_guard.dart';

void main() {
  test('returns when the Storage upload completes', () async {
    final result = await awaitStorageUpload<int>(
      upload: Future<int>.value(5),
      cancel: () async => false,
    );

    expect(result, 5);
  });

  test('cancels a Storage upload that exceeds its timeout', () async {
    final upload = Completer<int>();
    var cancelled = false;

    await expectLater(
      awaitStorageUpload<int>(
        upload: upload.future,
        cancel: () async {
          cancelled = true;
          return true;
        },
        timeout: const Duration(milliseconds: 10),
        cancelTimeout: const Duration(milliseconds: 10),
      ),
      throwsA(isA<TimeoutException>()),
    );

    expect(cancelled, isTrue);
  });
}
