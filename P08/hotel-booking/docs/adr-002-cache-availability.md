# ADR-002: Cache the free-room search in Redis

Status: Accepted, 13 December 2026

## Context
Every search asks PostgreSQL once per room: 2,000 queries for 1,000 searches with
two rooms (measured, docs/cache-experiment.md), and 133 a second at the estimated
peak with 40 rooms (docs/capacity.md). A search answer changes only when someone
books or cancels. The booking rule (S2) must never depend on an old copy.

## Decision
Cache-aside in Redis for GET /rooms/availability only (`lib/api.dart`,
`lib/api_cache.dart`, outside the four modules). The key is
`availability:v{version}:{checkIn}:{checkOut}`, the value is the free room numbers
in text order (such as `R7,R8`), the TTL is 30 seconds. A successful booking (201)
or cancel (204) raises `availability:version`, after the unit of work has saved the
change. POST and DELETE never read the cache: PostgreSQL is the source of truth.

## Alternatives considered
- No cache: always fresh and simplest, but every search costs one query per room.
- TTL only: simple, but a search can show a booked room for up to 30 seconds
  (seen on this laptop: docs/cache-experiment.md, "Stale result").
- Invalidation only: fresh after every change, but one missed invalidation keeps
  a wrong copy until Redis restarts.

## Consequences
+ 1,000 searches for the same stay cost 2 database queries instead of 2,000; on
  this laptop the average fell from 12.8 ms to 3.0 ms and p95 from 23.9 ms to
  4.6 ms (docs/cache-experiment.md).
+ If an invalidation is ever missed, the copy is wrong for at most 30 seconds.
- Every booking empties every cached search: in a busy sale the hit rate falls.
- Redis is one more program to run. The app does not start without it. While it
  is down, searches answer 500, and a booking or cancel is saved in PostgreSQL but
  answers 500, because the version cannot be raised (checked: Omar's R103 was
  saved, his retry got 409). There is no fallback to PostgreSQL yet.
- Two misses at the same moment both ask PostgreSQL.
- On this laptop Redis is a community Windows build, not the official image; the
  course runs `redis:8` in Docker (docker-compose.yml).

## Revisit when
Bookings, not searches, limit the app (P09), or the hit rate measured under
load (P23) is much lower than in docs/cache-experiment.md.
