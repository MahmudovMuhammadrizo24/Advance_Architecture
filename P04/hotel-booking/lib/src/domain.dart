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
