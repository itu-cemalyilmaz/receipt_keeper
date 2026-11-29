import '../entities/receipt.dart';

/// Contract for scheduling, cancelling, and handling taps on local
/// warranty-expiry notifications.
abstract interface class NotificationScheduler {
  /// Initializes platform notification channels and timezone metadata.
  Future<void> initialize();

  /// Requests OS notification permissions where applicable.
  Future<bool> requestPermissions();

  /// Emits receipt IDs whenever the user taps a warranty reminder notification
  /// while the app is running or resumed.
  Stream<String> get notificationTaps;

  /// Returns the receipt ID if the application was cold-launched by tapping a
  /// warranty notification, or `null` otherwise.
  Future<String?> getInitialNotificationReceiptId();

  /// Schedules reminders for [receipt] at each offset in [leadDays] prior to
  /// `receipt.expiryDate`, skipping any reminder timestamp already in the past.
  Future<void> scheduleExpiryReminders(
    Receipt receipt, {
    List<int> leadDays = const [30, 7, 1],
  });

  /// Cancels any scheduled reminders associated with [receiptId].
  Future<void> cancelReminders(
    String receiptId, {
    List<int> leadDays = const [30, 7, 1],
  });
}
