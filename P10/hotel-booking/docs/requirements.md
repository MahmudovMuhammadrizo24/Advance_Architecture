# Hotel booking – requirements R1–R6

Each requirement follows the same pattern: **Start → Action → Visible result → Saved data**.
Example data: rooms R7 (Standard) and R8 (Deluxe); guests Maya, Omar and Nora; November 2026.

**Stay rule (used by R2–R4):** a stay runs from check-in to check-out and is *half-open*. The check-in night counts and the check-out morning does not.
For example, 12–14 Nov = the nights of the 12th and 13th.

---

## R1 · See free rooms
- **Start:** R7 and R8 have no reservations for 12–14 Nov.
- **Action:** a guest searches for free rooms for 12–14 Nov.
- **Visible result:** `R7, R8`.
- **Saved data:** nothing changes.
- A room is free when no **Confirmed** reservation of that room shares a night with the stay.

## R2 · Book a free room
- **Start:** R7 is free for 12–14 Nov.
- **Action:** Maya books R7 for 12–14 Nov.
- **Visible result:** `Accepted R101`.
- **Saved data:** one reservation (R101, Maya, R7, 12–14 Nov, Confirmed). One confirmation message is sent per accepted booking.

## R3 · Never two Confirmed reservations of one room on the same night
- **Start:** R101 (Maya, R7, 12–14 Nov) is Confirmed.
- **Action:** Omar books R7 for 13–15 Nov (the night of the 13th is shared).
- **Visible result:** `Unavailable`.
- **Saved data:** still 1 reservation. No message is sent.
- **Boundary:** Nora books R7 for 14–16 Nov. No night is shared, so the result is `Accepted R102`.
- **Two bookings at the same moment (P09 status: ✅ met):** PostgreSQL enforces the rule with the exclusion constraint `reservations_no_overlap`, so a second overlapping INSERT is refused whichever app instance (or psql session) sends it; the app answers `409 Unavailable`. Evidence: `docs/interleaving.md`, `evidence/race-4-two-instances-after.txt`, and the two P09 tests in `test/api_test.dart`.

## R4 · Check-out must be after check-in
- **Start:** any state.
- **Action:** Omar books R8 for 15–15 Nov.
- **Visible result:** `InvalidDates`.
- **Saved data:** nothing is saved. This check runs before availability is looked at.

## R5 · Cancelling frees the nights
- **Start:** R101 (Maya, R7, 12–14 Nov) is Confirmed.
- **Action:** Maya cancels R101.
- **Visible result:** `true`. A free-room search for 12–14 Nov shows `R7, R8` again.
- **Saved data:** R101 is kept with status **Cancelled**. Cancelled reservations do not block rooms. Cancelling the same reservation twice returns `false`.

## R6 · A failed confirmation message keeps the booking
- **Start:** R7 is free, and the email provider is down.
- **Action:** Maya books R7 for 12–14 Nov.
- **Visible result:** `Accepted R101`, with the failed message reported.
- **Saved data:** R101 is saved and stays Confirmed. A message failure never cancels or hides a booking.
- **P04 status:** ✅ **met**. `reserve()` saves the booking first, then awaits the `NotificationSender`. A failed send is caught and reported as `notificationFailed: true`. Test: `R6: a failed confirmation keeps the booking`.
- **P10:** the email is now sent by a background worker from a bounded queue, so the booking no longer waits for the mail server at all. A confirmation the full queue refuses is counted (`notificationsRejected` on `GET /stats`) and the booking still answers 201: 30 bookings, 30 rooms, 19 confirmations refused (`docs/queue-trace.md`).

---

## Evidence (P09 program: `dart test`, 20 tests passed)

| Req | Checked by | Result |
|---|---|---|
| R1 | Demo line `Free rooms 12-14 Nov: R7, R8` | ✅ |
| R2 | Demo line `Maya books R7 12-14 Nov: Accepted R101` and `Confirmation emails sent: 2` | ✅ |
| R3 | Demo lines for Omar (Unavailable) and Nora (Accepted R102); the race tool against one and two instances; a direct INSERT in psql | ✅ one request at a time · ✅ with overlapping requests since P09 (P03–P08: ❌, see docs/interleaving.md) |
| R4 | Demo line `Omar books R8 15-15 Nov: InvalidDates` | ✅ |
| R5 | Demo lines `Maya cancels R101: true`, then `Free rooms ...: R7, R8` | ✅ |
| R6 | Test `R6: a failed confirmation keeps the booking` (fake sender that fails on purpose) | ✅ |

Full output: [`../evidence/demo-output.txt`](../evidence/demo-output.txt), [`../evidence/race-output.txt`](../evidence/race-output.txt) and [`../evidence/test-output.txt`](../evidence/test-output.txt).
