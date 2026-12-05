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

---

## P04 · Refactoring: same behaviour, cleaner structure

**Goal:** make the code easy to change without changing what it does.
**Proof that nothing changed:** the demo prints exactly the same 9 lines as P03 (`evidence/demo-output.txt`), and the 6 Step 2 tests still pass.

### What changed

| Before (P03) | After (P04) | Why |
|---|---|---|
| One file `hotel_booking.py` | Package `hotel_booking/` with `domain.py`, `stores.py`, `notifications.py` and `booking.py`, plus `main.py` | Each file has one job |
| `BookingService(rooms, ReservationStore, EmailSender)`, concrete classes | `BookingService(rooms, store: ReservationStore, notifications: NotificationSender)`, two **protocols** | Dependency inversion: the service depends on what it needs, not on a concrete class |
| `ReservationStore` class | `ReservationStore` protocol and `InMemoryReservationStore` | P07 can add a PostgreSQL store without touching `BookingService` |
| `EmailSender` class | `NotificationSender` protocol, `EmailNotificationSender` and `SmsNotificationSender` | SMS was added as **one new class**. `BookingService` was not edited (open/closed) |
| A send error would escape `reserve()` | `try/except` after `save()`, returning `BookingResult(..., notification_failed=True)` | **R6 is now met** |
| Only `main` builds the objects | `main.py` is the one place that chooses the real store and sender | Tests build the service with fakes |

### Dependency direction

```text
main.py ──builds──► BookingService ──uses──► ReservationStore   (protocol) ◄── InMemoryReservationStore
                                    └─uses──► NotificationSender (protocol) ◄── Email / Sms / Fake sender
```

### Tests: 8 passing
The 6 Step 2 tests carry over unchanged, and 2 new tests were added:
- `test_a_failed_confirmation_keeps_the_booking`: a fake sender throws, but the result is still `Accepted R101`, `notification_failed` is True and 1 booking is saved (**R6**).
- `test_sms_confirmations_need_no_change_to_booking_service`: the SMS sender plugs in with no change to `BookingService`.

### Still not fixed (on purpose)
The race demo still double-books R7 (`evidence/race-output.txt`). Refactoring changes structure, not behaviour. The check-then-save gap is fixed in the concurrency practices.

---

# P06 design notes

## Before
- Tests: `python -m unittest -v` → 8 passing.
- Demo: `python main.py` → the nine lines (Free rooms R7, R8 … Confirmation emails sent: 2).
- Race: `python main.py --race` → "Double booking!" (2 Confirmed reservations for R7).

## Modules

| Module | Public contract (others may use) | Internal code (only the module, the wiring and the tests) |
|---|---|---|
| Rooms | `Room`, `RoomCatalog` (the room catalog promise) | `InMemoryRoomCatalog` |
| Reservations | `BookingService`, `BookingResult`, `Reservation`, `DateRange`, `Guest`, `ReservationStatus`, `ReservationStore` | `InMemoryReservationStore` |
| Payments | `PaymentStatus`, `PaymentService` | `SimulatedPaymentService` |
| Notifications | `Confirmation`, `NotificationSender` | `EmailNotificationSender`, `SmsNotificationSender` |

Python: one package per module (`hotel_booking/<module>/__init__.py` is the contract, `internal.py` holds the internal classes). `main.py` is the only app file that imports `internal`. The tests may import it too.

Notifications now gets its own `Confirmation` (reservation id, guest email, room number, check-in and check-out) instead of the `Reservation` class, so there is no dependency circle.

## Architecture rules
1. Reservations uses only the public contracts of other modules (never `*.internal`).
2. Rooms does not depend on any other module.
3. Payments and Notifications do not depend on Reservations.

They are checked by import-linter (`pyproject.toml`): `lint-imports` → "Contracts: 3 kept, 0 broken."

## Broken on purpose
Rule 1 failed when `booking.py` imported `hotel_booking.notifications.internal.EmailNotificationSender`. The message named `hotel_booking.reservations.booking -> hotel_booking.notifications.internal (l.8)`, and the result was "Contracts: 2 kept, 1 broken." The 8 behaviour tests stayed green. Only the architecture check saw the problem. After the line was removed, all 3 contracts were kept again.

## After
- Tests: 8 passing, plus `lint-imports` → 3 contracts kept.
- Demo: the same nine lines as before.
- Race: still "Double booking!" (P09 fixes it in the database).

---

# P07 design notes

## API decisions
- **Order of the free rooms:** text order of the room number (R10 comes before R7). The `after` cursor compares text too, so every client knows what "the next page" means.
- **What a client compares:** the `title` of a problem-details answer (Unavailable, InvalidDates, UnknownRoom, InvalidRequest, NotFound). `detail` is a sentence for people and may change.
- **Room type:** not a fixed list in the contract. It is catalog data from the `rooms` table (Standard, Deluxe …).
- The contract (`docs/openapi.yaml`) was written first, by hand. The API serves it at `GET /openapi.yaml`, and FastAPI's own generated docs are switched off.
- `hotel_booking/api.py` lives **outside** the four modules and uses only their public contracts, so the 3 import-linter contracts still pass. The endpoint checks only what `BookingService` cannot know (request shape, unknown room). Overlaps and date order are still decided by `BookingService`.

## API tests
| Test | Request | Expected answer |
|---|---|---|
| search | `GET /rooms/availability?checkIn=2026-11-12&checkOut=2026-11-14` | 200, R7 and R8, `"next":null` |
| book, then shared night | `POST /reservations` Maya R7 12–14, then Omar R7 13–15 | 201 `{"id":"R101",...}`, then 409 Unavailable |
| wrong dates | `POST /reservations` R8 15–15 | 400 InvalidDates, `application/problem+json` |
| cancel twice | `DELETE /reservations/R101` twice | 204, then 404 NotFound |

The API tests use the list store on purpose: they are fast and run on any laptop. PostgreSQL is checked by running the real app (`docs/api-check.md`).

## After
- Checks: `python -m unittest -v` → **12 tests OK** (8 behaviour + 4 API); `lint-imports` → **3 contracts kept**.
- `python main.py --demo` → the same nine lines; `python main.py --race` → still "Double booking!".
- `python main.py` → API on http://localhost:5080 backed by PostgreSQL. All 7 requests in `docs/api-check.md` match, and after a restart R7 is still booked (R101 Cancelled, R102 Confirmed in the `reservations` table).
- Unit of work: each request gets its own `Session` and `PostgresReservationStore`. `cancel()` changes the reservation in memory, and `save_changes()` writes the status and commits at the end of the request.

---

# P08 design notes

## Cache rule
Booking never reads the cache. `POST /reservations` and `DELETE /reservations/{id}` ask PostgreSQL through `BookingService`. Only `GET /rooms/availability` reads Redis (cache-aside). After a successful booking or cancel, `availability:version` is raised, so every older copy becomes unreachable. The 30 s TTL limits any copy that is ever missed.

## After
- Checks: `python -m unittest -v` → **14 tests OK** (8 behaviour + 6 API, including 2 cache tests); `lint-imports` → **3 contracts kept**.
- `GET /stats` counts searches, database queries, cache hits and misses. `tools/measure.py` sends 1,000 searches and prints the average, p95, total and the `/stats` difference.
- Measured: 2,000 → 2 database queries for 1,000 searches; average 2.5 → 0.8 ms; p95 3.3 → 1.2 ms (`docs/cache-experiment.md`).
- Stale result seen before invalidation (R7 still listed, but booking R7 gave 409); fresh after invalidation.
- `api_cache.py` and the counting store live in the API layer, outside the four modules, so the border checks are unchanged.
- `python main.py --demo` → the same nine lines; `--race` still double-books (P09).
