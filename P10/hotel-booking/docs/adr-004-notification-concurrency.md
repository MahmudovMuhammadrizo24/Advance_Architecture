# ADR-004: Send confirmation emails from a bounded queue

- Status: accepted
- Date: 2026-12-13
- Supersedes: nothing. Extends ADR-003 (the booking rule in the database).

## Context

Sending the confirmation email inside the booking request made a booking that needs a few
milliseconds of database work take more than a second: 1.16 s for one booking and 31.1 s for a
burst of 30, with a one-second mail server (`docs/queue-trace.md`). The guest waits for a mail
server for no reason: the room is theirs the moment the reservation is saved, and the 201
response already says so.

Taking the email out of the request needs somewhere to put it, and the obvious first answer, an
unbounded queue, trades a slow request for unbounded memory. A burst of 30 bookings left 29 jobs
in memory; a burst of 30,000 would leave about 30,000, and when the process runs out of memory it
takes the bookings down with the emails.

## Decision

Send confirmations from a **bounded in-memory queue** drained by a background worker
(`QueuedNotificationSender` in Notifications' internal code).

- The queue holds 10 jobs (`HOTEL_QUEUE_CAPACITY`) and there is 1 worker (`HOTEL_WORKERS`).
- When the queue is full a job is **refused and counted**, never waited for. The booking still
  succeeds: a confirmation is not a booking.
- Four counters are published on `GET /stats`: `notificationsAccepted`, `notificationsRejected`,
  `notificationsCompleted` and `notificationsQueued`, with `accepted = completed + queued` once
  nothing is in flight.
- On Ctrl+C the app stops accepting requests, drains the queue for at most
  `HOTEL_DRAIN_SECONDS` (default 30), and then prints what it finished and what it will not send.

`BookingService` did not change: the queue keeps the `NotificationSender` promise. The model is
**one bounded queue with a worker**, the simplest thing that has a limit. Each alternative below
is reasonable somewhere, and wrong for this work for a reason that is about the work.

## Alternatives considered

**No queue: keep sending inside the request.** Simplest, and rejected by the measurement: every
guest waits a second for a mail server, and a mail server outage becomes a booking outage.

**An unbounded queue.** Measured: 29 jobs waiting after a burst of 30, nothing refused. It has no
answer to "what if the consumer is slower than the producer for long enough": memory grows until
the process dies. Rejected: without a limit, the limit is the machine, chosen by accident.

**An actor per room.** One mailbox per room, messages handled one at a time. It would also
serialise bookings per room, and so move the booking rule out of the database, which ADR-003 has
just decided against. Rejected: this work is one email per booking, not per-room state.

**A reactive pipeline.** Backpressure is built into the protocol, which pays off with many
stages. Rejected: this work has exactly one stage, and nobody downstream needs the stream.

**Fork-join.** Splits one piece of work into parts and waits for all of them. Rejected: the
email is not part of the booking, and nobody waits for it at all.

**Structured concurrency.** The right default for work a request owns, because a task cannot
outlive the scope that started it. Rejected for exactly that reason: this work must outlive the
request.

**Software transactional memory.** Composes changes to shared in-memory state. Rejected: there is
no shared state to compose; the queue is the only shared thing, and in Dart it needs no lock
because one isolate runs one piece of code at a time.

## Consequences

- A booking now answers in milliseconds (17 ms warm, 92 ms for the app's first request) with the
  same one-second mail server, and no longer depends on the mail server being up.
- **Under a burst, some guests get a room and no email.** Measured: 30 rooms booked, 19
  confirmations refused. That is now a counted, visible number (`notificationsRejected`) rather
  than a silent delay, but it is a real cost paid by real guests.
- **A killed process loses the queue, and nothing records what was lost.** Measured: 10
  confirmations were queued when the app was killed; afterwards all 30 reservations were in
  PostgreSQL, and no row, log line or counter remembered the 10 emails. A clean Ctrl+C drained
  everything (accepted 11 = completed 11); a drain that hit its limit said how many it dropped.
- The counters are the monitoring. `notificationsRejected` above zero in normal running means
  the bound, the worker count or the sender is wrong for the load.
- The booking and the confirmation now succeed and fail independently. That is what makes the
  first consequence possible and the second one tolerable.
- On Windows the shutdown hook depends on how the app is launched: started from Git Bash it never
  received Ctrl+C, started from PowerShell it did. A deployment must be tested the way it runs.

## When to revisit

- When a lost confirmation stops being acceptable. That is the transactional outbox: the job is
  written to the database in the same transaction as the booking. P17 builds it.
- When `notificationsRejected` is regularly above zero: the bound, the worker count or the
  sender is wrong, and `notificationsQueued` says which way.
- When a second kind of background job appears. Two queues with hand-rolled workers is where a
  real job runner starts being cheaper than our own.
