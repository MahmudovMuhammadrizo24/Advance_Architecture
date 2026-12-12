/// Payments: deposits and whether they were paid. Public contract:
/// PaymentStatus and PaymentService.
///
/// Does not depend on Reservations (border rule 3).
library;

enum PaymentStatus { paid, declined }

/// Booking does not call it yet: the booking saga uses it in P17.
/// Money is in whole cents, because Dart has no built-in decimal type.
abstract interface class PaymentService {
  Future<PaymentStatus> takeDeposit(String reservationId, int amountCents);
}
