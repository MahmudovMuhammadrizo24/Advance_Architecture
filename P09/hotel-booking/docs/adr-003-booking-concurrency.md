# ADR-003: Protect the booking rule in the database

- Status: accepted
- Date: 2026-12-13
- Supersedes: nothing. Extends ADR-001 (the modular monolith) and ADR-002 (the cache).

## Context

The booking rule is: a room never has two Confirmed reservations covering the same
night. Until now that rule lived only in `BookingService.reserve`, which checks for
an overlap and then saves. With one request at a time it holds. With two requests at
the same moment it does not: both read "no clash", both insert, and the room is
double-booked. `tool/race_http.dart` reproduced it on every run, with one instance and
with two, and `docs/interleaving.md` has the statement-by-statement trace taken from
PostgreSQL's own log.

The anomaly is write skew, so Repeatable Read does not stop it, and
`SELECT ... FOR UPDATE` on the reservations does not stop it either: at check time
there is no overlapping row to lock. In this Dart app the check and the INSERT are
even two separate autocommit statements, so no isolation level would help on its own.

## Decision

Enforce the rule in PostgreSQL with an exclusion constraint, in the running database
and in `db/init.sql`:

```sql
CREATE EXTENSION IF NOT EXISTS btree_gist;
ALTER TABLE reservations
    ADD CONSTRAINT reservations_no_overlap
    EXCLUDE USING gist (
        room WITH =,
        daterange(check_in, check_out, '[)') WITH &&
    ) WHERE (status = 'Confirmed');
```

Keep the pre-check in `BookingService.reserve`. The pre-check answers the ordinary
case with a readable `409 Unavailable`; the constraint is what makes the rule true.
When the constraint fires, `PostgresReservationStore.save` turns exactly that
violation (SQLSTATE 23P01 on `reservations_no_overlap`) into `OverlapRejected`, and
`BookingService` answers the same `Unavailable`, so a guest never sees a database
error. Reservation ids come from the `reservation_ids` sequence, so the id is not a
second race.

## Alternatives considered

**An in-process lock.** In Dart the list store needs no mutex: with no `await`
between the check and the add, nothing can run in between, and `--race` was repaired
by it. Correct with one instance and worthless with two: a second process has its
own memory, and in Step 4 the double booking came back across ports 5080 and 5081.
The real app's PostgreSQL store was never protected by it at all. Rejected:
`docs/capacity.md` already assumes we can add instances.

**`SELECT ... FOR UPDATE` on a guard row.** One row per room in a
`room_booking_guard` table, locked at the start of every booking. Correct, and the
repair to reach for when a rule is too complicated for a constraint. Measured cost:
the losing booking waited 0.87 seconds for a room it was never going to get.
Rejected here because it serialises every booking for a room, holds the lock until
commit, needs a guard row for every room forever (including rooms added later), and
protects only the code that remembers to take the lock.

**Optimistic version checking.** The same guard row with a `version` column, updated
with the old version in the `WHERE`; 0 rows means someone else booked first, so roll
back and retry. Measured cost: nobody waited, and the loser did its work twice.
Better than a lock when clashes are rare. Rejected here because every write path needs
the retry loop (with a limit), and the rule is still enforced only by code that
remembers to do it.

**Serializable isolation.** Correct, and it needs no schema change. Rejected for now:
the check and the INSERT would first have to be put into one transaction (today each
statement is its own), and every transaction would have to handle serialization
failures and retry. That is a larger change than this one rule needs. Worth
revisiting if we find a second write-skew rule.

## Consequences

- The rule is now true whichever code path writes a reservation: both app instances,
  a `psql` session (a direct INSERT was refused), and any future endpoint or job.
- A booking can now fail with a constraint violation that the app must map to `409`.
  Two tests keep this true without a database: two bookings at the same moment give
  one 201 and one 409, and the list store's `save` refuses an overlap even with the
  pre-check bypassed. Removing the list store's check made both tests fail.
- Only that one violation is mapped. A duplicate id (SQLSTATE 23505) stays a real
  fault and answers 500; it was checked by pushing the sequence back on purpose.
- The constraint only covers a rule that lives inside the `reservations` table. A rule
  that spans tables needs one of the rejected alternatives.
- Writing a reservation now also maintains a GiST index, so writes are slightly more
  expensive. At the load in `docs/capacity.md` (a booking every few seconds) this
  does not matter.
- `btree_gist` must be available in PostgreSQL (it is part of the standard contrib
  extensions; it was on this laptop's PostgreSQL 18).
- `db/init.sql` and the running database must both be changed, because `init.sql`
  runs only when the database is created.
- The constraint could not be added while R7 already had two overlapping Confirmed
  reservations: R102 had to be cancelled before the `ALTER TABLE` would run. Any
  future constraint on live data needs the same clean-up step.

## When to revisit

- When a second rule needs protecting that does not fit in one table.
- When bookings become frequent enough for the GiST index writes to show up in a
  measurement.
- When the app starts writing reservations from more than one service, at which point
  the constraint stops being one protection among several and becomes the only thing
  holding the rule.
