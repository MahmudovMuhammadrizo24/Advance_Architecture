# Hotel contexts

## Words

| Word | Meaning here | Name in our code |
|---|---|---|
| Stay | Check-in to check-out, half-open: 12–14 Nov = the nights of the 12th and 13th | `DateRange` |
| Reservation | Guest + room + stay + status, with an id such as R101 | `Reservation` |
| Confirmed | The room is promised to this guest for these nights | `ReservationStatus.CONFIRMED` |
| Guest | The person who books, with a name and email (Maya, maya@example.com) | `Guest` |
| Room | A room the hotel sells, with a number and type (R7 Standard, R8 Deluxe) | `Room` (number, type) |
| Room type | The kind of room, which sets its price: Standard or Deluxe | `Room.type` |
| Nightly price | What one night in a room costs; depends on the room type (Deluxe costs more than Standard) | not in code yet |
| Out of service | A room taken off sale, e.g. R8 closed for repairs next week | not in code yet |
| Cancelled | The promise is withdrawn; the nights are free again | `ReservationStatus.CANCELLED` |
| Book | Ask for a room for a stay; the answer is Accepted, Unavailable or InvalidDates | `BookingService.reserve(guest, room, stay)` |
| Cancel | Withdraw a reservation, e.g. Maya cancels R101 | `BookingService.cancel(reservation_id)` |
| Free rooms | Rooms with no Confirmed reservation sharing a night with the stay | `BookingService.find_free_rooms(stay)` |
| Deposit | 30% of the stay's price, taken when the guest books | not in code yet |
| Paid | The deposit was taken successfully | not in code yet |
| Declined | The payment provider refused the deposit | not in code yet |
| Confirmation message | The email or SMS telling the guest the booking is confirmed | `NotificationSender.send_confirmation(reservation)` |
| Sent | The message was delivered to the provider | not in code yet |
| Failed | The message could not be delivered; the booking is not affected | not in code yet (today only `BookingResult.notification_failed`) |

---

## Rooms

Job: knows which rooms the hotel sells.

| Word | Meaning here |
|---|---|
| Room | A room the hotel sells: number, type, nightly price, in or out of service |
| Room type | Standard or Deluxe; sets the nightly price |
| Nightly price | What one night costs for this room type |
| Out of service | The room is off sale and not offered to guests |

Rules this context owns:
- A room that is out of service is not offered to guests. (card 4)
- The nightly price depends on the room type. (card 5)

Needs from other contexts: nothing.
Tells other contexts: nothing. It answers questions from Reservations and Payments.

## Reservations

Job: decides whether a guest gets a room for some nights, and keeps every reservation.

| Word | Meaning here |
|---|---|
| Stay | Check-in to check-out, half-open: 12–14 Nov = the nights of the 12th and 13th |
| Reservation | Guest + room number + stay + status, with an id such as R101 |
| Confirmed | The room is promised to this guest for these nights |
| Cancelled | The promise is withdrawn; the nights are free again |
| Guest | The person who books: name and email |
| Book | Ask for a room for a stay: Accepted, Unavailable or InvalidDates |
| Cancel | Withdraw a reservation; it stays saved as Cancelled |
| Free rooms | Rooms with no Confirmed reservation sharing a night with the stay |

Rules this context owns:
- A room never has two Confirmed reservations that share a night. (card 1)
- Check-out must be after check-in. (card 2)
- Cancelling a reservation frees its nights for new bookings. (card 3)

Needs from other contexts: the list of rooms (Rooms); from P17, a deposit result (Payments).
Tells other contexts: ReservationConfirmed (Notifications).

## Payments

Job: takes deposits and records whether they were paid.

| Word | Meaning here |
|---|---|
| Deposit | 30% of the stay's price, taken when the guest books |
| Paid | The deposit was taken |
| Declined | The provider refused the deposit |

Rules this context owns:
- The deposit is 30% of the stay's price. (card 6)
- Only a Paid deposit can be refunded. (card 7)

Needs from other contexts: the deposit amount, which arrives with Reservations' request (from P17).
Tells other contexts: nothing. It answers Reservations with Paid or Declined.

## Notifications

Job: tells guests what happened, by email or SMS.

| Word | Meaning here |
|---|---|
| Confirmation message | The email or SMS that tells the guest the booking is confirmed |
| Sent | The message reached the provider |
| Failed | The message could not be delivered |

Rules this context owns:
- A failed message is recorded as Failed and never changes the reservation. (card 8, R6)

Needs from other contexts: nothing. It only reacts to ReservationConfirmed.
Tells other contexts: nothing.

---

## Same word, different meaning

| Word | Rooms | Reservations | Payments | Notifications |
|---|---|---|---|---|
| Room | R8: Deluxe, nightly price, in or out of service | Only the number R8 on a reservation | Not used | Text in the message: "Room R8" |
| Status | In service / out of service | Confirmed / Cancelled | Paid / Declined | Sent / Failed |
| Cancel | Take a room off sale | Withdraw a reservation and free its nights | Refund a Paid deposit | Not used |

If Notifications could set a reservation's status to Failed, one failed SMS would overwrite Confirmed. Maya would lose R7 because of a message, which breaks rule R6 (a failed message never changes the booking).

---

## Rule owners

| Card | Rule | Owner | Why this owner |
|---|---|---|---|
| 1 | A room never has two Confirmed reservations that share a night. | Reservations | It keeps every reservation of the room, so it can check them all together. |
| 2 | Check-out must be after check-in. | Reservations | The stay is its word, and it refuses wrong dates before anything else is checked. |
| 3 | Cancelling a reservation frees its nights for new bookings. | Reservations | It keeps the reservation status; only Confirmed reservations block a room. |
| 4 | A room that is out of service is not offered to guests. | Rooms | It knows which rooms are on sale. |
| 5 | The nightly price depends on the room type. | Rooms | It keeps each room's type and price. |
| 6 | The deposit is 30% of the stay's price. | Payments | Money rules belong to Payments; it asks Rooms for the nightly price. |
| 7 | Only a Paid deposit can be refunded. | Payments | It keeps the payment status. |
| 8 | A failed message is recorded as Failed and never changes the reservation. | Notifications | It keeps the message status, and it can only record its own status (R6). |

---

## Between contexts

### Reservations → Notifications: ReservationConfirmed (event)

Sent when: a reservation is saved as Confirmed.

Fields:
- reservationId: R101
- guestEmail: maya@example.com
- roomNumber: R7
- checkIn: 2026-11-12
- checkOut: 2026-11-14

Reservations does not wait for an answer. A failed message never changes R101 (rule R6).

Never crosses: Reservations' list of reservations. Notifications never reads it.

### Reservations → Rooms: which rooms exist? (question)

Sent when: a guest searches free rooms or books a room.

What Reservations sends: nothing but the question (later possibly the stay, so Rooms can leave out rooms that are out of service on those nights).

The answer and its fields:
- for each room on sale: roomNumber (R7, R8) and roomType (Standard, Deluxe)

Never crosses: reservations, guests or stays. Rooms never knows who booked what.

### Reservations → Payments: take a deposit (question, from P17)

Sent when: a booking needs a deposit (from P17, as one step of the reservation saga).

What Reservations sends:
- reservationId: R101
- amount: the deposit, 30% of the stay's price

The answer and its fields:
- reservationId: R101
- status: Paid or Declined

Reservations decides what a Declined answer means for the booking.

Never crosses: card details or the payment provider's data (these stay in Payments), and the reservation list (it stays in Reservations).
