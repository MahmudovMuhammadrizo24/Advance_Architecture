import 'model.dart';

/// Storage module: remembers bookings. Kept in memory for P01; a later
/// practice replaces it with a database.
class InMemoryBookingStore {
  InMemoryBookingStore({int firstReference = 1}) : _next = firstReference;

  final List<Booking> _rows = [];
  int _next;

  int countConfirmed(Concert concert) =>
      _rows.where((row) => row.concert.id == concert.id).length;

  Booking? find(String customer, Concert concert) {
    for (final row in _rows) {
      if (row.customer == customer && row.concert.id == concert.id) return row;
    }
    return null;
  }

  Booking? findByReference(String reference) {
    for (final row in _rows) {
      if (row.reference == reference) return row;
    }
    return null;
  }

  List<Booking> forCustomer(String customer) =>
      List.unmodifiable(_rows.where((row) => row.customer == customer));

  List<Booking> confirmedFor(Concert concert) =>
      List.unmodifiable(_rows.where((row) => row.concert.id == concert.id));

  Booking save(String customer, Concert concert) {
    final booking = Booking(
      reference: 'B${_next++}',
      customer: customer,
      concert: concert,
    );
    _rows.add(booking);
    return booking;
  }

  /// Fills a concert with bookings from made-up customers, for examples.
  void seed(Concert concert, int count) {
    for (var i = 1; i <= count; i++) {
      save('seed-customer-$i', concert);
    }
  }
}
