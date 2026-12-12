# P08 – Measure the search, then make it fast

The P07 search asked PostgreSQL once per room. P08 measures it (`GET /stats` and `tool/measure.dart`), caches it in Redis (cache-aside, TTL 30 s, a version raised by every booking and cancel), measures again, and finds where a cache may be wrong.

| Run (1,000 searches, 12–14 Nov) | Database queries | Cache hits | Average | p95 |
|---|---|---|---|---|
| No cache | 2,000 | 0 | 12.8 ms | 23.9 ms |
| Cache-aside, TTL 30 s | 2 | 999 | 3.0 ms | 4.6 ms |

| Path | Contents |
|---|---|
| [hotel-booking/lib/api.dart](hotel-booking/lib/api.dart) | `Stats`, `CountingReservationStore`, `GET /stats`, cache-aside in the search, invalidation in POST and DELETE |
| [hotel-booking/lib/api_cache.dart](hotel-booking/lib/api_cache.dart) | **NEW** `KeyValueStore`, `RedisKeyValueStore`, `AvailabilityCache` |
| [hotel-booking/bin/main.dart](hotel-booking/bin/main.dart) | The wiring: the counting store, and one Redis connection |
| [hotel-booking/tool/measure.dart](hotel-booking/tool/measure.dart) | **NEW** The measurement tool |
| [hotel-booking/test/api_test.dart](hotel-booking/test/api_test.dart) | + 2 cache tests (6 API tests) |
| [hotel-booking/docs/cache-experiment.md](hotel-booking/docs/cache-experiment.md) | **NEW** Measurements, stale result, after invalidation, hot key, Redis down |
| [hotel-booking/docs/adr-002-cache-availability.md](hotel-booking/docs/adr-002-cache-availability.md) | **NEW** ADR-002 |
| [hotel-booking/docs/openapi.yaml](hotel-booking/docs/openapi.yaml) | Version 1.1.0 with `GET /stats` |
| [hotel-booking/docker-compose.yml](hotel-booking/docker-compose.yml) | + the `cache` service (`redis:8`) |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | **NEW** P08 sections: What changed, Cache rule, After |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Every run of this practice |

## Run

```text
cd hotel-booking
dart pub get
dart test                          # 18 tests: 8 behaviour + 4 architecture + 6 API
dart run tool/check_borders.dart   # Borders: 3 kept, 0 broken.
dart run bin/main.dart --demo      # the nine demo lines
dart run bin/main.dart --race      # still double-books (fixed in P09)
dart run bin/main.dart             # the API on http://localhost:5080 (needs PostgreSQL and Redis)
dart run tool/measure.dart         # in a second terminal, while the API runs
```

## PostgreSQL and Redis on this laptop

**With Docker** (as the course does): `docker compose up -d` starts both.

**On this laptop** (no Docker): PostgreSQL is the separate instance from P07 (port 15432, see the [P07 README](../P07/README.md)). Redis 8.10.3 is the Windows build `taizod1024.redis-windows-fork`, installed with winget as a portable zip (no admin, no Windows service). It is a community build of Redis, not the official `redis:8` image. Start everything like this, each in its own terminal:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe" -D C:\Users\Muhammadrizo\hotel-pg -l C:\Users\Muhammadrizo\hotel-pg\server.log -o "-p 15432" start
```

```powershell
Start-Process redis-server -ArgumentList '--port','6379','--bind','127.0.0.1','--save','""','--appendonly','no'
```

```powershell
$env:HOTEL_DB_PORT = "15432"; dart run bin/main.dart
```

(`redis-server` and `redis-cli` work in a new terminal; winget added them to PATH. Redis opens in its own window; `--save ""` keeps it from writing a dump file, because it only holds copies.) Useful Redis commands: `redis-cli ping`, `redis-cli KEYS "availability:*"`, `redis-cli FLUSHALL` (empties the cache only; the reservations stay in PostgreSQL). Stop Redis with `redis-cli SHUTDOWN NOSAVE`.

When you stop the app with Ctrl+C, check that port 5080 is free: on Windows `dart.exe` is a launcher, and a leftover `dartvm.exe` can keep answering (P02, P07).

## Checklist

| Item | Done |
|---|---|
| docs/openapi.yaml: version 1.1.0 with GET /stats and the Stats schema | ✅ |
| docker-compose.yml: db and cache | ✅ written as the sheet gives it; not run (no Docker here). Redis itself ran as a Windows build and answered PONG |
| The Api folder: Stats, the counting store, the cache file; search reads Redis first; POST and DELETE raise the version | ✅ |
| The measurement tool: average, p95, total, GET /stats difference | ✅ |
| Checks green | ✅ 18 tests: 8 behaviour + 4 architecture + 6 API |
| docs/cache-experiment.md: two measurement rows, stale result, after invalidation, hot key | ✅ (+ what happens when Redis stops) |
| docs/adr-002-cache-availability.md | ✅ |
| docs/design-notes.md: P08 sections Cache rule, After | ✅ |
