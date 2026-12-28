import 'dart:async';
import 'dart:developer' as developer;

Future<T> awaitStorageUpload<T>({
  required Future<T> upload,
  required Future<bool> Function() cancel,
  Duration timeout = const Duration(seconds: 90),
  Duration cancelTimeout = const Duration(seconds: 8),
}) {
  return upload.timeout(
    timeout,
    onTimeout: () async {
      try {
        final cancelled = await cancel().timeout(cancelTimeout);
        if (!cancelled) {
          developer.log(
            'Firebase Storage upload could not be cancelled after timeout.',
            name: 'PaymentUpload',
          );
        }
      } catch (error, stackTrace) {
        developer.log(
          'Firebase Storage upload cancellation failed after timeout.',
          name: 'PaymentUpload',
          error: error,
          stackTrace: stackTrace,
        );
      }
      throw TimeoutException(
        'Payment proof upload timed out. Check your connection and try again.',
        timeout,
      );
    },
  );
}
