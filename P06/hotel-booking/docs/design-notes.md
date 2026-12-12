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
