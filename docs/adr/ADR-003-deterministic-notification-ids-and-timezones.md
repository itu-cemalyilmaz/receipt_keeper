# ADR-003: Deterministic Notification IDs and Timezone-Aware Scheduling

- **Status:** Accepted
- **Date:** 2026-11-30

## Context
The initial prototype derived Android notification IDs via `receipt.id.hashCode`, omitted `tz.setLocalLocation(...)` (defaulting to UTC), lacked a past-date guard (crashing `zonedSchedule` on already-expired receipts), and omitted Android 13+ / boot receiver declarations.

## Decision
1. **Deterministic 31-bit FNV-1a Notification IDs (`stableNotificationId`):** Derive non-negative 31-bit signed integers from UTF-8 bytes of `'$receiptId::$tierOffset'`. Unlike `String.hashCode`, FNV-1a is stable across Dart VM restarts and platforms, making cancellation and rescheduling across multi-tier reminders (`30d`, `7d`, `1d`) reliable.
2. **IANA Device Timezone Configuration:** Resolve the device timezone via `flutter_timezone` on startup (falling back safely to UTC in headless test environments) and schedule reminders at `09:00` local time.
3. **Past-Date Guards & Reboot Persistence:** Skip any reminder timestamp `<= now`, configure `AndroidScheduleMode.inexactAllowWhileIdle`, register `POST_NOTIFICATIONS` + `ScheduledNotificationBootReceiver` on Android, and configure `Darwin` permissions on iOS.
4. **Deep Linking:** Embed `receipt.id` as notification payload and route foreground + cold-start taps directly to `/detail/:id`.

## Consequences
- **Positive:** Safe against runtime scheduling crashes, reliable cancellation when receipts are edited or deleted, and accurate local delivery times across timezone changes.
- **Trade-off:** Using `inexactAllowWhileIdle` avoids requiring privileged `SCHEDULE_EXACT_ALARM` approval on Android 14+ while allowing minor OS delivery batching windows (acceptable for day-level warranty reminders).
