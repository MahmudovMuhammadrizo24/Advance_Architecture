# Worked examples

Every example uses the same pattern: **Start → Action → Visible result → Saved-data result.**

## 1. Last ticket: two customers at once
- **Start:** Friday's concert has capacity 20 and 19 confirmed bookings.
- **Action:** Alex and Emma both click Book. Their requests overlap.
- **Visible result:** One of them sees *Confirmed*. The other sees *Sold out*.
- **Saved-data result:** Exactly one new booking is saved. The total is 20, never 21.

> The broken classroom model checks availability and saves later, so both requests see 19 and the total reaches 21. The Dart model shows this: `CheckThenSaveBookingService` saves ticket 21 (see [evidence/demo-output.txt](evidence/demo-output.txt)). Checking availability does not reserve a ticket.

## 2. Sold out
- **Start:** Friday has 20 confirmed bookings out of 20.
- **Action:** Alex clicks Book.
- **Visible result:** *Sold out*.
- **Saved-data result:** No new booking is saved. The count stays at 20.

## 3. Double click
- **Start:** Alex has no booking for Friday and tickets are available.
- **Action:** Alex clicks Book twice because the app is slow.
- **Visible result:** Both requests show booking B42.
- **Saved-data result:** B42 is saved once. The second request returns the existing B42.

## 4. Missing reply (timeout)
- **Start:** Alex sends a booking request.
- **Action:** The server saves B42, but the reply does not reach his phone in time.
- **Visible result:** "We could not get a result. Check My bookings."
- **Saved-data result:** B42 exists. Alex opens My bookings, finds B42 and does not book again.

## 5. Email failure
- **Start:** B42 is Confirmed and the email service is unavailable.
- **Action:** Alex opens My bookings.
- **Visible result:** "Booking confirmed. Email pending."
- **Saved-data result:** B42 stays unchanged. Only the email for B42 is retried. No second booking is created.
