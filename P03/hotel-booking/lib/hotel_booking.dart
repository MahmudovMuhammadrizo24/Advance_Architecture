/// P03 - Hotel booking, first version: one file, everything kept in memory.
///
/// This version has known problems on purpose (see docs/design-notes.md):
/// a check-then-save race, a welded email sender and memory-only storage.
library;

/// The stay: check-in night included, check-out morning excluded (half-open).
class DateRange {
  const DateRange(this.checkIn, this.checkOut);

  final DateTime checkIn;
  final DateTime checkOut;

  /// R4: check-out must be after check-in.
  bool get isValid => checkOut.isAfter(checkIn);

  /// Two stays overlap when they share at least one night.
  bool overlaps(DateRange other) =>
      checkIn.isBefore(other.checkOut) && other.checkIn.isBefore(checkOut);

  @override
  bool operator ==(Object other) =>
      other is DateRange &&
      other.checkIn == checkIn &&
      other.checkOut == checkOut;

  @override
  int get hashCode => Object.hash(checkIn, checkOut);
}

class Guest {
  const Guest(this.name, this.email);

  final String name;
  final String email;
}

class Room {
  const Room(this.number, this.type);

  final String number;
  final String type;

  @override
  bool operator ==(Object other) =>
      other is Room && other.number == number && other.type == type;

  @override
  int get hashCode => Object.hash(number, type);

  @override
  String toString() => number;
}

enum ReservationStatus { confirmed, cancelled }

class Reservation {
  Reservation(this.id, this.guest, this.room, this.stay);

  final String id;
  final Guest guest;
  final Room room;
  final DateRange stay;
  ReservationStatus status = ReservationStatus.confirmed;

  /// A reservation blocks a request when it is still Confirmed for the same
  /// room and shares a night with the requested stay.
  bool blocks(Room room, DateRange stay) =>
      status == ReservationStatus.confirmed &&
      this.room == room &&
      this.stay.overlaps(stay);

  /// R5. Returns false when it was already cancelled.
  bool cancel() {
    if (status == ReservationStatus.cancelled) return false;
    status = ReservationStatus.cancelled;
    return true;
  }
}

/// Keeps reservations in a list. A later practice replaces it with a database.
class ReservationStore {
  final List<Reservation> _rows = [];

  int count() => _rows.length;

  bool hasOverlap(Room room, DateRange stay) =>
      _rows.any((row) => row.blocks(room, stay));

  void save(Reservation reservation) => _rows.add(reservation);

  Reservation? find(String reservationId) {
    for (final row in _rows) {
      if (row.id == reservationId) return row;
    }
    return null;
  }

  int countConfirmed(Room room, DateRange stay) =>
      _rows.where((row) => row.blocks(room, stay)).length;
}

/// Simulated: sends nothing and needs no network.
/// P04 moves this dependency behind an interface.
class EmailSender {
  int sent = 0;

  void sendConfirmation(Reservation reservation) => sent++;
}

class BookingResult {
  const BookingResult(this.outcome, [this.reservationId]);

  final String outcome;
  final String? reservationId;

  @override
  String toString() =>
      reservationId == null ? outcome : '$outcome $reservationId';
}

class BookingService {
  BookingService(
    this.rooms,
    this.store,
    this.email, {
    this.slowStep = Duration.zero,
  });

  final List<Room> rooms;
  final ReservationStore store;
  final EmailSender email;

  /// Zero normally; the race demo makes the step between check and save slow,
  /// as a real database round trip would be.
  final Duration slowStep;

  /// R1.
  List<Room> findFreeRooms(DateRange stay) =>
      rooms.where((room) => !store.hasOverlap(room, stay)).toList();

  /// R2-R4. The check and the save are two separate steps with an `await`
  /// between them: another request can run in that gap (Problem 1).
  Future<BookingResult> reserve(Guest guest, Room room, DateRange stay) async {
    if (!stay.isValid) return const BookingResult('InvalidDates');
    if (store.hasOverlap(room, stay)) return const BookingResult('Unavailable');

    await Future<void>.delayed(slowStep);

    final reservation = Reservation(
      'R${101 + store.count()}',
      guest,
      room,
      stay,
    );
    store.save(reservation);
    email.sendConfirmation(reservation); // Problem 2: a throw here escapes
    return BookingResult('Accepted', reservation.id);
  }

  /// R5.
  bool cancel(String reservationId) =>
      store.find(reservationId)?.cancel() ?? false;
}
