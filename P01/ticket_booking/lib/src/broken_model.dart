import 'model.dart';
import 'storage.dart';

/// The broken classroom model from Worked-example.md, kept only to show the
/// bug. It checks availability, waits (as a real database round trip would),
/// and only then saves. Checking availability does not reserve a ticket, so
/// two overlapping requests can both pass the check.
///
/// Do not use this for real bookings: use BookingService.
class CheckThenSaveBookingService {
  CheckThenSaveBookingService(this.store);

  final InMemoryBookingStore store;

  Future<BookingResult> book(String customer, Concert concert) async {
    if (store.countConfirmed(concert) >= concert.capacity) {
      return const SoldOut();
    }
    await Future<void>.delayed(Duration.zero); // the gap between check and save
    return Confirmed(store.save(customer, concert));
  }
}
