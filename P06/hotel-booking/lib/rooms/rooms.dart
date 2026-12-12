/// Rooms: which rooms the hotel sells. Public contract: Room and RoomCatalog.
///
/// Depends on no other module (border rule 2).
library;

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

/// Rooms' public contract: which rooms the hotel sells. From P07 they come
/// from a database.
abstract interface class RoomCatalog {
  List<Room> all();
}
