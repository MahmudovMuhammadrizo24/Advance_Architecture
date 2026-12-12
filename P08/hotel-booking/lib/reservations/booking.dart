import 'dart:async';

import '../notifications/notifications.dart';
import '../rooms/rooms.dart';
import 'domain.dart';

/// What BookingService needs from storage. A list in memory answers at once,
/// PostgreSQL answers later (a Future). FutureOr allows both, and
/// BookingService awaits every answer.
abstract interface class ReservationStore {
  FutureOr<int> count();
  FutureOr<bool> hasOverlap(Room room, DateRange stay);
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

    // Still a gap between check and save: the race is fixed in P09.
    await Future<void>.delayed(slowStep);

    final reservation = Reservation(
      'R${101 + await store.count()}',
      guest,
      room,
      stay,
    );
    await store.save(reservation);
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
