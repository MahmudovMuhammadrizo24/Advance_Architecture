# Quality scenarios

## Stakeholders

| Who | What they care about |
|---|---|
| Guest | Finds a free room quickly; never loses a booking |
| Receptionist | Never promises one room twice; can cancel at the desk |
| Hotel manager (domain expert) | Knows the rules; wants deposits and SMS soon |
| Development team | Can change one area without breaking the others |
| Email/SMS and payment providers | Outside systems that can be slow or down |

## S1 · Performance: free-room search stays fast under load

| Part | S1 |
|---|---|
| Source | 200 guests |
| Stimulus | They search free rooms for 12–14 Nov |
| Environment | All 200 searches arrive within one minute, normal operation |
| Artifact | The free-room search: `BookingService.find_free_rooms` |
| Response | Every guest gets the correct list of free rooms |
| Measure | p95 response time ≤ 1 second (190 of 200 searches answer within 1 s) |
| Checked in | P08 (cache), P23 (load test) |

## S2 · Data integrity: no double booking under concurrency

| Part | S2 |
|---|---|
| Source | 100 pairs of guests |
| Stimulus | Each pair books the same room for the same nights at the same moment |
| Environment | Concurrent requests, normal operation |
| Artifact | `BookingService.reserve` and the reservation store |
| Response | Exactly one reservation per pair is Confirmed; the other guest gets Unavailable |
| Measure | 100 Confirmed reservations in total; 0 double bookings |
| Checked in | P09 |

## S3 · Availability: a failed message keeps the booking

| Part | S3 |
|---|---|
| Source | The email provider |
| Stimulus | It stops answering |
| Environment | For 10 minutes, during normal bookings |
| Artifact | `BookingService.reserve` and the notification sender |
| Response | Every valid booking is still Accepted and saved; the failed message is reported |
| Measure | 0 lost bookings; every failed message is counted |
| Checked in | P04 (R6 test, done) and P10 |

## S4 · Security: a guest cannot read someone else's reservation

| Part | S4 |
|---|---|
| Source | A signed-in guest (e.g. Omar) |
| Stimulus | Tries 100 times to read another guest's reservation (e.g. Maya's R101) |
| Environment | Normal operation, public API |
| Artifact | The reservation lookup |
| Response | Every attempt is refused; the attempts are logged |
| Measure | 0 reservations shown to the wrong guest out of 100 attempts |
| Checked in | P21 |

## S5 · Modifiability: SMS without touching the booking rule

| Part | S5 |
|---|---|
| Source | The hotel manager |
| Stimulus | Asks for SMS confirmations as well as email |
| Environment | Development time |
| Artifact | The notification senders |
| Response | A new sender is added; `BookingService` is not edited |
| Measure | `BookingService` 0 lines changed; at most 2 files change |
| Checked in | P04 (SMS sender and test, done) |

## S6 · Sustainability: less energy for the same work

| Part | S6 |
|---|---|
| Source | The development team |
| Stimulus | Changes the free-room search (e.g. adds a cache) |
| Environment | The same 1,000 completed searches, measured before and after the change on the same server |
| Artifact | The free-room search and its data access |
| Response | The same correct results with less energy |
| Measure | At least 20% fewer watt-hours per 1,000 completed searches (e.g. 50 Wh → ≤ 40 Wh) |
| Checked in | P08, P24 |
