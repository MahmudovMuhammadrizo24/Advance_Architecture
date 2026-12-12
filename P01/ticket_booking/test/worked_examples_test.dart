// Each test is one example from Worked-example.md / Requirements.md:
// Start -> Action -> Visible result -> Saved-data result.
import 'package:test/test.dart';
import 'package:ticket_booking/ticket_booking.dart';

const friday = Concert(id: 'fri', name: 'Friday', capacity: 20);

// Seeded bookings take B23..B(22+n), so with 19 seeded Alex gets B42.
InMemoryBookingStore storeWith(int confirmed) =>
    InMemoryBookingStore(firstReference: 23)..seed(friday, confirmed);

void main() {
  test('FN1: 17 of 20 booked shows 3 available and saves nothing', () {
    final store = storeWith(17);
    final service = BookingService(store, FakeEmailSender());

    expect(service.available(friday), 3);
    expect(store.countConfirmed(friday), 17);
  });

  test('FN2: Alex books the 20th ticket and gets B42', () async {
    final store = storeWith(19);
    final service = BookingService(store, FakeEmailSender());

    final result = await service.book('Alex', friday);

    expect(result.toString(), 'Confirmed B42');
    expect(store.countConfirmed(friday), 20);
  });

  test(
    'Example 1 / R1: last ticket, overlapping requests, count stays 20',
    () async {
      final store = storeWith(19);
      final service = BookingService(store, FakeEmailSender());

      final results = await Future.wait([
        service.book('Alex', friday),
        service.book('Emma', friday),
      ]);

      expect(results.whereType<Confirmed>(), hasLength(1));
      expect(results.whereType<SoldOut>(), hasLength(1));
      expect(store.countConfirmed(friday), 20); // the saved count, not replies
    },
  );

  test('Example 1, broken model: check-then-save sells ticket 21', () async {
    final store = storeWith(19);
    final broken = CheckThenSaveBookingService(store);

    final results = await Future.wait([
      broken.book('Alex', friday),
      broken.book('Emma', friday),
    ]);

    expect(results.whereType<Confirmed>(), hasLength(2));
    expect(store.countConfirmed(friday), 21, reason: 'this is the bug');
  });

  test('Example 2: sold out saves nothing and keeps the count at 20', () async {
    final store = storeWith(20);
    final service = BookingService(store, FakeEmailSender());

    expect(await service.book('Alex', friday), isA<SoldOut>());
    expect(store.countConfirmed(friday), 20);
  });

  test(
    'Example 3 / R2: double click returns the same B42, saved once',
    () async {
      final store = storeWith(10);
      final email = FakeEmailSender();
      final service = BookingService(store, email);

      final first = await service.book('Alex', friday) as Confirmed;
      final second = await service.book('Alex', friday) as Confirmed;

      expect(second.booking.reference, first.booking.reference);
      expect(second.isRepeat, isTrue);
      expect(service.myBookings('Alex'), hasLength(1));
      expect(email.sent, 1);
    },
  );

  test('Example 4 / FN3: after a lost reply, My bookings shows B42', () async {
    final store = storeWith(19);
    final service = BookingService(store, FakeEmailSender());
    await service.book('Alex', friday); // the reply never reached his phone

    final before = store.countConfirmed(friday);
    final mine = service.myBookings('Alex');

    expect(mine.single.toString(), 'B42, Friday, Confirmed');
    expect(store.countConfirmed(friday), before); // reading changes nothing
  });

  test(
    'Example 5 / Q3: email fails, booking stays confirmed, retry sends it',
    () async {
      final store = storeWith(19);
      final email = FakeEmailSender(available: false);
      final service = BookingService(store, email);

      final result = await service.book('Alex', friday) as Confirmed;
      expect(result.booking.statusLine, 'Booking confirmed. Email pending.');

      email.available = true;
      await service.retryEmail('B42');

      expect(result.booking.statusLine, 'Booking confirmed. Email sent.');
      expect(store.countConfirmed(friday), 20); // no second booking
    },
  );
}
