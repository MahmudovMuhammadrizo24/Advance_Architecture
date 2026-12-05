# Design notes

## P03 · First version: what the code looks like and what is wrong with it

### Structure
Everything lives in one file, `hotel_booking.py`:

| Class | Job |
|---|---|
| `DateRange` | The stay. `is_valid()` (R4) and `overlaps()` (half-open, R3) |
| `Guest`, `Room` | Plain data |
| `Reservation` | Id, guest, room, stay and status. `blocks(room, stay)` is the booking rule. `cancel()` implements R5 |
| `ReservationStore` | Keeps reservations in a Python list in memory |
| `EmailSender` | Simulated email: it only counts messages |
| `BookingService` | `find_free_rooms` (R1), `reserve` (R2–R4), `cancel` (R5) |

### Problem 1 · Race: two guests get the same room (breaks R3)
`python hotel_booking.py --race` output:

```text
Maya and Omar both book R7 for 12-14 Nov at the same moment...
Maya: Accepted R101
Omar: Accepted R102
Confirmed reservations for R7 on 12-14 Nov: 2
Double booking! Both requests checked before either one saved.
```

**Why:** `reserve()` does *check* (`has_overlap`) and then *save* as two separate steps. Omar's check ran while Maya was still between her check and her save, so both saw R7 as free.
Checking availability is not the same as reserving the room.
**Not fixed in P03.** Later practices (L06 and the concurrency labs) make the check and the save one atomic step.

### Problem 2 · BookingService is welded to EmailSender (blocks R6 and SMS)
`BookingService.__init__` takes a concrete `EmailSender`. This causes three problems:
- Adding SMS means editing `BookingService`.
- A test cannot swap in a sender that fails on purpose, so R6 cannot be tested.
- If sending fails after `store.save()`, the exception escapes `reserve()`. The booking is saved, but the caller sees a crash.

**Plan for P04:** put the sender behind an interface (`NotificationSender`), catch a failed send inside `reserve()` and report it in the result, and build the service with whichever sender is passed in.

### Problem 3 · Storage is a list in memory
Restarting the program loses every reservation. `BookingService` also depends on the concrete `ReservationStore`.
**Plan for P04:** a `ReservationStore` interface with an `InMemoryReservationStore` implementation. A later practice adds a database version.

### Problem 4 · Reservation ids come from the count
`R{101 + count()}` gives the same id to two concurrent requests, and it would also repeat if reservations were ever deleted. This is noted for later and is not fixed now.

### Step 2 safety net
Before refactoring, write tests that describe what P03 does today. They must pass before **and** after the refactoring.
Result on the P03 code: **6 tests, all passing** (`python -m unittest -v`).
