import 'package:meta/meta.dart';

/// Categorized lifecycle state of a receipt's warranty period.
enum WarrantyState { active, expiringSoon, expired }

/// Immutable snapshot describing a receipt's warranty status relative to a
/// reference calendar date.
@immutable
class WarrantyStatus {
  const WarrantyStatus({
    required this.expiryDate,
    required this.daysRemaining,
    required this.state,
  });

  /// Calendar date (midnight) on which warranty coverage expires.
  final DateTime expiryDate;

  /// Whole calendar days remaining until [expiryDate] (0 on expiry day,
  /// negative once expired).
  final int daysRemaining;

  /// High-level status bucket.
  final WarrantyState state;

  bool get isExpired => state == WarrantyState.expired;
  bool get isExpiringSoon => state == WarrantyState.expiringSoon;
  bool get isActive => state == WarrantyState.active;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WarrantyStatus &&
          expiryDate == other.expiryDate &&
          daysRemaining == other.daysRemaining &&
          state == other.state;

  @override
  int get hashCode => Object.hash(expiryDate, daysRemaining, state);

  @override
  String toString() =>
      'WarrantyStatus(expiryDate: $expiryDate, daysRemaining: $daysRemaining, state: $state)';
}
