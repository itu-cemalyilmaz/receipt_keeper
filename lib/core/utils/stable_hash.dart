import 'dart:convert';

/// Computes a deterministic 31-bit non-negative notification identifier using
/// FNV-1a hashing over the receipt UUID and reminder lead-day tier.
///
/// Unlike Dart's `String.hashCode`, FNV-1a is guaranteed stable across Dart VM
/// restarts, platforms, and architectures, making reminder cancellation and
/// rescheduling reliable on Android and iOS.
int stableNotificationId(String receiptId, {int tierOffset = 0}) {
  const int fnvOffsetBasis = 0x811c9dc5;
  const int fnvPrime = 0x01000193;

  final bytes = utf8.encode('$receiptId::$tierOffset');
  var hash = fnvOffsetBasis;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * fnvPrime) & 0xffffffff;
  }

  // Mask to signed 31-bit integer required by Android NotificationManager.
  final positiveId = hash & 0x7fffffff;
  return positiveId == 0 ? 1 : positiveId;
}
