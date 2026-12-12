# P07 – The app gets an address and a database

The P06 app becomes a web app on http://localhost:5080 (shelf + shelf_router), and its reservations move into PostgreSQL 18 (package `postgres`). Three endpoints follow a hand-written OpenAPI contract, and Maya's booking survives a restart of the app.

| Path | Contents |
|---|---|
| [hotel-booking/lib/api.dart](hotel-booking/lib/api.dart) | **NEW** The HTTP API, outside the four modules: search, book, cancel, and `GET /openapi.yaml` |
| [hotel-booking/lib/rooms/internal/postgres_room_catalog.dart](hotel-booking/lib/rooms/internal/postgres_room_catalog.dart) | **NEW** Rooms from the `rooms` table |
| [hotel-booking/lib/reservations/internal/postgres_reservation_store.dart](hotel-booking/lib/reservations/internal/postgres_reservation_store.dart) | **NEW** Reservations in the `reservations` table, with `saveChanges()` (unit of work) |
| [hotel-booking/bin/main.dart](hotel-booking/bin/main.dart) | The wiring: no argument = the API on PostgreSQL; `--demo` and `--race` as before |
| [hotel-booking/test/api_test.dart](hotel-booking/test/api_test.dart) | **NEW** 4 API tests (no server, no database) |
| [hotel-booking/db/init.sql](hotel-booking/db/init.sql), [docker-compose.yml](hotel-booking/docker-compose.yml) | **NEW** The two tables, and PostgreSQL 18 in Docker |
| [hotel-booking/docs/openapi.yaml](hotel-booking/docs/openapi.yaml) | **NEW** The API contract: 3 operations, 5 error titles |
| [hotel-booking/docs/capacity.md](hotel-booking/docs/capacity.md), [tool/capacity.dart](hotel-booking/tool/capacity.dart) | **NEW** The capacity estimate, and the program that calculates it |
| [hotel-booking/docs/api-check.md](hotel-booking/docs/api-check.md), [docs/requests/](hotel-booking/docs/requests/) | **NEW** Seven requests ✓, the restart check ✓, and the three request bodies |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | **NEW** P07 sections: What changed, API decisions, Unit of work, API tests, After |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Tests, borders, demo, race, capacity, the API check run, extra checks, a test broken on purpose |

## Run

```text
cd hotel-booking
dart pub get
dart test                          # 16 tests: 8 behaviour + 4 architecture + 4 API
dart run tool/check_borders.dart   # Borders: 3 kept, 0 broken.
dart run bin/main.dart --demo      # the nine demo lines
dart run bin/main.dart --race      # still double-books (fixed in P09)
dart run bin/main.dart             # the API on http://localhost:5080 (needs PostgreSQL)
```

## The database

**With Docker** (as the course does): `docker compose up -d` in the hotel-booking folder, then `dart run bin/main.dart`.

**On this laptop** (no Docker): a separate PostgreSQL 18 instance, apart from the installed `postgresql-x64-18` service. Its data is in `C:\Users\Muhammadrizo\hotel-pg`, it listens on port 15432, and the user and password are `hotel` (for this laptop only). It was created once with `initdb` and `db/init.sql`. To use it again:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe" -D C:\Users\Muhammadrizo\hotel-pg -l C:\Users\Muhammadrizo\hotel-pg\server.log -o "-p 15432" start
```

```powershell
$env:HOTEL_DB_PORT = "15432"; dart run bin/main.dart
```

To stop the database when you are done:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe" -D C:\Users\Muhammadrizo\hotel-pg stop
```

To start again from an empty database, drop and re-create it, then run `db/init.sql`:

```powershell
$env:PGPASSWORD = "hotel"; & "C:\Program Files\PostgreSQL\18\bin\psql.exe" -h localhost -p 15432 -U hotel -d postgres -c "DROP DATABASE hotel;" -c "CREATE DATABASE hotel;"; & "C:\Program Files\PostgreSQL\18\bin\psql.exe" -h localhost -p 15432 -U hotel -d hotel -f db/init.sql
```

## Checklist

| Item | Done |
|---|---|
| docs/capacity.md: five assumptions, five results, two things to measure in P08 | ✅ |
| docker-compose.yml, db/init.sql: PostgreSQL with R7 and R8 | ✅ init.sql ran on PostgreSQL 18; docker-compose.yml not run (no Docker here) |
| docs/openapi.yaml: three operations, five error titles | ✅ (served by `GET /openapi.yaml`; not opened in the Swagger editor) |
| The Api file: three endpoints outside the four modules | ✅ `lib/api.dart` |
| Checks green | ✅ 16 tests: 8 behaviour + 4 architecture + 4 API |
| The PostgreSQL stores: internal code, only the wiring names them | ✅ |
| docs/api-check.md: seven ✓, the booking survived the restart | ✅ |
| docs/design-notes.md: P07 sections API decisions, API tests, After | ✅ |
