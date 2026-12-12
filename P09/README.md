# P09 – Two guests, one room

P08 left the app fast and still wrong: two guests who book the same room at the same moment both got it, while every test passed. P09 makes that happen on purpose, writes the interleaving down, tries four repairs, and keeps the one no code path can forget: an exclusion constraint in PostgreSQL.

| Run of `tool/race_http.dart` (Maya and Omar book R7, 12–14 Nov) | Maya | Omar | Confirmed rows |
|---|---|---|---|
| Before, one instance | 201 | 201 | 2 |
| Before, two instances (5080 and 5081) | 201 | 201 | 2 |
| After the constraint, one instance | 201 | 409 | 1 |
| After the constraint, two instances | 201 | 409 | 1 |

| Repair | Stopped it? | Cost measured here |
|---|---|---|
| In-process lock (the list store's check) | One instance yes, two no | Nothing, and worth nothing with two processes |
| `SELECT ... FOR UPDATE` on a guard row | Yes | Omar waited 0.87 s for a room he was never going to get |
| Optimistic version checking | Yes | Nobody waited; the loser did its work twice |
| Exclusion constraint (kept) | Yes | One table only, `btree_gist`, a violation to map, and a clean-up before it would switch on |

| Path | Contents |
|---|---|
| [hotel-booking/db/init.sql](hotel-booking/db/init.sql) | + `btree_gist`, the named constraint `reservations_no_overlap`, the `reservation_ids` sequence |
| [hotel-booking/lib/reservations/booking.dart](hotel-booking/lib/reservations/booking.dart) | `OverlapRejected`, `nextReservationId()`; a refused save becomes `Unavailable` |
| [hotel-booking/lib/reservations/internal/](hotel-booking/lib/reservations/internal/) | The list store refuses an overlap in `save`; the PostgreSQL store maps 23P01 and takes ids from the sequence |
| [hotel-booking/bin/main.dart](hotel-booking/bin/main.dart) | `HOTEL_SLOW_STEP` and `HOTEL_PORT` |
| [hotel-booking/tool/race_http.dart](hotel-booking/tool/race_http.dart) | **NEW** The race tool |
| [hotel-booking/tool/psql/](hotel-booking/tool/psql/) | **NEW** The Step 5 and Step 6 psql sessions, and a runner that prints them in time order |
| [hotel-booking/test/api_test.dart](hotel-booking/test/api_test.dart) | + 2 concurrency tests (8 API tests) |
| [hotel-booking/docs/interleaving.md](hotel-booking/docs/interleaving.md) | **NEW** The trace from PostgreSQL's own log, the anomaly, the four repairs and their costs |
| [hotel-booking/docs/adr-003-booking-concurrency.md](hotel-booking/docs/adr-003-booking-concurrency.md) | **NEW** ADR-003 |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | **NEW** P09 sections: What changed, Concurrency rule, After |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Every run of this practice |

## Run

```text
cd hotel-booking
dart pub get
dart test                          # 20 tests: 8 behaviour + 4 architecture + 8 API
dart run tool/check_borders.dart   # Borders: 3 kept, 0 broken.
dart run bin/main.dart --demo      # the nine demo lines
dart run bin/main.dart --race      # Only one guest has R7.
```

The race against the real app (PostgreSQL and Redis running, as in the [P08 README](../P08/README.md)), each in its own terminal:

```powershell
$env:HOTEL_DB_PORT = "15432"; $env:HOTEL_SLOW_STEP = "1"; dart run bin/main.dart
```

```powershell
$env:HOTEL_DB_PORT = "15432"; $env:HOTEL_SLOW_STEP = "1"; $env:HOTEL_PORT = "5081"; dart run bin/main.dart
```

```powershell
dart run tool/race_http.dart http://localhost:5081
```

Run it twice and the second time both get 409, because R7 is then already booked; the sequence also does not roll back, so ids keep counting up. Start from a fresh database (the P07 README has the commands) to see R101 again.

## Upgrading an existing database

`db/init.sql` runs only when a database is created. A database from P07 or P08 needs the same changes by hand, and the constraint only goes on once no room has two overlapping Confirmed reservations:

```sql
CREATE SEQUENCE reservation_ids START 101;
SELECT setval('reservation_ids', GREATEST(101, (SELECT count(*) FROM reservations) + 101), false);
CREATE EXTENSION IF NOT EXISTS btree_gist;
ALTER TABLE reservations ADD CONSTRAINT reservations_no_overlap
    EXCLUDE USING gist (room WITH =, daterange(check_in, check_out, '[)') WITH &&)
    WHERE (status = 'Confirmed');
```

## Checklist

| Check | Result |
|---|---|
| Checks green | ✅ 20 tests: 8 behaviour + 4 architecture + 8 API |
| `--race` | ✅ "Only one guest has R7." (it said "Double booking!") |
| The race tool, one instance | ✅ one 201, one 409 |
| The race tool, two instances | ✅ one 201, one 409 |
| psql: confirmed reservations for R7 | ✅ exactly one |
| A direct INSERT in psql | ✅ refused by `reservations_no_overlap` |
| docs/interleaving.md | ✅ the trace (from PostgreSQL's log) and all four repairs with their costs |
| docs/adr-003-booking-concurrency.md | ✅ decision, three rejected alternatives with costs (plus Serializable), consequences, when to revisit |
| db/init.sql | ✅ `btree_gist`, the named constraint, the id sequence; a fresh database has `reservations_no_overlap` |
| docker-compose.yml | Unchanged since P08; not run (no Docker here) |
