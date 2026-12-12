/// Rooms: which rooms the hotel sells. Public contract: Room and RoomCatalog.
///
/// Depends on no other module (border rule 2).
library;

import 'dart:async';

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

/// Rooms' public contract: which rooms the hotel sells. A list answers at
/// once, the database (P07) answers later, so all() may return a Future.
abstract interface class RoomCatalog {
  FutureOr<List<Room>> all();
}
