# The confirmation email, taken out of the request

All runs on this laptop: Windows 11, Dart 3.14.2, PostgreSQL 18.3 (port 15432) and Redis
8.10.3, each from an empty database. `HOTEL_EMAIL_SECONDS=1` makes the simulated email
sender take one second, like a slow mail server. The burst tool (`tool/burst.dart`) sends 30
bookings one after another, each for a different room and night (R7 and R8, 1–15 December), so
the booking rule refuses none of them.

## What the email was costing the guest

The email sent inside the request (P09's wiring, `EmailNotificationSender` handed straight to
`BookingService`) ([../evidence/step1-one-booking.txt](../evidence/step1-one-booking.txt),
[../evidence/step1-burst-email-in-request.txt](../evidence/step1-burst-email-in-request.txt)):

```
One booking (Maya, R7, 24-25 Dec):  201 in 1.16 s

Sending 30 bookings, one after another...
Accepted: 30
Rejected: 0
Slowest booking: 1271 ms
Total: 31.1 s
```

Thirty seconds to do about thirty bookings' worth of database work. Every guest waited about
a second for a room that was already theirs.

## With a queue in front of the sender

`QueuedNotificationSender` keeps the `NotificationSender` promise, so `BookingService` did not
change: it hands over the confirmation, and a background worker sends it
([../evidence/step2-one-booking-queued.txt](../evidence/step2-one-booking-queued.txt)):

```
One booking (Maya, R7, 24-25 Dec):  201 in 0.092 s   (the app's first request)
A second booking (Omar, R8):        201 in 0.017 s
GET /stats right after the first:   notificationsAccepted 1, notificationsCompleted 0, notificationsQueued 0
GET /stats about a second later:    notificationsAccepted 1, notificationsCompleted 1, notificationsQueued 0
```

Right after the booking the email was neither queued nor completed: the worker had already
taken it and was sending it ("in flight"). A second later it was done.

## Why an unbounded queue is not the answer

`HOTEL_QUEUE_CAPACITY=10000`, so nothing is ever refused
([../evidence/step3-burst-unbounded.txt](../evidence/step3-burst-unbounded.txt)):

```
Accepted: 30
Rejected: 0
Slowest booking: 226 ms
Total: 0.6 s
GET /stats
{... "notificationsAccepted":30,"notificationsRejected":0,"notificationsCompleted":0,"notificationsQueued":29}
```

Every guest was answered at once, and 29 emails sat in memory waiting for a worker that sends
one a second. A burst of thirty thousand would have left about thirty thousand in memory, and
nothing would have refused them: the limit would be the machine, reached at the worst moment,
taking the bookings down with the emails.

## With a bound, and counted rejections

The default capacity of 10, one worker
([../evidence/step5-burst-bounded.txt](../evidence/step5-burst-bounded.txt)):

```
Accepted: 30
Rejected: 0
Slowest booking: 237 ms
Total: 0.5 s
GET /stats
{... "notificationsAccepted":11,"notificationsRejected":19,"notificationsCompleted":0,"notificationsQueued":10}

once the worker had caught up (11 emails at 1 s each):
{... "notificationsAccepted":11,"notificationsRejected":19,"notificationsCompleted":11,"notificationsQueued":0}

psql: 30 Confirmed reservations
```

All 30 guests have their rooms, and 19 confirmations were refused on purpose because the queue
was full. 11 and 19, not 10 and 20: over HTTP the worker got a turn during the burst and took one
job, which freed a slot. (Driven in-process, the queue test sees 10 and 20.) The three things
that held, and always must:

1. `notificationsQueued` never went above 10.
2. Every booking succeeded. A refused email is not a refused room.
3. Once the worker caught up, accepted 11 = completed 11 + queued 0.

`notificationsRejected` above zero in normal running would mean the bound, the worker count or
the sender is wrong for the load; `notificationsQueued` says which way.

## What stopping the app does

**In one process, with the real queue** (`dart run tool/shutdown_demo.dart`: ten confirmations
accepted, a 0.2 s sender, stopped after three were sent)
([../evidence/step6-shutdown-demo.txt](../evidence/step6-shutdown-demo.txt)):

```
Stopping the app with 10 confirmations accepted and 3 sent so far...
Draining the notification queue: 6 to go
Notification worker stopped.
accepted=10  completed=10  queued=0
Nobody was owed an email.

Stopping the app with 10 confirmations accepted and 3 sent so far...
(no drain) Notification worker stopped.
accepted=10  completed=4  queued=6
accepted == completed + queued: true
```

("6 to go", not 7: the fourth email was already in flight, so it was neither queued nor
completed. It was finished in both runs.)

**The real app, with a real Ctrl+C.** The app ran in its own console; after the burst, Ctrl+C
was sent to that console with `AttachConsole` + `GenerateConsoleCtrlEvent`, exactly as if
someone pressed it. The app stopped accepting requests, drained, and only then exited
([../evidence/step6-ctrl-c-drain.txt](../evidence/step6-ctrl-c-drain.txt)):

```
Stopping the app with 11 confirmations accepted and 2 sent so far...
Draining the notification queue: 8 to go
Notification worker stopped.
accepted=11  completed=11  queued=0  rejected=19
```

One Windows detail: when the app was started from Git Bash, the same Ctrl+C never reached it
and it kept running; started from PowerShell, it worked every time. A Windows process can
inherit "ignore Ctrl+C" from the program that started it, so a shutdown hook is only as good as
the way the app is launched. Test it the way you deploy it.

Look again at the run without the drain: accepted == completed + queued is still true. Nothing
had been lost yet when those numbers were printed. The six emails are lost a moment later, when
the process exits and the queue goes with it, and at that moment no counter changes and nothing
is written anywhere.

## What this design still loses

The same burst, and then the app was **killed** (`Stop-Process`, which is `TerminateProcess`:
no Ctrl+C and no chance to drain, like `kill -9`, a crashed container or a power cut)
([../evidence/step6-kill-loses-queue.txt](../evidence/step6-kill-loses-queue.txt)):

```
GET /stats just before the kill: notificationsAccepted 11, notificationsCompleted 0, notificationsQueued 10
The app's output after the kill: nothing at all
psql: 30 Confirmed reservations
```

Every reservation is still in PostgreSQL, and the ten confirmations that were queued are gone,
with no row, no log line and no counter that remembers them. The reservation is durable and the
job is not; that asymmetry is the problem.

| Case | What happens |
|---|---|
| Ctrl+C, or a normal deploy | The app stops accepting, the queue is drained (at most `HOTEL_DRAIN_SECONDS`, default 30), and nobody is owed an email. |
| A killed process, a crash, a power cut | Everything queued is gone, and nothing records how much. |
| A drain that takes longer than the limit | The app says how many confirmations will not be sent, then stops. Checked with `HOTEL_DRAIN_SECONDS=2` and ten one-second emails queued: "Drain limit of 2 s reached: 8 confirmations will not be sent (7 still queued, 1 in flight)" ([../evidence/step6-drain-limit.txt](../evidence/step6-drain-limit.txt)). |
| The honest fix | Write the job into the database in the same transaction as the booking, so the two are saved or lost together: the transactional outbox. P17 builds it. Until then the bound and the counters make the loss visible rather than invisible, and that is all they buy. |
