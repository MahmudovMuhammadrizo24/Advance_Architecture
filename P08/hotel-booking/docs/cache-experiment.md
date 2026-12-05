# Cache experiment: the free-room search

PostgreSQL is the source of truth. Redis keeps copies of search answers for 30 seconds.

## Measurements

1,000 searches for 12–14 Nov, one after another, with `python tools/measure.py`.
Times are from one machine; yours will differ.

| Run | Searches | Database queries | Cache hits | Average | p95 |
|---|---|---|---|---|---|
| No cache | 1,000 | 2,000 | 0 | 2.5 ms | 3.3 ms |
| Cache-aside, TTL 30 s | 1,000 | 2 | 999 | 0.8 ms | 1.2 ms |

S1 asks for p95 ≤ 1 second: both runs meet it here, with two rooms and one user.
The cache removes 1,998 of 2,000 database queries (one miss = 2 queries, one per room), and the
average time falls by about two thirds. With 40 rooms it would remove 39,960 of 40,000.
Raw output: [`../evidence/measure-no-cache.txt`](../evidence/measure-no-cache.txt) and [`../evidence/measure-with-cache.txt`](../evidence/measure-with-cache.txt).

## Stale result (Step 5, before invalidation)

1. Empty cache. Search 12–14 Nov: R7 and R8 (a miss: the answer is cached for 30 s).
2. Maya books R7 for 12–14 Nov: 201 R101.
3. Search again within 30 s: R7 and R8. **STALE**: R7 is booked.
4. Omar asks for R7 for 13–15 Nov: 409 Unavailable. Booking reads PostgreSQL,
   not the cache, so the booking rule still holds.

Raw output: [`../evidence/stale-result-before-invalidation.txt`](../evidence/stale-result-before-invalidation.txt).

## After invalidation (Step 6)

The same four requests after a successful POST or DELETE raises `availability:version`:

1. Search 12–14 Nov: R7 and R8 (miss).
2. Maya books R7: 201 R101, and the version goes from 0 to 1.
3. Search again: **R8 only**. The key `availability:v1:…` is new, so the search misses and asks PostgreSQL.
4. Omar asks for R7: 409 Unavailable.

Removing the invalidate line from POST makes `test_a_booking_and_a_cancel_make_the_next_search_fresh` fail
(the search still lists R7). With the line back, all 14 tests pass.
Raw output: [`../evidence/after-invalidation.txt`](../evidence/after-invalidation.txt) and [`../evidence/invalidation-removed-test-fails.txt`](../evidence/invalidation-removed-test-fails.txt).

## Hot key and the next bottleneck (Step 7)

- New Year: everyone searches 31 Dec–2 Jan, so one key answers almost every search:
  `availability:v{version}:2026-12-31:2027-01-02`. Measured: 1,000 searches → 999 hits, 2 database queries.
- Every booking raises the version. After one New Year booking (R102), the next search created
  `availability:v1:2026-12-31:2027-01-02` next to the old `v0` key, which simply expires after 30 s.
  In a busy sale each booking throws the copy away and the next search asks PostgreSQL again.
- Even if Redis runs on several servers, one key lives on one of them, so that server does most of the work.
  Fixes for later: a short copy inside each app instance, or several copies of the key.
- Searches now cost Redis, not PostgreSQL. What is left for PostgreSQL is
  POST /reservations: 3 questions per booking, and they must be exact.
  Two bookings for R7 at the same moment can still both pass the check. That is the next bottleneck: P09.

Raw output: [`../evidence/hot-key.txt`](../evidence/hot-key.txt).

> Run note: PostgreSQL 16 and Redis ran as local servers with the same `db/init.sql`, because Docker could not run on the machine used. On your laptop use `docker compose up -d`.
