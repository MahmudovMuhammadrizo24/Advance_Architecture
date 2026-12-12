// Prints the last-ticket example twice: with the broken check-then-save
// model and with BookingService.
import 'package:ticket_booking/ticket_booking.dart';

const friday = Concert(id: 'fri', name: 'Friday', capacity: 20);

Future<void> main() async {
  print('Friday: capacity 20, 19 confirmed. Alex and Emma click Book at once.');

  final brokenStore = InMemoryBookingStore(firstReference: 23)
    ..seed(friday, 19);
  final broken = CheckThenSaveBookingService(brokenStore);
  final b = await Future.wait([
    broken.book('Alex', friday),
    broken.book('Emma', friday),
  ]);
  print(
    'Broken model:   Alex: ${b[0]} | Emma: ${b[1]} '
    '| saved count: ${brokenStore.countConfirmed(friday)}',
  );

  final store = InMemoryBookingStore(firstReference: 23)..seed(friday, 19);
  final email = FakeEmailSender();
  final service = BookingService(store, email);
  final r = await Future.wait([
    service.book('Alex', friday),
    service.book('Emma', friday),
  ]);
  print(
    'BookingService: Alex: ${r[0]} | Emma: ${r[1]} '
    '| saved count: ${store.countConfirmed(friday)}',
  );

  print('Alex clicks Book again: ${await service.book('Alex', friday)}');
  print('My bookings (Alex): ${service.myBookings('Alex').join('; ')}');
  print('Confirmation emails sent: ${email.sent}');
}
