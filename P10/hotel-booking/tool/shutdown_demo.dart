// What stopping the app does to the confirmation queue, with the real
// QueuedNotificationSender: ten confirmations are accepted, and the app is
// stopped when three have been sent - once with the drain, once without.
//
//   dart run tool/shutdown_demo.dart
import 'package:hotel_booking/notifications/internal/queued.dart';
import 'package:hotel_booking/notifications/internal/senders.dart';
import 'package:hotel_booking/notifications/notifications.dart';

Confirmation confirmation(int number) => Confirmation(
  reservationId: 'R${101 + number}',
  guestEmail: 'guest$number@example.com',
  roomNumber: 'R7',
  checkIn: DateTime.utc(2026, 12, 1),
  checkOut: DateTime.utc(2026, 12, 2),
);

Future<void> stopAfterThree({required bool drain}) async {
  // A 0.2 s mail server, so the run takes about two seconds.
  final notifications = QueuedNotificationSender(
    EmailNotificationSender(sendSeconds: 0.2),
    capacity: 10,
  );
  for (var number = 0; number < 10; number++) {
    notifications.sendConfirmation(confirmation(number));
  }
  while (notifications.counts().completed < 3) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }

  final before = notifications.counts();
  print(
    'Stopping the app with ${before.accepted} confirmations accepted and '
    '${before.completed} sent so far...',
  );
  if (drain) {
    print('Draining the notification queue: ${before.queued} to go');
  }
  await notifications.close(drain: drain);
  print(
    drain
        ? 'Notification worker stopped.'
        : '(no drain) Notification worker stopped.',
  );

  final after = notifications.counts();
  print(
    'accepted=${after.accepted}  completed=${after.completed}  '
    'queued=${after.queued}',
  );
  print(
    after.queued == 0
        ? 'Nobody was owed an email.'
        : 'accepted == completed + queued: '
              '${after.accepted == after.completed + after.queued}',
  );
}

Future<void> main() async {
  await stopAfterThree(drain: true);
  print('');
  await stopAfterThree(drain: false);
}
