# Advanced Software Design and Architecture

Course assignments (PDP University), one folder per practice. All code is in **Dart** (SDK 3.14).

| Folder | Practice |
|---|---|
| [P01](P01/) | Course introduction workshop and project baseline (ticket-booking app), with an in-memory Dart model of the rules and 8 tests |
| [P02](P02/) | Watch a process live: Dart parent/child with `Process.start`, process-tree observation on Windows, worksheet |
| [P03](P03/) | Requirements R1–R6 and the first hotel-booking version: one Dart library, 6 tests, race demo (double booking through an `await` gap) |
| [P04](P04/) | Refactoring: `ReservationStore` and `NotificationSender` interfaces, SMS added without editing the service, R6 met, 8 tests |
| [P05](P05/) | Bounded contexts: quality scenarios S1–S6, 4 contexts, rule owners, context map (draw.io); P04 code unchanged, 8 tests |
| [P06](P06/) | Modular monolith: 4 modules (contract + `internal/`), wiring in `bin/main.dart`, Dart border checker for 3 rules, ADR-001, 12 tests |
| [P07](P07/) | HTTP API (shelf) + PostgreSQL 18: OpenAPI contract, 3 endpoints, 4 API tests, capacity estimate, booking survives a restart, 16 tests |
| [P08](P08/) | Measure, then cache: GET /stats, measurement tool, Redis cache-aside (TTL 30 s + version invalidation), stale result, hot key, ADR-002, 18 tests |
| [P09](P09/) | Two guests, one room: race tool, trace from the PostgreSQL log, four repairs measured (lock, FOR UPDATE, version, exclusion constraint), ADR-003, 20 tests |
| [P10](P10/) | The email out of the request: slow sender measured, bounded queue with a worker, counted rejections on GET /stats, drain on Ctrl+C, ADR-004, a booking page at http://localhost:5080/, 24 tests |

## Run

Each practice with code has its own Dart package. For example:

```text
cd P01/ticket_booking
dart pub get
dart test
```
