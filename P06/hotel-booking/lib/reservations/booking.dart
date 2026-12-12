import '../notifications/notifications.dart';
import '../rooms/rooms.dart';
import 'domain.dart';

/// What BookingService needs from storage. Today a list in memory; from P07
/// a database.
abstract interface class ReservationStore {
  int count();
  bool hasOverlap(Room room, DateRange stay);
  void save(Reservation reservation);
  Reservation? find(String reservationId);
  int countConfirmed(Room room, DateRange stay);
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
/// Notifications (border rule 1).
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

  /// R1.
  List<Room> findFreeRooms(DateRange stay) =>
      rooms.where((room) => !store.hasOverlap(room, stay)).toList();

  /// R2-R4 and R6.
  Future<BookingResult> reserve(Guest guest, Room room, DateRange stay) async {
    if (!stay.isValid) return const BookingResult('InvalidDates');
    if (store.hasOverlap(room, stay)) return const BookingResult('Unavailable');

    // Still a gap between check and save: the race is fixed in P09.
    await Future<void>.delayed(slowStep);

    final reservation = Reservation(
      'R${101 + store.count()}',
      guest,
      room,
      stay,
    );
    store.save(reservation);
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

  /// R5.
  bool cancel(String reservationId) =>
      store.find(reservationId)?.cancel() ?? false;
}
