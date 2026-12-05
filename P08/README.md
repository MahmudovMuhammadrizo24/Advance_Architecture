# P08 – Measure the search, then make it fast (Redis cache)

First measure, then change, then measure again. `GET /stats` and `tools/measure.py` show what 1,000 searches cost. A cache-aside Redis cache (TTL 30 s plus a version key) cuts the database queries from 2,000 to 2. Booking never reads the cache.

| Path | Contents |
|---|---|
| [hotel-booking/hotel_booking/api.py](hotel-booking/hotel_booking/api.py) | **CHANGED** `Stats`, `CountingReservationStore`, `GET /stats`, cache-aside search, invalidation after POST/DELETE |
| [hotel-booking/hotel_booking/api_cache.py](hotel-booking/hotel_booking/api_cache.py) | **NEW** `AvailabilityCache`, `RedisKeyValueStore` (key `availability:v{version}:{checkIn}:{checkOut}`, TTL 30 s) |
| [hotel-booking/tools/measure.py](hotel-booking/tools/measure.py) | **NEW** 1,000 searches: average, p95, total and the `/stats` difference |
| [hotel-booking/docker-compose.yml](hotel-booking/docker-compose.yml) | **CHANGED** + Redis 8 (`cache`) |
| [hotel-booking/docs/openapi.yaml](hotel-booking/docs/openapi.yaml) | **CHANGED** version 1.1.0 with `GET /stats` and the `Stats` schema |
| [hotel-booking/test_api.py](hotel-booking/test_api.py) | **CHANGED** + 2 cache tests (cache in a dictionary) |
| [hotel-booking/docs/cache-experiment.md](hotel-booking/docs/cache-experiment.md) | **NEW** measurements, stale result, after invalidation, hot key |
| [hotel-booking/docs/adr-002-cache-availability.md](hotel-booking/docs/adr-002-cache-availability.md) | **NEW** ADR-002 |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Raw output of every run |

## Result

| Run | DB queries for 1,000 searches | Cache hits | Average | p95 |
|---|---|---|---|---|
| No cache | 2,000 | 0 | 2.5 ms | 3.3 ms |
| Cache-aside, TTL 30 s | 2 | 999 | 0.8 ms | 1.2 ms |

## Run

```text
cd hotel-booking
python -m pip install -r requirements.txt
docker compose up -d                      # PostgreSQL + Redis
python -m unittest -v                     # 14 tests OK
lint-imports                              # Contracts: 3 kept, 0 broken.
python main.py                            # terminal 1: API on http://localhost:5080
python tools/measure.py                   # terminal 2: 1,000 searches
docker compose exec cache redis-cli FLUSHALL   # empty the cache before a new measurement
```
