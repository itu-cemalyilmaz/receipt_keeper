import '../entities/warranty_status.dart';

/// Pure-Dart calendar arithmetic for warranty expiration and remaining-day
/// evaluation.
///
/// Handles month-end clamping (e.g., Jan 31 + 1 month -> Feb 28/29), leap
/// years (e.g., Feb 29, 2024 + 12 months -> Feb 28, 2025), and DST-safe day
/// differences via UTC midnight normalization.
abstract final class WarrantyCalculator {
  /// Default number of days before expiration considered "expiring soon".
  static const int defaultExpiringSoonThresholdDays = 30;

  /// Strips the time-of-day component, returning local midnight.
  static DateTime dateOnly(DateTime dateTime) =>
      DateTime(dateTime.year, dateTime.month, dateTime.day);

  /// Adds [months] calendar months to [date], clamping the day of month to the
  /// final valid day of the destination month rather than overflowing.
  static DateTime addMonths(DateTime date, int months) {
    final zeroBasedMonth = (date.month - 1) + months;
    // Use floor division (not truncating ~/) so negative month offsets pair
    // correctly with Dart's non-negative Euclidean % operator.
    final yearDelta = zeroBasedMonth >= 0
        ? zeroBasedMonth ~/ 12
        : -((-zeroBasedMonth + 11) ~/ 12);
    final targetYear = date.year + yearDelta;
    final targetMonth = (zeroBasedMonth % 12) + 1;
    final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final clampedDay = date.day > lastDayOfTargetMonth
        ? lastDayOfTargetMonth
        : date.day;
    return DateTime(targetYear, targetMonth, clampedDay);
  }

  /// Computes whole calendar days between two dates using UTC midnight so
  /// daylight-saving transitions never cause off-by-one errors.
  static int calendarDaysBetween(DateTime from, DateTime to) {
    final fromUtc = DateTime.utc(from.year, from.month, from.day);
    final toUtc = DateTime.utc(to.year, to.month, to.day);
    return toUtc.difference(fromUtc).inDays;
  }

  /// Evaluates warranty status directly from a precomputed [expiryDate]
  /// without recomputing calendar month addition.
  static WarrantyStatus evaluateExpiry({
    required DateTime expiryDate,
    DateTime? referenceDate,
    int expiringSoonThresholdDays = defaultExpiringSoonThresholdDays,
  }) {
    final today = referenceDate != null
        ? dateOnly(referenceDate)
        : dateOnly(DateTime.now());
    final daysRemaining = calendarDaysBetween(today, expiryDate);

    final WarrantyState state;
    if (daysRemaining < 0) {
      state = WarrantyState.expired;
    } else if (daysRemaining <= expiringSoonThresholdDays) {
      state = WarrantyState.expiringSoon;
    } else {
      state = WarrantyState.active;
    }

    return WarrantyStatus(
      expiryDate: expiryDate,
      daysRemaining: daysRemaining,
      state: state,
    );
  }

  /// Evaluates warranty status for a receipt as of [referenceDate] (defaults
  /// to today).
  static WarrantyStatus evaluate({
    required DateTime purchaseDate,
    required int warrantyMonths,
    DateTime? referenceDate,
    int expiringSoonThresholdDays = defaultExpiringSoonThresholdDays,
  }) {
    return evaluateExpiry(
      expiryDate: addMonths(purchaseDate, warrantyMonths),
      referenceDate: referenceDate,
      expiringSoonThresholdDays: expiringSoonThresholdDays,
    );
  }
}
