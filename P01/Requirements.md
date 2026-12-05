# Requirements

## Three functional needs

### FN1 – See availability
- **Start:** Friday's concert is listed, with capacity 20 and 17 confirmed bookings.
- **Action:** The customer selects Friday.
- **Visible result:** "3 tickets available". This is information about the current moment, not a promise that a later booking will succeed.
- **Saved data:** Nothing changes.

### FN2 – Book one ticket
- **Start:** Friday has capacity 20 and 19 confirmed bookings. Alex has no Friday booking.
- **Action:** Alex clicks Book for Friday.
- **Visible result:** *Confirmed*, with the reference B42 and the concert name.
- **Saved data:** One booking (B42, Alex, Friday, Confirmed) is saved. The total is 20.

### FN3 – Check booking status
- **Start:** Alex's B42 is saved for Friday.
- **Action:** Alex opens *My bookings*.
- **Visible result:** B42, Friday, Confirmed (and the email status, for example *Email pending*).
- **Saved data:** No new booking is saved. Reading the list changes nothing.

## Two booking rules (invariants)

### R1 – Capacity
Confirmed bookings for a concert **never exceed that concert's capacity**. This holds even when requests overlap.
- **Check against:** the last-ticket example. Start with 19 of 20 booked. Alex and Emma send overlapping requests. One is confirmed, one gets *Sold out*, and the saved count is 20.

### R2 – No duplicates
In version one, a customer has **at most one confirmed booking per concert**. A repeated request returns the existing booking.
- **Check against:** the repeat-click example. Alex already has B42 for Friday and sends the same request again. He gets B42 back and no second Friday booking is saved.

**Meaning of Confirmed:** a saved booking that gives one customer entry to one concert. It does **not** mean an email was delivered or a green banner was shown.

> These rules say *what must stay true*. They do not choose a mechanism such as a lock, a transaction or a database constraint. That choice comes in later lessons (L06, P11 and P13).

## Three quality concerns

| # | Quality | Condition | Action | Observable result |
|---|---|---|---|---|
| Q1 | Accessibility | Alex uses only a keyboard | Selects Friday, clicks Book and moves to the result | He completes the booking and can read the outcome without a mouse |
| Q2 | Recovery | The booking reply is lost (timeout) | Alex opens *My bookings* | He sees B42's saved status before he tries to book again |
| Q3 | Clarity | B42 is saved but the email failed | Alex views his booking | The screen shows "Booking confirmed" and "Email pending" as separate statuses |

**Performance (proposed, target to agree):** 20 synthetic booking requests in one stated test environment. Measure the time from request arrival to the visible result, and compare it with a target **to be agreed**. The app does not exist yet, so we make no claim that it is "fast".

## Acceptance example – sold out (proposed)
- **Given** Friday has 20 confirmed bookings for 20 tickets
- **When** Alex clicks Book
- **Then** show *Sold out*, save no new booking, and keep the count at 20.

## Acceptance example – last ticket (proposed)
- **Given** 20 tickets and 19 confirmed bookings
- **When** Alex and Emma send overlapping requests
- **Then** one gets a new confirmation, the other gets *Sold out*, and the final saved count is 20.

Two successful network replies alone would **not** prove the limit held. The saved count must also be checked.
