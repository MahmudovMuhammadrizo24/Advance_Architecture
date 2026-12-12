import '../notifications.dart';

/// Simulated: counts the emails it would send and needs no network.
class EmailNotificationSender implements NotificationSender {
  int sent = 0;

  @override
  Future<void> sendConfirmation(Confirmation confirmation) async => sent++;
}

/// Simulated, like the email sender.
class SmsNotificationSender implements NotificationSender {
  int sent = 0;

  @override
  Future<void> sendConfirmation(Confirmation confirmation) async => sent++;
}
