import 'model.dart';
import 'notification.dart';
import 'storage.dart';

/// Booking module: decides whether to confirm a request (rules R1 and R2).
class BookingService {
  BookingService(this.store, this.email);

  final InMemoryBookingStore store;
  final EmailSender email;

  /// FN1. Information about this moment only, not a promise that a later
  /// booking will succeed.
  int available(Concert concert) =>
      concert.capacity - store.countConfirmed(concert);

  /// FN2. Book one ticket.
  Future<BookingResult> book(String customer, Concert concert) async {
    final result = _decideAndSave(customer, concert);
    if (result case Confirmed(:final booking, isRepeat: false)) {
      await _notify(booking);
    }
    return result;
  }

  /// FN3. Reading the list changes nothing.
  List<Booking> myBookings(String customer) => store.forCustomer(customer);

  /// Retries the email for one booking only. Never creates a booking.
  Future<void> retryEmail(String reference) async {
    final booking = store.findByReference(reference);
    if (booking != null && booking.emailStatus == EmailStatus.pending) {
      await _notify(booking);
    }
  }

  // The check and the save run with no `await` between them. Dart runs this
  // synchronous block to the end before any other request can start, so two
  // overlapping requests cannot both see the last ticket as free.
  BookingResult _decideAndSave(String customer, Concert concert) {
    final existing = store.find(customer, concert);
    if (existing != null) return Confirmed(existing, isRepeat: true); // R2
    if (store.countConfirmed(concert) >= concert.capacity) {
      return const SoldOut(); // R1
    }
    return Confirmed(store.save(customer, concert));
  }

  // Notification never decides who gets a ticket: the booking is already
  // saved, and a failure only leaves the email pending.
  Future<void> _notify(Booking booking) async {
    try {
      if (await email.sendConfirmation(booking)) {
        booking.emailStatus = EmailStatus.sent;
      }
    } on Object {
      // Email provider unavailable: keep EmailStatus.pending for a retry.
    }
  }
}
