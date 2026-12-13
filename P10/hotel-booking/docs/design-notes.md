# Design notes

## P03 · First version: what the code looked like and what was wrong with it

### Structure
Everything lives in one library, `lib/hotel_booking.dart`. The demo is in `bin/main.dart`.

| Class | Job |
|---|---|
| `DateRange` | The stay. `isValid` (R4) and `overlaps()` (half-open, R3) |
| `Guest`, `Room` | Plain data (`Room` compares by number and type) |
| `Reservation` | Id, guest, room, stay and status. `blocks(room, stay)` is the booking rule. `cancel()` implements R5 |
| `ReservationStore` | Keeps reservations in a Dart `List` in memory |
| `EmailSender` | Simulated email: it only counts messages |
| `BookingService` | `findFreeRooms` (R1), `reserve` (R2–R4), `cancel` (R5) |

### Problem 1 · Race: two guests get the same room (breaks R3)
`dart run bin/main.dart --race` output:

```text
Maya and Omar both book R7 for 12-14 Nov at the same moment...
Maya: Accepted R101
Omar: Accepted R102
Confirmed reservations for R7 on 12-14 Nov: 2
Double booking! Both requests checked before either one saved.
```

**Why:** `reserve()` does *check* (`hasOverlap`) and then *save* as two separate steps, with an `await` between them. Dart runs one isolate on one thread, so there are no threads to race. But every `await` hands control back to the event loop, and another request can run in that gap. Omar's check ran while Maya's request was waiting between her check and her save, so both saw R7 as free.
Checking availability is not the same as reserving the room.

In the demo the gap is a 500 ms delay that stands in for a database round trip. Even a zero delay is a gap: `await Future.delayed(Duration.zero)` still lets other work run first.

**Not fixed in P03.** Later practices make the check and the save one atomic step: in memory, by not awaiting between them; with a database, by a transaction or a constraint.

### Problem 2 · BookingService is welded to EmailSender (blocks R6 and SMS)
The `BookingService` constructor takes the concrete class `EmailSender`. This causes three problems:
- Adding SMS means editing `BookingService`.
- A test cannot swap in a sender that fails on purpose, so R6 cannot be tested.
- If sending throws after `store.save()`, the error escapes `reserve()`. The booking is saved, but the caller gets an error instead of `Accepted`.

**Plan for P04:** put the sender behind an interface (`abstract interface class NotificationSender`), catch a failed send inside `reserve()` and report it in the result, and build the service with whichever sender is passed in.

### Problem 3 · Storage is a list in memory
Restarting the program loses every reservation. `BookingService` also depends on the concrete `ReservationStore`.
**Plan for P04:** a `ReservationStore` interface with an `InMemoryReservationStore` implementation. A later practice adds a database version.

### Problem 4 · Reservation ids come from the count
`R${101 + store.count()}` gives the same id to two requests that save before either one is counted, and it would also repeat if reservations were ever deleted. In the race demo the ids happen to differ (R101, R102) only because the saves run one after another. This is noted for later and is not fixed now.

### Step 2 safety net
Before refactoring, write tests that describe what P03 does today. They must pass before **and** after the refactoring.
Result on the P03 code: **6 tests, all passing** (`dart test`, see [P03 evidence/test-output.txt](../../../P03/hotel-booking/evidence/test-output.txt); the unchanged file is kept in [../step2/](../step2/)).
All tests build the service through one helper, `newService()`, so P04 only has to change that one function.

---

## P04 · Refactoring: same behaviour, cleaner structure

**Goal:** make the code easy to change without changing what it does.
**Proof that nothing changed:** the demo prints exactly the same 9 lines as P03 (compared with `diff`: identical, see `evidence/demo-output.txt`), and the 6 Step 2 tests still pass with only `newService()` changed.

### What changed

| Before (P03) | After (P04) | Why |
|---|---|---|
| One library `lib/hotel_booking.dart` | `lib/src/domain.dart`, `stores.dart`, `notifications.dart` and `booking.dart`; `lib/hotel_booking.dart` only exports them | Each file has one job |
| `BookingService(rooms, ReservationStore, EmailSender)`, concrete classes | `BookingService(rooms, ReservationStore store, NotificationSender notifications)`, two **interfaces** (`abstract interface class`) | Dependency inversion: the service depends on what it needs, not on a concrete class |
| `ReservationStore` class | `ReservationStore` interface and `InMemoryReservationStore` | P07 can add a PostgreSQL store without touching `BookingService` |
| `EmailSender` class with a synchronous method | `NotificationSender` interface with `Future<void> sendConfirmation(...)`, `EmailNotificationSender` and `SmsNotificationSender` | SMS was added as **one new class**. `BookingService` was not edited (open/closed). Async because a real sender waits for the network |
| A send error would escape `reserve()` | `try { await ... } on Object` after `save()`, returning `BookingResult(..., notificationFailed: true)` | **R6 is now met** |
| Tests could only use the real email class | `bin/main.dart` is the one place that chooses the real store and sender | Tests build the service with fakes |

`abstract interface class` means other code can only `implement` it, not `extend` it, so a sender cannot inherit hidden behaviour.
The `await` inside the `try` matters: without it, an error from the sender's `Future` would not be caught there.

### Dependency direction

```text
bin/main.dart ──builds──► BookingService ──uses──► ReservationStore   (interface) ◄── InMemoryReservationStore
                                          └─uses──► NotificationSender (interface) ◄── Email / Sms / Fake sender
```

### Tests: 8 passing
The 6 Step 2 tests carry over; only `newService()` changed (it now takes a `FakeNotificationSender`, and the confirmation test checks `['R101', 'R102']` instead of a count). 2 new tests were added:
- `R6: a failed confirmation keeps the booking`: a fake sender throws, but the result is still `Accepted R101`, `notificationFailed` is true and 1 booking is saved (**R6**).
- `SMS confirmations need no change to BookingService`: the SMS sender plugs in with no change to `BookingService`.

The original Step 2 file is kept unchanged in `step2/`. It is written against the P03 API, so it is excluded from analysis here and runs in P03.

### Still not fixed (on purpose)
The race demo still double-books R7 (`evidence/race-output.txt`). Refactoring changes structure, not behaviour. The `await` gap between check and save is fixed in the concurrency practices. Problem 4 (ids from the count) is also still open.

---

# P06 design notes

## Before
- Tests: `dart test` → 8 passing.
- Demo: `dart run bin/main.dart` → the nine lines (Free rooms R7, R8 … Confirmation emails sent: 2).
- Race: `dart run bin/main.dart --race` → "Double booking!" (2 Confirmed reservations for R7).

## Modules

| Module | Public contract (others may use) | Internal code (only the module, the wiring and the tests) |
|---|---|---|
| Rooms | `lib/rooms/rooms.dart`: `Room`, `RoomCatalog` (the room catalog promise) | `lib/rooms/internal/`: `InMemoryRoomCatalog` |
| Reservations | `lib/reservations/reservations.dart`: `BookingService`, `BookingResult`, `Reservation`, `DateRange`, `Guest`, `ReservationStatus`, `ReservationStore` | `lib/reservations/internal/`: `InMemoryReservationStore` |
| Payments | `lib/payments/payments.dart`: `PaymentStatus`, `PaymentService` | `lib/payments/internal/`: `SimulatedPaymentService` |
| Notifications | `lib/notifications/notifications.dart`: `Confirmation`, `NotificationSender` | `lib/notifications/internal/`: `EmailNotificationSender`, `SmsNotificationSender` |

Dart: one folder per module. `<module>.dart` is the contract, `internal/` holds the internal classes. `bin/main.dart` is the only app file that imports `internal/`. The tests may import it too.

Notifications now gets its own `Confirmation` (reservation id, guest email, room number, check-in and check-out) instead of the `Reservation` class, so there is no dependency circle.

`PaymentService.takeDeposit` takes the amount in whole cents (`int`), because Dart has no built-in decimal type and a `double` would round money.

## Architecture rules
1. Reservations uses only the public contracts of other modules (never `<module>/internal/`).
2. Rooms does not depend on any other module.
3. Payments and Notifications do not depend on Reservations.

Dart has no import-linter, so `tool/border_check.dart` reads the `import`, `export` and `part` lines of every file in `lib/`, resolves them to paths and checks the 3 rules.
- `dart run tool/check_borders.dart` → "Borders: 3 kept, 0 broken." ([evidence/borders-green.txt](../evidence/borders-green.txt))
- `test/architecture_test.dart` runs the same check inside `dart test`, plus one test that makes sure the checker really sees imports (so an empty result cannot pass by accident).

## Broken on purpose
Rule 1 failed when line 2 of `lib/reservations/booking.dart` imported `../notifications/internal/senders.dart`. The message named `reservations/booking.dart -> notifications/internal/senders.dart (l.2)`, and the result was "Borders: 2 kept, 1 broken." (exit code 1). ([evidence/borders-broken-on-purpose.txt](../evidence/borders-broken-on-purpose.txt))
- The 8 behaviour tests stayed green. Only the border test failed (11 passed, 1 failed).
- `dart analyze` only warned "Unused import". If the import had been used, the analyzer would have said nothing: it does not know our borders.

After the line was removed, all 3 borders were kept again.

## After
- Tests: 12 passing (8 behaviour + 3 borders + 1 checker self-test), and `dart run tool/check_borders.dart` → 3 kept.
- Demo: the same nine lines as before (compared with `diff`).
- Race: still "Double booking!" (P09 fixes it in the database).

---

# P07 design notes

## Before
- Tests: `dart test` → 12 passing (8 behaviour + 3 borders + 1 checker self-test).
- The app is a console program: no address to send a search to, and every reservation is lost when it stops.

## What changed
| Part | P07 change |
|---|---|
| `pubspec.yaml` | + shelf 1.4.3, shelf_router 1.1.5, postgres 3.5.20 |
| `lib/api.dart` | **NEW**, outside the four modules: `GET /rooms/availability`, `POST /reservations`, `DELETE /reservations/{id}`, `GET /openapi.yaml` |
| `lib/rooms/rooms.dart` | `RoomCatalog.all()` returns `FutureOr<List<Room>>`: a list answers at once, the database later |
| `lib/reservations/booking.dart` | Every `ReservationStore` method returns `FutureOr`, and `BookingService` awaits each answer. `findFreeRooms` and `cancel` are now `async`. The booking rule did not change |
| `lib/rooms/internal/postgres_room_catalog.dart` | **NEW**: `SELECT number, type FROM rooms` |
| `lib/reservations/internal/postgres_reservation_store.dart` | **NEW**: the store promise in SQL, plus `saveChanges()` for the unit of work |
| `bin/main.dart` | No argument starts the API on http://localhost:5080 with the PostgreSQL stores; `--demo` and `--race` keep the lists |
| `db/init.sql`, `docker-compose.yml` | **NEW**: the two tables (one per module, no foreign key) and PostgreSQL 18 |

`lib/api.dart` uses only the public contracts, so the three border rules needed nothing new. The PostgreSQL classes are internal code, and only `bin/main.dart` names them.

## API decisions
- **Order of free rooms:** text order of the room number, so R10 comes before R7. `after` compares text the same way, so a client can always continue from `next`.
- **What a client compares:** the `title` of an error (Unavailable, InvalidDates, UnknownRoom, InvalidRequest, NotFound). `detail` is a sentence for people and may change.
- **Room types:** not a fixed list in the API. They are catalog data from the rooms table, so a new type needs no API change.

The endpoint only checks what `BookingService` cannot know: the shape of the request, real dates, and whether the room exists. Overlaps and dates in the wrong order are still decided by `BookingService`, so the rule stays in one place.

## Unit of work
Each request gets a fresh `PostgresReservationStore`. `save` inserts at once (so a second R101 is refused by the primary key). `find` remembers each reservation it hands out with its status; `cancel` only changes the object in memory; `saveChanges()` at the end of the request writes `UPDATE ... SET status` for every reservation whose status changed.

## API tests
A shelf app is a function from `Request` to `Response`, so `test/api_test.dart` calls it directly with the list store: no server, no network, no database.

| Test | Request | Expected |
|---|---|---|
| Search | GET /rooms/availability?checkIn=2026-11-12&checkOut=2026-11-14 | 200 and the exact body with R7 and R8 |
| Book, then book again | POST Maya R7 12–14 Nov; POST Omar R7 13–15 Nov | 201 `{"id":"R101",...}`, then 409 Unavailable |
| Wrong dates | POST with checkOut equal to checkIn | 400 InvalidDates as `application/problem+json` |
| Cancel twice | POST Maya, DELETE /reservations/R101 twice | 204, then 404 NotFound |

Broken on purpose: changing the expected 409 to 201 made the second test fail (`Expected: <201> Actual: <409>`), then it was changed back ([../evidence/api-test-broken-on-purpose.txt](../evidence/api-test-broken-on-purpose.txt)).

## Running PostgreSQL without Docker
This laptop has no Docker. `docker-compose.yml` is kept exactly as the course gives it, but the checks ran on a separate PostgreSQL 18 instance (its own data folder, port 15432, user and password `hotel`), created with `initdb` and filled with the same `db/init.sql`. The app reads the port from `HOTEL_DB_PORT`, as the sheet allows when 5432 is taken. The P07 README has the commands.

## Windows finding: stopping the app
After the first stop, the "stopped" app still answered on port 5080. As in P02, `dart.exe` is only a launcher: stopping it left the `dartvm.exe` child that runs `bin/main.dart` listening. Only after that process was stopped was port 5080 free. A restart check must therefore confirm the port is free, or it can "pass" without a restart at all.

## After
- Tests: `dart test` → **16 passing**: 8 behaviour + 4 architecture + 4 API ([../evidence/test-output.txt](../evidence/test-output.txt)). The course's Dart version counts 15 (its border check has no self-test).
- Borders: 3 kept, 0 broken.
- Demo: the same nine lines as before, except that `Maya cancels R101` now prints `True`, as the course output does (P03–P06 printed Dart's `true`).
- API on PostgreSQL: the seven requests and the restart check all gave exactly the expected answers ([api-check.md](api-check.md)).
- Race: still "Double booking!" (P09 fixes it in the database).
- Open for P08: at the peak, 3.33 searches a second ask PostgreSQL 40 questions each, 133 queries a second for answers that hardly change.

---

# P08 design notes

## Before
- Tests: `dart test` → 16 passing (8 behaviour + 4 architecture + 4 API).
- Every search asked PostgreSQL once per room, and nobody had measured it yet.

## What changed
| Part | P08 change |
|---|---|
| `pubspec.yaml` | + redis 4.1.0 |
| `lib/api.dart` | `Stats` (four counters), `CountingReservationStore` (counts every store call), `GET /stats`; the search reads Redis first; a 201 booking and a 204 cancel raise the version |
| `lib/api_cache.dart` | **NEW** `KeyValueStore` (GET, SET with EX, INCR), `RedisKeyValueStore`, `AvailabilityCache` (key, TTL 30 s, version) |
| `bin/main.dart` | The wiring puts the counting store around the PostgreSQL store and connects to Redis (`HOTEL_REDIS_PORT`, default 6379) |
| `test/api_test.dart` | The helper counts too and gets a cache on a map; + 2 cache tests |
| `tool/measure.dart` | **NEW** 1,000 searches, then average, p95, total and the `GET /stats` difference |
| `docs/openapi.yaml` | Version 1.1.0, `GET /stats` and the `Stats` schema |
| `docker-compose.yml` | + the `cache` service (`redis:8`, no volume) |

The four modules and `BookingService` did not change. The new code sits next to the Api file and in the wiring, so the border rules needed nothing new.

## Cache rule
Booking and cancelling never read the cache: `BookingService` always asks PostgreSQL. A copy in Redis can mislead a search for at most 30 seconds, but it never decides a booking.

## Details worth knowing
- **Counters:** a plain `++` is exact in Dart, because one isolate runs one request's code at a time.
- **Invalidation order:** the version is raised after the unit of work has saved the change. Raised earlier, a search in between could store the old answer under the new version.
- **An empty answer:** when no room is free, the copy is the empty string. The search turns it back into an empty list (`cached.isEmpty`), checked on PostgreSQL + Redis ([../evidence/redis-down.txt](../evidence/redis-down.txt), last part).
- **Redis restarts without data:** the version starts at 0 again. That is safe, because the old copies are gone too.

## After
- Tests: `dart test` → **18 passing**: 8 behaviour + 4 architecture + 6 API ([../evidence/test-output.txt](../evidence/test-output.txt)). The course's Dart version counts 17 (its border check has no self-test).
- Borders: 3 kept, 0 broken.
- Measurements, stale result, invalidation, hot key and Redis down: [cache-experiment.md](cache-experiment.md). Decision: [adr-002-cache-availability.md](adr-002-cache-availability.md).
- Demo: the same nine lines. Race: still "Double booking!" (P09 fixes it in PostgreSQL).
- Open for P09: searches no longer load the database; bookings now set its limit, and two bookings for R7 at the same moment can still both pass the check.

---

# P09 design notes

## Before
- Tests: `dart test` → 18 passing, and every one of them sends one request at a time.
- `tool/race_http.dart` (two bookings for R7, 500 ms apart, `HOTEL_SLOW_STEP=1`) double-booked R7 on every run, with one instance and with two ([interleaving.md](interleaving.md)).

## What changed
| Part | P09 change |
|---|---|
| `lib/reservations/booking.dart` | + `OverlapRejected`; the store contract gains `nextReservationId()` and the promise that `save` refuses an overlap; `reserve` takes the id from the store and turns `OverlapRejected` into `Unavailable` |
| `lib/reservations/internal/in_memory_reservation_store.dart` | `nextReservationId()` counts; `save` refuses an overlap (no lock needed in Dart: no `await` between the check and the add) |
| `lib/reservations/internal/postgres_reservation_store.dart` | `nextReservationId()` from the `reservation_ids` sequence; `save` turns SQLSTATE 23P01 on `reservations_no_overlap` into `OverlapRejected` and rethrows every other error |
| `lib/api.dart` | The counting store passes `nextReservationId()` on (and counts it: one question to PostgreSQL) |
| `bin/main.dart` | `HOTEL_SLOW_STEP` (seconds, the pause between check and save) and `HOTEL_PORT` (a second instance on 5081) |
| `db/init.sql` | + `btree_gist`, the named exclusion constraint, and the id sequence |
| `tool/race_http.dart` | **NEW** the race tool |
| `tool/psql/` | **NEW** the Step 5 and Step 6 sessions as psql scripts, and `merge-timeline.sh` that runs two at once and prints them in time order |
| `test/api_test.dart` | + `newAppWithStore()` and 2 concurrency tests |

The booking rule itself, and the four modules' borders, did not change. The pre-check in `reserve` stays in front of the constraint.

## Concurrency rule
The booking rule is enforced where every writer must pass: the exclusion constraint `reservations_no_overlap` in PostgreSQL. The pre-check in `BookingService.reserve` only makes the ordinary refusal readable; it is not what keeps the rule true.

## Details worth knowing
- **The id was a second race.** `R${101 + count}` could give two requests the same id; then the second INSERT fails on the primary key, the wrong error for the wrong reason. The sequence never hands out a number twice and never rolls back, so ids can have gaps (a refused booking used up R102).
- **No BEGIN/COMMIT in this app.** The `postgres` pool runs each statement as its own transaction, and in the race both requests even used the same connection. The race needs no parallel connections, only a gap between check and save.
- **Only one error is mapped.** 23P01 on `reservations_no_overlap` becomes `OverlapRejected` and 409. A duplicate id (23505 on `reservations_pkey`) was provoked on purpose and stayed a 500, so a real bug is not hidden behind "room taken" ([../evidence/duplicate-id-is-not-409.txt](../evidence/duplicate-id-is-not-409.txt)).
- **Cancelled rows block nothing.** The constraint has `WHERE (status = 'Confirmed')`; a Cancelled row for the same nights was accepted in psql.
- **The new tests have teeth.** With the list store's check switched off, both new tests failed (`[201, 201]` instead of `[201, 409]`) ([../evidence/list-store-check-removed-on-purpose.txt](../evidence/list-store-check-removed-on-purpose.txt)).
- **Steps 5 and 6 ran in a scratch database** (`hotel_lab`, the same tables plus `room_booking_guard`), so the main database kept Step 4's double booking for Step 7. `hotel_lab` was dropped afterwards, which is the sheet's "the guard table comes out again".

## After
- Tests: `dart test` → **20 passing**: 8 behaviour + 4 architecture + 8 API ([../evidence/test-output.txt](../evidence/test-output.txt)). The course's Dart version counts 19 (its border check has no self-test).
- Borders: 3 kept, 0 broken.
- `--race` (lists, one process): "Only one guest has R7." (it said "Double booking!").
- The race tool, one instance and two instances: Maya 201, Omar 409, one Confirmed row. A direct INSERT in psql is refused by `reservations_no_overlap`.
- Decision: [adr-003-booking-concurrency.md](adr-003-booking-concurrency.md). Trace and the four repairs with their costs: [interleaving.md](interleaving.md).
- Open for P10: a booking still waits for the confirmation email inside the request.

---

# P10 design notes

## Before
- Tests: `dart test` → 20 passing. The booking rule was true (P09), but the request waited for the confirmation email: with a one-second mail server, one booking took 1.16 s and a burst of 30 took 31.1 s ([queue-trace.md](queue-trace.md)).

## What changed
| Part | P10 change |
|---|---|
| `lib/notifications/notifications.dart` | `sendConfirmation` may answer at once or with a Future (`FutureOr`); + `NotificationCounts` and `CountingNotificationSender` |
| `lib/notifications/internal/senders.dart` | `EmailNotificationSender(sendSeconds:)`, from `HOTEL_EMAIL_SECONDS` |
| `lib/notifications/internal/queued.dart` | **NEW** `QueuedNotificationSender`: bounded queue, one or more workers, four counters, `close(drain:)` |
| `lib/api.dart` | `GET /stats` adds the four notification counters when the app is wired with a queue |
| `web/index.html`, `lib/api.dart` | **NEW, extra** A booking page at `GET /`: find free rooms, book, cancel, and `GET /stats` every second |
| `bin/main.dart` | Wraps the email sender in the queue (`HOTEL_QUEUE_CAPACITY`, `HOTEL_WORKERS`); on Ctrl+C stops accepting, drains for at most `HOTEL_DRAIN_SECONDS`, and reports |
| `docs/openapi.yaml` | Version 1.2.0: four new properties on `Stats` |
| `tool/burst.dart` | **NEW** 30 bookings as fast as possible, then `GET /stats` |
| `tool/shutdown_demo.dart` | **NEW** the queue's `close()` with and without the drain, in one process |
| `test/api_test.dart` | + 3 queue tests, + 1 page test |

`BookingService` did not change: it already awaited the sender (since P04, in Dart), and the queue keeps the same `NotificationSender` promise. The --demo and --race paths still use the plain email sender.

## Choosing a concurrency model
- **Rejected, actor:** this work is one email per booking, not per-room state; an actor per room would also move the booking rule out of the database (ADR-003).
- **Rejected, reactive pipeline:** there is only one stage.
- **Rejected, fork-join:** nobody waits for the email; it is not part of the booking.
- **Rejected, structured concurrency:** the email must outlive the request that caused it.
- **Rejected, software transactional memory:** there is no shared state to compose; the queue is the only shared thing.
- **Kept, a bounded queue with one worker:** the request does not own the work, it has one stage, and it needs a limit; this is the simplest shape with all three.
- **What it still cannot do:** survive the process dying. A killed process loses everything queued, and nothing records it (P17: transactional outbox).

## Details worth knowing
- **No locks.** One Dart isolate runs one piece of code at a time, so checking the length and adding to the queue cannot interleave; plain counters are exact.
- **In flight.** A worker that has taken a job is neither queued nor completed until the send ends, so `accepted − completed − queued` can be 1 per worker. The tests assert that range, not an equality.
- **11 and 19 over HTTP, 10 and 20 in-process.** Over HTTP the worker got one turn during the burst; driven directly in a test it did not. Only the invariants are stable.
- **Shutdown order.** Stop accepting first, so the queue stops growing; then drain with a limit; then report. The report counts "will not be sent" as `accepted − completed`, which includes the job in flight (the first version counted only the queued ones and was one short).
- **Windows.** The shutdown hook only works if Ctrl+C reaches the process: started from Git Bash it never did, started from PowerShell it did.

## After
- Tests: `dart test` → **24 passing**: 8 behaviour + 4 architecture + 12 API ([../evidence/test-output.txt](../evidence/test-output.txt)). The course's Dart version counts 22 (its border check has no self-test, and it has no booking page).
- Borders: 3 kept, 0 broken. Demo: the nine lines. `--race`: "Only one guest has R7."
- One booking with a one-second mail server: 17 ms (warm). A burst of 30: all 30 booked, 11 emails accepted, 19 refused and counted, never more than 10 queued.
- Decision: [adr-004-notification-concurrency.md](adr-004-notification-concurrency.md). Measurements: [queue-trace.md](queue-trace.md).
- Booking page (extra, not asked by the sheet): one HTML file with no libraries, served by the app at `GET /` so it shares the API's origin and needs no CORS. It is one more client of the HTTP contract, like `tool/burst.dart`: it calls only the four endpoints in `openapi.yaml` and knows nothing about the modules. Checked by hand: [../evidence/web-page-check.txt](../evidence/web-page-check.txt).
