import '../notifications.dart';

/// Simulated: counts the emails it would send and needs no network.
///
/// sendSeconds makes it as slow as a real mail server. P10 Step 1 turns it up
/// to one second, which is how a booking that needs a few milliseconds of
/// work becomes a one-second request. The default, zero, keeps every test and
/// the demo exactly as before.
class EmailNotificationSender implements NotificationSender {
  EmailNotificationSender({this.sendSeconds = 0});

  final double sendSeconds;
  int sent = 0;

  @override
  Future<void> sendConfirmation(Confirmation confirmation) async {
    if (sendSeconds > 0) {
      await Future<void>.delayed(
        Duration(milliseconds: (sendSeconds * 1000).round()),
      );
    }
    sent++;
  }
}

/// Simulated, like the email sender.
class SmsNotificationSender implements NotificationSender {
  int sent = 0;

  @override
  Future<void> sendConfirmation(Confirmation confirmation) async => sent++;
}
