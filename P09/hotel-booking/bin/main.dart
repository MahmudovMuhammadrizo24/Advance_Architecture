// P09 - Hotel booking: the P08 API, with the booking rule protected in
// PostgreSQL. HOTEL_SLOW_STEP and HOTEL_PORT are for the race experiments.
//
// dart run bin/main.dart           -> the API on http://localhost:5080 (HOTEL_PORT)
// dart run bin/main.dart --demo    -> the P06 demo, with the data in lists
// dart run bin/main.dart --race    -> two guests book the same room at the same moment
import 'dart:async';
import 'dart:io';

import 'package:hotel_booking/api.dart';
import 'package:hotel_booking/api_cache.dart';
// The wiring: the only app file that imports the modules' internal code.
import 'package:hotel_booking/notifications/internal/senders.dart';
import 'package:hotel_booking/reservations/internal/in_memory_reservation_store.dart';
import 'package:hotel_booking/reservations/internal/postgres_reservation_store.dart';
import 'package:hotel_booking/reservations/reservations.dart';
import 'package:hotel_booking/rooms/internal/in_memory_room_catalog.dart';
import 'package:hotel_booking/rooms/internal/postgres_room_catalog.dart';
import 'package:hotel_booking/rooms/rooms.dart';
import 'package:postgres/postgres.dart'
    show Endpoint, Pool, PoolSettings, SslMode;
import 'package:redis/redis.dart' show RedisConnection;
import 'package:shelf/shelf_io.dart';

const r7 = Room('R7', 'Standard');
const r8 = Room('R8', 'Deluxe');
const maya = Guest('Maya', 'maya@example.com');
const omar = Guest('Omar', 'omar@example.com');
const nora = Guest('Nora', 'nora@example.com');

final catalog = InMemoryRoomCatalog([r7, r8]);

DateRange nov(int checkIn, int checkOut) => DateRange(
  DateTime.utc(2026, 11, checkIn),
  DateTime.utc(2026, 11, checkOut),
);

String names(List<Room> rooms) => rooms.join(', ');

/// Dart prints booleans as true/false; the course output says True, so the
/// demo spells it out.
String boolText(bool value) => value ? 'True' : 'False';

Future<void> main(List<String> args) async {
  if (args.contains('--race')) {
    await runRace();
  } else if (args.contains('--demo')) {
    await runDemo();
  } else {
    await runApi();
  }
}

Future<void> runApi() async {
  // PostgreSQL and Redis from docker-compose.yml on ports 5432 and 6379. Set
  // HOTEL_DB_PORT or HOTEL_REDIS_PORT when one runs on another port (this
  // laptop: PostgreSQL on 15432, see the P07 README).
  final port = int.parse(Platform.environment['HOTEL_DB_PORT'] ?? '5432');
  final pool = Pool.withEndpoints([
    Endpoint(
      host: 'localhost',
      port: port,
      database: 'hotel',
      username: 'hotel',
      password: 'hotel',
    ),
  ], settings: PoolSettings(sslMode: SslMode.disable));
  final rooms = await PostgresRoomCatalog(pool).all();
  final email = EmailNotificationSender();
  final stats = Stats();
  final redisPort = int.parse(
    Platform.environment['HOTEL_REDIS_PORT'] ?? '6379',
  );
  // One connection for the whole app; connecting stops here if Redis is not
  // running.
  final redis = await RedisConnection().connect('localhost', redisPort);
  final cache = AvailabilityCache(RedisKeyValueStore(redis));
  // Step 1 widens the gap between the check and the save (in seconds, such as
  // 1), so the race happens on every run. Not set: no extra pause.
  final slowStep = Duration(
    milliseconds:
        (double.parse(Platform.environment['HOTEL_SLOW_STEP'] ?? '0') * 1000)
            .round(),
  );

  // One request: a fresh store, counted for GET /stats; save what changed at
  // the end.
  Future<T> unitOfWork<T>(
    FutureOr<T> Function(BookingService service) work,
  ) async {
    final store = PostgresReservationStore(pool, rooms);
    final result = await work(
      BookingService(
        rooms,
        CountingReservationStore(store, stats),
        email,
        slowStep: slowStep,
      ),
    );
    await store.saveChanges();
    return result;
  }

  // Step 4 starts a second instance with HOTEL_PORT=5081, against the same
  // database and the same Redis.
  final apiPort = int.parse(Platform.environment['HOTEL_PORT'] ?? '5080');
  await serve(createApi(rooms, unitOfWork, stats, cache), 'localhost', apiPort);
  print(
    'Listening on http://localhost:$apiPort '
    '(PostgreSQL on port $port, Redis on port $redisPort, '
    'slow step ${slowStep.inMilliseconds} ms)',
  );
}

Future<void> runDemo() async {
  final store = InMemoryReservationStore();
  final email = EmailNotificationSender();
  final service = BookingService(catalog.all(), store, email);

  Future<String> free() async =>
      names(await service.findFreeRooms(nov(12, 14)));

  print('Free rooms 12-14 Nov: ${await free()}');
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
  print('Free rooms 12-14 Nov: ${await free()}');
  print('Maya cancels R101: ${boolText(await service.cancel('R101'))}');
  print('Free rooms 12-14 Nov: ${await free()}');
  print('Confirmation emails sent: ${email.sent}');
}

Future<void> runRace() async {
  final store = InMemoryReservationStore();
  // Each request now spends half a second between checking and saving.
  final service = BookingService(
    catalog.all(),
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
