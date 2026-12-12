/// Notifications: telling guests what happened. Public contract:
/// Confirmation and NotificationSender.
///
/// Does not depend on Reservations (border rule 3).
library;

/// Notifications' own message: it no longer needs the Reservation class.
/// These are the fields of the ReservationConfirmed border in contexts.md.
class Confirmation {
  const Confirmation({
    required this.reservationId,
    required this.guestEmail,
    required this.roomNumber,
    required this.checkIn,
    required this.checkOut,
  });

  final String reservationId;
  final String guestEmail;
  final String roomNumber;
  final DateTime checkIn;
  final DateTime checkOut;
}

abstract interface class NotificationSender {
  Future<void> sendConfirmation(Confirmation confirmation);
}
