// The twelve API tests: HTTP in, HTTP out, with the reservations in a list and
// the cache in a map (P08: two cache tests, P09: two concurrency, P10: three
// queue and the booking page).
// A shelf app is a function from Request to Response, so the tests call it
// directly: no server, no network, no database.
import 'dart:async';
import 'dart:convert';

import 'package:hotel_booking/api.dart';
import 'package:hotel_booking/api_cache.dart';
import 'package:hotel_booking/notifications/internal/queued.dart';
import 'package:hotel_booking/notifications/internal/senders.dart';
import 'package:hotel_booking/notifications/notifications.dart';
import 'package:hotel_booking/reservations/internal/in_memory_reservation_store.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

const rooms = [Room('R7', 'Standard'), Room('R8', 'Deluxe')];
const search = '/rooms/availability?checkIn=2026-11-12&checkOut=2026-11-14';
const bothFree =
    '{"checkIn":"2026-11-12","checkOut":"2026-11-14","rooms":'
    '[{"number":"R7","type":"Standard"},{"number":"R8","type":"Deluxe"}],'
    '"next":null}';
const onlyR8 =
    '{"checkIn":"2026-11-12","checkOut":"2026-11-14","rooms":'
    '[{"number":"R8","type":"Deluxe"}],"next":null}';
const maya = {
  'guestName': 'Maya',
  'guestEmail': 'maya@example.com',
  'room': 'R7',
  'checkIn': '2026-11-12',
  'checkOut': '2026-11-14',
};
const omar = {
  'guestName': 'Omar',
  'guestEmail': 'omar@example.com',
  'room': 'R7',
  'checkIn': '2026-11-13',
  'checkOut': '2026-11-15',
};

/// Redis's three commands on a map. The tests run in a second, so the 30 s
/// TTL never ends.
class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _values = {};

  @override
  Future<String?> get(String key) async => _values[key];

  @override
  Future<void> set(String key, String value, int ttlSeconds) async {
    _values[key] = value;
  }

  @override
  Future<void> increment(String key) async {
    _values[key] = '${int.parse(_values[key] ?? '0') + 1}';
  }
}

/// The web app with the in-memory store and cache, counted for GET /stats
/// like the real wiring.
Handler newApp() {
  final stats = Stats();
  final store = CountingReservationStore(InMemoryReservationStore(), stats);
  final service = BookingService(rooms, store, EmailNotificationSender());
  // A list in memory has nothing to save at the end of a request.
  Future<T> unitOfWork<T>(
    FutureOr<T> Function(BookingService service) work,
  ) async => work(service);
  return createApi(
    rooms,
    unitOfWork,
    stats,
    AvailabilityCache(InMemoryKeyValueStore()),
  );
}

/// The same web app, but it also hands back the list store, so a test can
/// count what was really saved, and it can widen the gap between the check
/// and the save, like HOTEL_SLOW_STEP does for the real app.
({Handler handler, InMemoryReservationStore store}) newAppWithStore({
  Duration slowStep = Duration.zero,
}) {
  final stats = Stats();
  final store = InMemoryReservationStore();
  final service = BookingService(
    rooms,
    CountingReservationStore(store, stats),
    EmailNotificationSender(),
    slowStep: slowStep,
  );
  Future<T> unitOfWork<T>(
    FutureOr<T> Function(BookingService service) work,
  ) async => work(service);
  final handler = createApi(
    rooms,
    unitOfWork,
    stats,
    AvailabilityCache(InMemoryKeyValueStore()),
  );
  return (handler: handler, store: store);
}

/// A confirmation for the queue tests; the number only makes each one
/// different.
Confirmation aConfirmation(int number) => Confirmation(
  reservationId: 'R${101 + number}',
  guestEmail: 'guest$number@example.com',
  roomNumber: 'R7',
  checkIn: DateTime.utc(2026, 12, 1),
  checkOut: DateTime.utc(2026, 12, 2),
);

Future<Response> send(
  Handler app,
  String method,
  String path, [
  Object? body,
]) async => app(
  Request(
    method,
    Uri.parse('http://localhost$path'),
    body: body == null ? null : jsonEncode(body),
    headers: {'content-type': 'application/json'},
  ),
);

void main() {
  test('API: search answers 200 with the free rooms', () async {
    final response = await send(newApp(), 'GET', search);
    expect(response.statusCode, 200);
    expect(
      await response.readAsString(),
      '{"checkIn":"2026-11-12","checkOut":"2026-11-14","rooms":'
      '[{"number":"R7","type":"Standard"},{"number":"R8","type":"Deluxe"}],'
      '"next":null}',
    );
  });

  test('API: booking answers 201, then 409 for a shared night', () async {
    final app = newApp();
    final first = await send(app, 'POST', '/reservations', maya);
    expect(first.statusCode, 201);
    expect(
      await first.readAsString(),
      '{"id":"R101","status":"Confirmed","notificationFailed":false}',
    );
    final second = await send(app, 'POST', '/reservations', omar);
    expect(second.statusCode, 409);
    expect(jsonDecode(await second.readAsString())['title'], 'Unavailable');
  });

  test('API: wrong dates answer 400 with problem details', () async {
    final response = await send(newApp(), 'POST', '/reservations', {
      ...maya,
      'checkOut': '2026-11-12',
    });
    expect(response.statusCode, 400);
    expect(response.headers['content-type'], 'application/problem+json');
    expect(
      await response.readAsString(),
      '{"title":"InvalidDates","status":400,'
      '"detail":"checkOut must be after checkIn."}',
    );
  });

  test('API: cancel answers 204, then 404', () async {
    final app = newApp();
    await send(app, 'POST', '/reservations', maya);
    expect((await send(app, 'DELETE', '/reservations/R101')).statusCode, 204);
    final second = await send(app, 'DELETE', '/reservations/R101');
    expect(second.statusCode, 404);
    expect(jsonDecode(await second.readAsString())['title'], 'NotFound');
  });

  test('API: the second search is answered by the cache', () async {
    final app = newApp();
    final first = await send(app, 'GET', search);
    final second = await send(app, 'GET', search);
    expect(await second.readAsString(), await first.readAsString());
    expect(
      await (await send(app, 'GET', '/stats')).readAsString(),
      '{"searches":2,"databaseQueries":2,"cacheHits":1,"cacheMisses":1}',
    );
  });

  test('API: a booking and a cancel make the next search fresh', () async {
    final app = newApp();
    expect(await (await send(app, 'GET', search)).readAsString(), bothFree);
    expect((await send(app, 'POST', '/reservations', maya)).statusCode, 201);
    expect(await (await send(app, 'GET', search)).readAsString(), onlyR8);
    expect((await send(app, 'DELETE', '/reservations/R101')).statusCode, 204);
    expect(await (await send(app, 'GET', search)).readAsString(), bothFree);
  });

  // ---------------------------------------------------------------- P09
  test(
    'API: two bookings at the same moment give the room one reservation',
    () async {
      // Step 1's race, as a test. Both requests pass the pre-check; only one
      // may be saved.
      final app = newAppWithStore(slowStep: const Duration(milliseconds: 300));
      const sameStay = {
        'guestName': 'Omar',
        'guestEmail': 'omar@example.com',
        'room': 'R7',
        'checkIn': '2026-11-12',
        'checkOut': '2026-11-14',
      };

      // Started together, awaited together: Omar's check runs while Maya is
      // still in the gap.
      final answers = await Future.wait([
        send(app.handler, 'POST', '/reservations', maya),
        send(app.handler, 'POST', '/reservations', sameStay),
      ]);

      expect(answers.map((answer) => answer.statusCode).toList()..sort(), [
        201,
        409,
      ]);
      expect(
        app.store.countConfirmed(
          rooms[0],
          DateRange(DateTime.utc(2026, 11, 12), DateTime.utc(2026, 11, 14)),
        ),
        1,
      );
    },
  );

  test(
    'API: the store refuses an overlapping save even without the pre-check',
    () {
      // The promise the exclusion constraint keeps in PostgreSQL, kept by the
      // list store too. Nothing calls hasOverlap here: save itself must refuse.
      final store = InMemoryReservationStore();
      final stay = DateRange(
        DateTime.utc(2026, 11, 12),
        DateTime.utc(2026, 11, 14),
      );
      store.save(
        Reservation(
          'R101',
          const Guest('Maya', 'maya@example.com'),
          rooms[0],
          stay,
        ),
      );

      final overlapping = Reservation(
        'R102',
        const Guest('Omar', 'omar@example.com'),
        rooms[0],
        DateRange(DateTime.utc(2026, 11, 13), DateTime.utc(2026, 11, 15)),
      );
      expect(() => store.save(overlapping), throwsA(isA<OverlapRejected>()));
      expect(store.countConfirmed(rooms[0], stay), 1);
    },
  );

  // ---------------------------------------------------------------- P10
  test('Queue: a booking does not wait for a slow confirmation', () async {
    // The whole point of the queue: a one-second email must not cost the
    // guest a second.
    final slow = EmailNotificationSender(sendSeconds: 1);
    final notifications = QueuedNotificationSender(slow, capacity: 10);

    final watch = Stopwatch()..start();
    notifications.sendConfirmation(aConfirmation(1));
    watch.stop();

    expect(
      watch.elapsedMilliseconds,
      lessThan(100),
      reason: 'handing the email to the queue must be immediate',
    );
    expect(slow.sent, 0, reason: 'and the email has not been sent yet');
    expect(notifications.counts().accepted, 1);
    await notifications.close(drain: false);
  });

  test('Queue: a burst larger than the bound is refused and counted', () async {
    // Thirty confirmations into a queue of ten. The exact split depends on
    // whether the worker got a turn during the burst, so what is asserted is
    // what the bound promises rather than a number.
    final notifications = QueuedNotificationSender(
      EmailNotificationSender(sendSeconds: 1),
      capacity: 10,
    );

    for (var number = 0; number < 30; number++) {
      notifications.sendConfirmation(aConfirmation(number));
    }

    final counts = notifications.counts();
    expect(
      counts.accepted + counts.rejected,
      30,
      reason: 'every confirmation is accounted for',
    );
    expect(
      counts.queued,
      lessThanOrEqualTo(10),
      reason: 'the queue never grows past its bound',
    );
    expect(
      counts.rejected,
      greaterThan(0),
      reason: 'and the bound really did refuse some',
    );
    // Not an equality: a worker may be part-way through sending one job, so
    // it is neither queued nor completed yet. At most one per worker.
    final inFlight = counts.accepted - counts.completed - counts.queued;
    expect(
      inFlight,
      inInclusiveRange(0, 1),
      reason: 'at most one job per worker can be in flight',
    );
    await notifications.close(drain: false);
  });

  test('Queue: a drained shutdown finishes everything it accepted', () async {
    final slow = EmailNotificationSender(sendSeconds: 0.02);
    final notifications = QueuedNotificationSender(slow, capacity: 10);
    for (var number = 0; number < 10; number++) {
      notifications.sendConfirmation(aConfirmation(number));
    }

    await notifications.close(drain: true);

    final counts = notifications.counts();
    expect(counts.accepted, 10);
    expect(counts.completed, 10);
    expect(counts.queued, 0);
    expect(slow.sent, 10);
  });

  test('Page: GET / answers the booking page, built on the API', () async {
    final response = await send(newApp(), 'GET', '/');
    expect(response.statusCode, 200);
    expect(response.headers['content-type'], startsWith('text/html'));
    final page = await response.readAsString();
    expect(page, contains('<title>Hotel booking</title>'));
    for (final endpoint in [
      '/rooms/availability',
      "'/reservations'",
      '/reservations/',
      "'/stats'",
    ]) {
      expect(page, contains(endpoint));
    }
  });
}
