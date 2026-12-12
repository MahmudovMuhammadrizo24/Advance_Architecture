/// A concert that customers can book. Capacity belongs to the concert,
/// not to the whole app (see Glossary.md).
class Concert {
  const Concert({required this.id, required this.name, required this.capacity});

  final String id;
  final String name;
  final int capacity;

  @override
  String toString() => name;
}

/// Whether the confirmation email for a booking has been delivered.
/// Kept separate from the booking itself: a failed email never undoes
/// a Confirmed booking (quality concern Q3).
enum EmailStatus { pending, sent }

/// A saved booking. In version one every saved booking is Confirmed:
/// there is no payment and no cancellation yet (Scope.md).
class Booking {
  Booking({
    required this.reference,
    required this.customer,
    required this.concert,
  });

  final String reference;
  final String customer;
  final Concert concert;
  EmailStatus emailStatus = EmailStatus.pending;

  String get statusLine => switch (emailStatus) {
    EmailStatus.sent => 'Booking confirmed. Email sent.',
    EmailStatus.pending => 'Booking confirmed. Email pending.',
  };

  @override
  String toString() => '$reference, ${concert.name}, Confirmed';
}

/// What the customer sees after pressing Book.
sealed class BookingResult {
  const BookingResult();
}

/// The customer has a booking. [isRepeat] is true when the request returned
/// an existing booking instead of saving a new one (rule R2).
final class Confirmed extends BookingResult {
  const Confirmed(this.booking, {this.isRepeat = false});

  final Booking booking;
  final bool isRepeat;

  @override
  String toString() => 'Confirmed ${booking.reference}';
}

/// Capacity is reached, so no booking was saved (rule R1).
final class SoldOut extends BookingResult {
  const SoldOut();

  @override
  String toString() => 'Sold out';
}
