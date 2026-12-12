import 'model.dart';

/// Notification module, seen from the booking side. The real email provider
/// is outside the app (Context.md); in P01 every sender is simulated.
abstract interface class EmailSender {
  /// Returns true when the provider accepted the email.
  Future<bool> sendConfirmation(Booking booking);
}

/// Pretends to send and counts the emails. Needs no network.
class FakeEmailSender implements EmailSender {
  FakeEmailSender({this.available = true});

  /// Set to false to simulate the provider being down (worked example 5).
  bool available;
  int sent = 0;

  @override
  Future<bool> sendConfirmation(Booking booking) async {
    if (!available) throw StateError('email provider unavailable');
    sent++;
    return true;
  }
}
