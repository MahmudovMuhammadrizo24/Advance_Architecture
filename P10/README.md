# P10 – The guest is waiting for an email

P09 made the booking rule true and left the booking slow: the request waited for the confirmation email. P10 measures that, moves the email to a background worker, finds the new failure (an unbounded queue), puts a limit on it, counts what the limit refuses, and drains the queue on shutdown.

| Measured (one-second mail server) | Email inside the request | Bounded queue (10), one worker |
|---|---|---|
| One booking | 1.16 s | 17 ms warm (92 ms cold) |
| A burst of 30 bookings | 31.1 s, all 30 booked | 0.5 s, all 30 booked |
| Confirmations after the burst | 30 sent, one by one, inside the requests | 11 accepted, 19 refused and counted, never more than 10 queued |
| Unbounded queue (capacity 10000) | | 30 accepted, 29 waiting in memory, nothing refused |
| Ctrl+C after the burst | | Stops accepting, drains: accepted 11 = completed 11 |
| Killed after the burst | | 30 rooms in PostgreSQL, the 10 queued emails gone without a trace |

| Path | Contents |
|---|---|
| [hotel-booking/lib/notifications/internal/queued.dart](hotel-booking/lib/notifications/internal/queued.dart) | **NEW** `QueuedNotificationSender`: the bounded queue, the worker, the four counters, `close(drain:)` |
| [hotel-booking/lib/notifications/notifications.dart](hotel-booking/lib/notifications/notifications.dart) | `FutureOr` send, `NotificationCounts`, `CountingNotificationSender` |
| [hotel-booking/lib/notifications/internal/senders.dart](hotel-booking/lib/notifications/internal/senders.dart) | `EmailNotificationSender(sendSeconds:)` |
| [hotel-booking/lib/api.dart](hotel-booking/lib/api.dart) | `GET /stats` with the four notification counters |
| [hotel-booking/bin/main.dart](hotel-booking/bin/main.dart) | The queue in the wiring; Ctrl+C: stop accepting, drain with a limit, report |
| [hotel-booking/tool/burst.dart](hotel-booking/tool/burst.dart), [tool/shutdown_demo.dart](hotel-booking/tool/shutdown_demo.dart) | **NEW** The burst tool, and the shutdown demo |
| [hotel-booking/test/api_test.dart](hotel-booking/test/api_test.dart) | + 3 queue tests and 1 page test (12 API tests) |
| [hotel-booking/web/index.html](hotel-booking/web/index.html) | **NEW** A booking page at `http://localhost:5080/`: search, book, cancel, and GET /stats live. It only calls the API |
| [hotel-booking/docs/queue-trace.md](hotel-booking/docs/queue-trace.md) | **NEW** Before, with a queue, unbounded, bounded, shutdown, what it still loses |
| [hotel-booking/docs/adr-004-notification-concurrency.md](hotel-booking/docs/adr-004-notification-concurrency.md) | **NEW** ADR-004 |
| [hotel-booking/docs/openapi.yaml](hotel-booking/docs/openapi.yaml) | Version 1.2.0: four notification counters on `Stats` |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | **NEW** P10 sections, including the six concurrency shapes |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Every run of this practice |

## Run

```text
cd hotel-booking
dart pub get
dart test                          # 24 tests: 8 behaviour + 4 architecture + 12 API
dart run tool/check_borders.dart   # Borders: 3 kept, 0 broken.
dart run tool/shutdown_demo.dart   # close() with and without the drain
dart run bin/main.dart --demo      # the nine demo lines
dart run bin/main.dart --race      # Only one guest has R7.
```

With PostgreSQL and Redis running (see the [P08 README](../P08/README.md)), start the app from **PowerShell** (when it was started through Git Bash on this laptop, Ctrl+C did not reach it at all, so the drain could not run):

```powershell
$env:HOTEL_DB_PORT = "15432"; $env:HOTEL_EMAIL_SECONDS = "1"; dart run bin/main.dart
```

```powershell
dart run tool/burst.dart
```

Open **http://localhost:5080/** in a browser for the booking page: find free rooms, book, cancel, and watch the queue counters change every second. The page is served by the app (from `web/index.html`, so start the app inside `hotel-booking`) and uses only the endpoints in `docs/openapi.yaml`; opened as a plain file it cannot reach the API.

Then press Ctrl+C in the app's terminal and read what it prints. Settings: `HOTEL_EMAIL_SECONDS` (mail server delay), `HOTEL_QUEUE_CAPACITY` (default 10), `HOTEL_WORKERS` (default 1), `HOTEL_DRAIN_SECONDS` (default 30). The burst books 1–15 December, so empty the database between runs (P07 README) or every booking will be 409.

## Checklist

| Check | Result |
|---|---|
| Checks green | ✅ 24 tests |
| A booking with HOTEL_EMAIL_SECONDS=1 | ✅ 201 in 17 ms (warm), not a second |
| The burst tool | ✅ all 30 bookings accepted; 19 confirmations refused and counted |
| GET /stats | ✅ four notification counters next to the four cache counters |
| accepted + rejected | ✅ exactly 30 after a burst of 30 (11 + 19) |
| queued | ✅ never above 10 |
| After the worker catches up | ✅ accepted 11 = completed 11, queued 0 |
| Ctrl+C | ✅ drains the queue and says so (a real Ctrl+C sent to the running app) |
| docs/queue-trace.md | ✅ before, unbounded, bounded, shutdown, what it still loses |
| Booking page (extra, not in the sheet) | ✅ booked R7 in 71 ms, the email sent a second later, cancel 204, unknown id 404 ([evidence/web-page-check.txt](hotel-booking/evidence/web-page-check.txt)) |
| docs/adr-004-notification-concurrency.md | ✅ the model, five rejected shapes, consequences, when to revisit |
