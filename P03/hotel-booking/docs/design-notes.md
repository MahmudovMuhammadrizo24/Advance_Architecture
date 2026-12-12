# Design notes

## P03 · First version: what the code looks like and what is wrong with it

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
Result on the P03 code: **6 tests, all passing** (`dart test`, see [../evidence/test-output.txt](../evidence/test-output.txt)).
All tests build the service through one helper, `newService()`, so P04 only has to change that one function.
