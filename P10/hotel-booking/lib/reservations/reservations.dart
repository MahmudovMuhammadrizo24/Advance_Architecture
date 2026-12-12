/// Reservations: who has which room for which nights. Owns the booking rule.
/// Public contract of the module.
library;

export 'booking.dart'
    show BookingResult, BookingService, OverlapRejected, ReservationStore;
export 'domain.dart';
