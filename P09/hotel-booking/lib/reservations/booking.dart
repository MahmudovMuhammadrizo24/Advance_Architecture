import 'dart:async';

import '../notifications/notifications.dart';
import '../rooms/rooms.dart';
import 'domain.dart';

/// The store refused a save because it would give the room two Confirmed
/// reservations covering the same night.
///
/// Every store promises this, and the promise is part of [ReservationStore].
/// How a store keeps it is its own business: the list store checks inside
/// save, and PostgreSQL refuses the INSERT with the exclusion constraint
/// reservations_no_overlap. BookingService turns it into Unavailable, the
/// same answer the pre-check gives, so a guest never sees a database error.
class OverlapRejected implements Exception {
  OverlapRejected(this.message);

  final String message;

  @override
  String toString() => 'OverlapRejected: $message';
}

/// What BookingService needs from storage. A list in memory answers at once,
/// PostgreSQL answers later (a Future). FutureOr allows both, and
/// BookingService awaits every answer.
abstract interface class ReservationStore {
  FutureOr<int> count();
  FutureOr<bool> hasOverlap(Room room, DateRange stay);

  /// The id for the next reservation.
  ///
  /// The store owns this, because only the store can hand out an id that no
  /// other request can also be given. Counting the rows and adding one
  /// cannot: two requests that count before either has saved both get R101,
  /// and the second INSERT then fails on the primary key instead of on the
  /// booking rule. PostgreSQL answers from a sequence; the list store counts,
  /// which is safe there because nothing can run in the middle of it.
  FutureOr<String> nextReservationId();

  /// Writes the reservation.
  ///
  /// Throws [OverlapRejected] if writing it would give the room two Confirmed
  /// reservations covering the same night. The pre-check in reserve usually
  /// catches that first; this promise is what makes the rule true when two
  /// requests check at the same moment.
  FutureOr<void> save(Reservation reservation);

  /// Returns null when no reservation has that id.
  FutureOr<Reservation?> find(String reservationId);
  FutureOr<int> countConfirmed(Room room, DateRange stay);
}

class BookingResult {
  const BookingResult(
    this.outcome, [
    this.reservationId,
    this.notificationFailed = false,
  ]);

  final String outcome;
  final String? reservationId;
  final bool notificationFailed;

  @override
  String toString() =>
      reservationId == null ? outcome : '$outcome $reservationId';
}

/// Owns the booking rule. Uses only the public contracts of Rooms and
/// Notifications (border rule 1). The rule itself did not change in P07:
/// only the `await`s before the store calls are new.
class BookingService {
  BookingService(
    this.rooms,
    this.store,
    this.notifications, {
    this.slowStep = Duration.zero,
  });

  final List<Room> rooms;
  final ReservationStore store;
  final NotificationSender notifications;

  /// Zero normally; the race demo makes the step between check and save slow.
  final Duration slowStep;

  /// R1. One overlap question per room.
  Future<List<Room>> findFreeRooms(DateRange stay) async => [
    for (final room in rooms)
      if (!await store.hasOverlap(room, stay)) room,
  ];

  /// R2-R4 and R6.
  Future<BookingResult> reserve(Guest guest, Room room, DateRange stay) async {
    if (!stay.isValid) return const BookingResult('InvalidDates');
    if (await store.hasOverlap(room, stay)) {
      return const BookingResult('Unavailable');
    }

    // The gap between the check and the save. HOTEL_SLOW_STEP widens it so
    // the race happens on every run; without it the gap is still there.
    await Future<void>.delayed(slowStep);

    final reservation = Reservation(
      await store.nextReservationId(),
      guest,
      room,
      stay,
    );
    try {
      await store.save(reservation);
    } on OverlapRejected {
      // Another request saved an overlapping reservation after our check and
      // before our save. The check was honest when it ran; it had simply
      // stopped being true.
      return const BookingResult('Unavailable');
    }
    try {
      // Notifications gets its own message: the five fields it needs, not
      // the Reservation.
      await notifications.sendConfirmation(
        Confirmation(
          reservationId: reservation.id,
          guestEmail: guest.email,
          roomNumber: room.number,
          checkIn: stay.checkIn,
          checkOut: stay.checkOut,
        ),
      );
    } on Object {
      // R6: the booking is already saved, so a failed message must not undo
      // or hide it.
      return BookingResult('Accepted', reservation.id, true);
    }
    return BookingResult('Accepted', reservation.id);
  }

  /// R5. The store writes the changed status at the end of the request (the
  /// unit of work in bin/main.dart).
  Future<bool> cancel(String reservationId) async =>
      (await store.find(reservationId))?.cancel() ?? false;
}
