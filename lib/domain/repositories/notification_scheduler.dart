import '../entities/receipt.dart';

/// Contract for scheduling and cancelling local warranty-expiry notifications.
abstract interface class NotificationScheduler {
  /// Initializes platform notification channels and timezone metadata.
  Future<void> initialize();

  /// Requests OS notification permissions where applicable.
  Future<bool> requestPermissions();

  /// Schedules reminders for [receipt] at each offset in [leadDays] prior to
  /// `receipt.expiryDate`, skipping any reminder timestamp already in the past.
  Future<void> scheduleExpiryReminders(
    Receipt receipt, {
    List<int> leadDays = const [7],
  });

  /// Cancels any scheduled reminders associated with [receiptId].
  Future<void> cancelReminders(
    String receiptId, {
    List<int> leadDays = const [30, 7, 1],
  });
}
