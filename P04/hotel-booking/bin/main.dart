// P04 - Hotel booking: the same app as P03, in a cleaner structure.
//
// dart run bin/main.dart           -> the normal demo
// dart run bin/main.dart --race    -> two guests book the same room at the same moment
import 'package:hotel_booking/hotel_booking.dart';

const r7 = Room('R7', 'Standard');
const r8 = Room('R8', 'Deluxe');
const maya = Guest('Maya', 'maya@example.com');
const omar = Guest('Omar', 'omar@example.com');
const nora = Guest('Nora', 'nora@example.com');

DateRange nov(int checkIn, int checkOut) => DateRange(
  DateTime.utc(2026, 11, checkIn),
  DateTime.utc(2026, 11, checkOut),
);

String names(List<Room> rooms) => rooms.join(', ');

Future<void> runDemo() async {
  final store = InMemoryReservationStore();
  // The one place that chooses the real store and sender.
  final email = EmailNotificationSender();
  final service = BookingService([r7, r8], store, email);

  print('Free rooms 12-14 Nov: ${names(service.findFreeRooms(nov(12, 14)))}');
  print(
    'Maya books R7 12-14 Nov: ${await service.reserve(maya, r7, nov(12, 14))}',
  );
  print(
    'Omar books R7 13-15 Nov: ${await service.reserve(omar, r7, nov(13, 15))}',
  );
  print(
    'Nora books R7 14-16 Nov: ${await service.reserve(nora, r7, nov(14, 16))}',
  );
  print(
    'Omar books R8 15-15 Nov: ${await service.reserve(omar, r8, nov(15, 15))}',
  );
  print('Free rooms 12-14 Nov: ${names(service.findFreeRooms(nov(12, 14)))}');
  print('Maya cancels R101: ${service.cancel('R101')}');
  print('Free rooms 12-14 Nov: ${names(service.findFreeRooms(nov(12, 14)))}');
  print('Confirmation emails sent: ${email.sent}');
}

Future<void> runRace() async {
  final store = InMemoryReservationStore();
  // Each request now spends half a second between checking and saving.
  final service = BookingService(
    [r7, r8],
    store,
    EmailNotificationSender(),
    slowStep: const Duration(milliseconds: 500),
  );
  final stay = nov(12, 14);

  print('Maya and Omar both book R7 for 12-14 Nov at the same moment...');
  final mayaRequest = service.reserve(maya, r7, stay);
  // Omar clicks a moment after Maya.
  final omarRequest = Future<void>.delayed(const Duration(milliseconds: 100))
      .then((_) => service.reserve(omar, r7, stay));

  print('Maya: ${await mayaRequest}');
  print('Omar: ${await omarRequest}');
  final confirmed = store.countConfirmed(r7, stay);
  print('Confirmed reservations for R7 on 12-14 Nov: $confirmed');
  print(
    confirmed > 1
        ? 'Double booking! Both requests checked before either one saved.'
        : 'Only one guest has R7.',
  );
}

Future<void> main(List<String> args) =>
    args.contains('--race') ? runRace() : runDemo();
