// The 8 behaviour tests from P04. P06 moved them into modules; P07 only adds
// `await` where the store may now answer later.
import 'package:hotel_booking/notifications/internal/senders.dart';
import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/reservations/internal/in_memory_reservation_store.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/rooms.dart';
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

/// A stand-in sender for tests: remembers what it would send, or fails on
/// purpose.
class FakeNotificationSender implements NotificationSender {
  FakeNotificationSender({this.fail = false});

  final bool fail;
  final List<String> sent = [];

  @override
  Future<void> sendConfirmation(Confirmation confirmation) async {
    if (fail) throw StateError('The mail server is down.');
    sent.add(confirmation.reservationId);
  }
}

/// The only place that builds the service: after the refactoring it takes
/// any store and any sender.
(BookingService, ReservationStore, FakeNotificationSender) newService({
  bool failingSender = false,
}) {
  final store = InMemoryReservationStore();
  final sender = FakeNotificationSender(fail: failingSender);
  return (BookingService([r7, r8], store, sender), store, sender);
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
    expect(await store.count(), 1);
  });

  test('R3 boundary: Nora can arrive on the day Maya leaves', () async {
    final (service, _, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect('${await service.reserve(nora, r7, nov(14, 16))}', 'Accepted R102');
  });

  test('R4: check-out must be after check-in', () async {
    final (service, store, _) = newService();
    expect('${await service.reserve(omar, r8, nov(15, 15))}', 'InvalidDates');
    expect(await store.count(), 0);
  });

  test('R5: cancelling frees the room again', () async {
    final (service, _, _) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    expect(await service.cancel('R101'), isTrue);
    expect(await service.findFreeRooms(nov(12, 14)), contains(r7));
  });

  test('R2: one confirmation per accepted booking', () async {
    final (service, _, sender) = newService();
    await service.reserve(maya, r7, nov(12, 14));
    await service.reserve(omar, r7, nov(13, 15));
    await service.reserve(nora, r7, nov(14, 16));
    expect(sender.sent, ['R101', 'R102']);
  });

  test('R6: a failed confirmation keeps the booking', () async {
    final (service, store, _) = newService(failingSender: true);
    final result = await service.reserve(maya, r7, nov(12, 14));
    expect('$result', 'Accepted R101');
    expect(result.notificationFailed, isTrue);
    expect(await store.count(), 1);
  });

  test('SMS confirmations need no change to BookingService', () async {
    final sms = SmsNotificationSender();
    final service = BookingService([r7, r8], InMemoryReservationStore(), sms);
    await service.reserve(maya, r7, nov(12, 14));
    expect(sms.sent, 1);
  });
}
