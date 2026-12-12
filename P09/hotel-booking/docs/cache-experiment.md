# Cache experiment: the free-room search

PostgreSQL is the source of truth. Redis keeps copies of search answers for 30 seconds.

Setup on this laptop: Windows 11, Dart 3.14.2, PostgreSQL 18.3 on port 15432 and Redis 8.10.3 (a Windows build, see the P08 README) on port 6379, both on the same laptop as the app. Two rooms, R7 and R8.

## Measurements

1,000 searches for 12–14 Nov, one after another, with `dart run tool/measure.dart`, starting from an empty database.
Times from one laptop; yours will differ.

| Run | Searches | Database queries | Cache hits | Average | p95 | Total |
|---|---|---|---|---|---|---|
| No cache | 1,000 | 2,000 | 0 | 12.8 ms | 23.9 ms | 12.8 s |
| Cache-aside, TTL 30 s | 1,000 | 2 | 999 | 3.0 ms | 4.6 ms | 3.0 s |

Output: [../evidence/measure-1-no-cache.txt](../evidence/measure-1-no-cache.txt) and [../evidence/measure-2-cache.txt](../evidence/measure-2-cache.txt). Redis was emptied with `redis-cli FLUSHALL` before the second run.

S1 asks for p95 ≤ 1 second: both runs meet it here, with two rooms and one user.
The cache removes 1,998 of 2,000 database queries (one miss asks about R7 and R8). With 40 rooms it would remove 39,960 of 40,000. Here the average also fell about 4× (12.8 → 3.0 ms) and p95 about 5× (23.9 → 4.6 ms), because a hit asks Redis once instead of PostgreSQL once per room.

Before the measurements, two searches put exactly one key in Redis: `availability:v0:2026-11-12:2026-11-14` = `R7,R8`, TTL 30 ([../evidence/cache-step3-check.txt](../evidence/cache-step3-check.txt)).

## Stale result (Step 5, before invalidation)

Run with the cache but without the invalidation lines, from an empty database and an empty cache ([../evidence/stale-result-before-invalidation.txt](../evidence/stale-result-before-invalidation.txt)):

1. Search 12–14 Nov: R7 and R8 (a miss: the answer is cached for 30 s).
2. Maya books R7 for 12–14 Nov: 201 R101.
3. Search again within 30 s: R7 and R8. **STALE: R7 is booked.**
4. Omar asks for R7 for 13–15 Nov: 409 Unavailable. Booking reads PostgreSQL, not the cache, so the booking rule still holds.
5. When the copy's 30 seconds were over (`EXISTS` answered 0), the next search was a miss and answered R8 only. The TTL limits a wrong copy to 30 seconds.

## After invalidation (Step 6)

The same four requests, from an empty database and an empty cache, now that a successful POST or DELETE raises `availability:version` ([../evidence/after-invalidation.txt](../evidence/after-invalidation.txt)):

1. Search 12–14 Nov: R7 and R8 (a miss, stored under version 0).
2. Maya books R7: 201 R101. `availability:version` is now 1.
3. Search again: **R8 only**. The key is now `availability:v1:...`, a miss, so PostgreSQL answered.
4. Omar asks for R7: 409 Unavailable. `availability:version` stays 1: a 409 saved nothing.

The old `availability:v0:...` copy was still in Redis, but nothing reads it any more; it disappears when its 30 seconds are over.

With the invalidation line removed from POST on purpose, the test "a booking and a cancel make the next search fresh" failed (it got R7 where R8 was expected); with the line back, all 18 tests pass ([../evidence/invalidation-removed-on-purpose.txt](../evidence/invalidation-removed-on-purpose.txt)).

## Hot key and the next bottleneck (Step 7)

1,000 searches for 31 Dec–2 Jan: 2 database queries, 999 hits, 1 miss; average 3.6 ms, p95 6.1 ms ([../evidence/hot-key.txt](../evidence/hot-key.txt)).

- New Year: everyone searches 31 Dec–2 Jan, so one key answers almost every search: `availability:v{version}:2026-12-31:2027-01-02`. Even with Redis on several servers, one key lives on one of them.
- Every booking raises the version. After Nora booked R8 for New Year, the next search built `availability:v2:2026-12-31:2027-01-02` (a miss) next to the old `v1` key, which ran out by itself. In a busy sale each booking throws the copy away and the next search asks PostgreSQL again.
- Searches now cost Redis, not PostgreSQL. What is left for PostgreSQL is `POST /reservations`: 3 questions per booking (overlap, count, insert), and they must be exact. Two bookings for the same room at the same moment can still both pass the check. That is the next bottleneck: P09.

## When Redis stops

Checked with Redis stopped while the app kept running ([../evidence/redis-down.txt](../evidence/redis-down.txt)):

- A search answered **500** at once (the Dart client reports "StreamSink is closed"; nothing waits).
- Omar's booking for R8 **was saved** in PostgreSQL (R103), but the answer was 500, because the version could not be raised.
- Omar tried again: 409 Unavailable. BookingService read PostgreSQL and found his own R103, so nobody was double-booked.
- After Redis started again and the app restarted, searches worked again. Redis kept nothing (no persistence), so the version started at 0 again; that is safe because every old copy was gone too.
