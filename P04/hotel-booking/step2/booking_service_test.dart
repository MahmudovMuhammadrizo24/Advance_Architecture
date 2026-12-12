// Step 2 safety net: the 6 tests written against P03, kept unchanged.
// They target the P03 API (EmailSender, concrete ReservationStore), so they
// do not compile here; P03 runs them (../../P03/hotel-booking/test/).
// Step 2: tests that describe what the P03 app does today.
// They must pass before the refactoring and still pass after it.
import 'package:hotel_booking/hotel_booking.dart';
import 'package:test/test.dart';

const r7 = Room('R7', 'Standard');
const r8 = Room('R8', 'Deluxe');
const maya = Guest('Maya', 'maya@example.com');
const omar = Guest('Omar', 'omar@example.com');
const nora = Guest('Nora', 'nora@example.com');

DateRange nov(int checkIn, int checkOut) => DateRange(
  DateTime.utc(2026, 11, checkIn),
  DateTime.utc(2026, 11, checkOut),
);

/// The only place that builds the service: a refactoring changes this
/// function, not every test.
(BookingService, ReservationStore, EmailSender) newService() {
  final store = ReservationStore();
  final email = EmailSender();
  return (BookingService([r7, r8], store, email), store, email);
}

void main() {
  test('R2: Maya gets R7 when it is free', () async {
    final (service, _, _) = newService();
    expect('${await service.reserve(maya, r7, nov(12, 14))}', 'Accepted R101');
  });

  test('R3: Omar is refused when a night is shared', () async {
    final (service, store, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect('${await service.reserve(omar, r7, nov(13, 15))}', 'Unavailable');
    expect(store.count(), 1);
  });

  test('R3 boundary: Nora can arrive on the day Maya leaves', () async {
    final (service, _, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect('${await service.reserve(nora, r7, nov(14, 16))}', 'Accepted R102');
  });

  test('R4: check-out must be after check-in', () async {
    final (service, store, _) = newService();
    expect('${await service.reserve(omar, r8, nov(15, 15))}', 'InvalidDates');
    expect(store.count(), 0);
  });

  test('R5: cancelling frees the room again', () async {
    final (service, _, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect(service.cancel('R101'), isTrue);
    expect(service.findFreeRooms(nov(12, 14)), contains(r7));
  });

  test('R2: one confirmation per accepted booking', () async {
    final (service, _, email) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    await service.reserve(omar, r7, nov(13, 15));
    await service.reserve(nora, r7, nov(14, 16));
    expect(email.sent, 2);
  });
}
