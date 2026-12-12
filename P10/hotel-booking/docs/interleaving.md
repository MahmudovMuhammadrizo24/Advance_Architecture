# The interleaving that double-books R7

## What I ran

`tool/race_http.dart` sends two `POST /reservations` for room R7, 2026-11-12 to
2026-11-14, at the same moment: one for Maya, one for Omar (500 ms later). The app
ran with `HOTEL_SLOW_STEP=1` against PostgreSQL, before any repair
([../evidence/race-1-one-instance-before.txt](../evidence/race-1-one-instance-before.txt)):

```
Two bookings for R7, 2026-11-12 to 2026-11-14, sent at the same moment.

Maya -> 201 Created   {"id":"R101","status":"Confirmed","notificationFailed":false}
Omar -> 201 Created   {"id":"R102","status":"Confirmed","notificationFailed":false}

Confirmed reservations for R7 on 12-14 Nov: 2
DOUBLE BOOKED: the room has two confirmed reservations for the same nights.
```

`psql` agreed: R101 and R102, both Confirmed for R7, 12–14 Nov.

## The interleaving, statement by statement

Taken from PostgreSQL's own statement log (`log_statement = 'all'`) during that run,
not reconstructed by hand
([../evidence/race-1-postgres-statement-log.txt](../evidence/race-1-postgres-statement-log.txt)).
Times are seconds after Maya's check.

| # | Time | Maya's request | Omar's request | What the database holds |
|---|---|---|---|---|
| 1 | 0.000 | `SELECT count(*)` overlapping Confirmed -> 0 | | no confirmed reservation for R7 |
| 2 | 0.390 | | `SELECT count(*)` overlapping Confirmed -> 0 | unchanged: Maya has inserted nothing yet |
| 3 | 1.015 | `SELECT nextval('reservation_ids')` -> 101 | | unchanged |
| 4 | 1.028 | `INSERT R101` | | R101 Confirmed, visible to everyone |
| 5 | 1.396 | | `SELECT nextval('reservation_ids')` -> 102 | unchanged |
| 6 | 1.401 | | `INSERT R102` | R101 and R102 are both Confirmed for the same nights |

Both requests read "no clash", and both were telling the truth when they read it.
The gap between row 2 and row 6 is the whole bug: the check and the save are two
separate statements, and another request fits between them.

One difference from the course's table: there is no `BEGIN` or `COMMIT`. The Dart
`postgres` pool runs every statement as its own transaction, so Maya's R101 was even
committed and visible before Omar's INSERT ran. It made no difference, because
Omar's decision had already been made at row 2. Both requests also went through the
same pooled connection (PostgreSQL process 9784), one statement at a time: the
race needs no parallel connections at all, only a check and a save that are apart.

## Which anomaly this is

Write skew. Each request reads a set of rows (the confirmed reservations that overlap
the stay), finds it empty, and then **inserts a different row**. There is no lost
update, because neither request overwrites the other's row. Raising the isolation
level to Repeatable Read does not stop it: Repeatable Read guarantees that a row you
read does not change under you, and no row that either request read changed.
Serializable can stop it, by detecting the dangerous read-write pattern and aborting
one transaction, but only if the check and the INSERT run inside one transaction.
In this app they are two separate statements, so changing the isolation level alone
would not help.

## The invariant this breaks

> A room never has two Confirmed reservations covering the same night.

## Why locking the reservation rows cannot fix it

The obvious repair is `SELECT ... FOR UPDATE` on the overlapping reservations. It does
nothing here, because at row 1 **there are no overlapping reservations to lock**.
`FOR UPDATE` locks the rows a query returns, and that query returns none. You cannot
lock a row that does not exist yet. That is why write skew is its own anomaly and not
a lost update, and why Step 5 locks a guard row instead.

## The four repairs, and what each one cost

| Repair | Did it stop the double booking? | What it cost, measured on this laptop |
|---|---|---|
| In-process lock | With one instance, yes. With two, no. | Nothing. In Dart the list store needs no real lock: there is no `await` between the check and the add, so nothing can run in between. `--race` went from "Double booking!" to "Only one guest has R7." ([race-demo-2](../evidence/race-demo-2-list-store-check.txt)). But with two instances on one PostgreSQL both bookings were accepted again ([race-2](../evidence/race-2-two-instances-before.txt)), because each process has its own memory, and the real app's PostgreSQL store was never protected by it. |
| `SELECT ... FOR UPDATE` on a guard row | Yes | Omar waited **0.87 seconds** at his `FOR UPDATE` (0.17 s -> 1.04 s) for a room he was never going to get ([repair-2](../evidence/repair-2-for-update-guard-row.txt)). Every booking for a room queues behind the one in front, for as long as that transaction lasts. |
| Optimistic version checking | Yes | **Nobody waited.** Both sessions read `version = 0` without a lock; Omar's `UPDATE ... WHERE version = 0` matched 1 row at 0.20 s, Maya's matched 0 rows at 1.02 s, so she rolled back, read everything again (version 1, overlap 1) and refused ([repair-3](../evidence/repair-3-optimistic-version.txt)). Cheap when clashes are rare, wasteful when they are common. |
| Exclusion constraint | Yes | Only covers a rule that fits inside one table; it needs the `btree_gist` extension; the refusal arrives as a database error the app must turn into a readable 409 (and only that one error: a duplicate id must stay a real fault); and it could not be switched on until the rows that already broke it were cleaned up ([repair-4](../evidence/repair-4-exclusion-constraint.txt)). |

The two middle repairs are the pessimistic and the optimistic answer to the same
question, and the timings say how they differ: one makes the loser **wait**, the other
makes the loser **redo**. Neither is wrong. Which is better depends on how often two
guests really reach for the same room at the same moment.

Steps 5 and 6 ran in two psql sessions at the same time (`tool/psql/`), in a scratch
copy of the tables (`hotel_lab`), so that the main database kept Step 4's double
booking for Step 7. The scripts decide with `\if` on what the queries really return,
so "refuses" is printed only when the overlap count really was 1.

Where must a rule live if several processes must obey it? In the thing they share:
the database.

## What it took to turn the constraint on

The constraint could not simply be added. First PostgreSQL refused it without
`btree_gist`:

```
ERROR:  data type text has no default operator class for access method "gist"
```

Then, with `btree_gist`, it refused because the table still held the two confirmed
reservations Step 4 created:

```
ERROR:  could not create exclusion constraint "reservations_no_overlap"
DETAIL:  Key (room, daterange(check_in, check_out, '[)'::text))=(R7, [2026-11-12,2026-11-14)) conflicts with key (room, daterange(check_in, check_out, '[)'::text))=(R7, [2026-11-12,2026-11-14)).
```

So one of the two bookings had to be cancelled first (`UPDATE reservations SET status
= 'Cancelled' WHERE id = 'R102';`), and then `ALTER TABLE` worked. That is what adding
a constraint to a real database is always like: the rule has been broken for as long
as it went unenforced, and the broken rows are still there. In a real hotel somebody
would have to telephone Omar.

## The race, repaired

The same tool against one instance and against two, each from a fresh database built
from the new `db/init.sql`: Maya 201, Omar 409, one Confirmed row
([race-3](../evidence/race-3-one-instance-after.txt),
[race-4](../evidence/race-4-two-instances-after.txt)). The statement log shows how:
Omar's pre-check still saw 0 (the gap is still there), but his `INSERT R102` was
refused by the constraint, and the app answered 409
([race-3 log](../evidence/race-3-postgres-statement-log.txt)). A direct `INSERT` in
psql, with the app not involved at all, was refused the same way.

## What I kept

The exclusion constraint, with the pre-check left in front of it. The constraint is
the only one of the four that no code path can forget: a new endpoint, a background
job, a migration script or somebody typing `INSERT` into `psql` all hit it. The
pre-check stays so that the ordinary case still answers a clean `409 Unavailable`
with a readable message, without a database error at all.
