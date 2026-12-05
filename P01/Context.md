# Context sketch

The box is our system. People and the email provider are outside it.

```mermaid
flowchart LR
    C[Customer<br/>Alex / Emma]
    O[Organiser<br/>Claire]
    S[Support<br/>Daniel]
    E[Email provider]
    T((Ticket app))

    C -- booking request --> T
    T -- booking result --> C
    O -- request confirmed-booking list --> T
    T -- confirmed-booking list --> O
    S -- lookup B42 --> T
    T -- B42 booking status --> S
    T -- send confirmation for B42 --> E
    E -- sent or failed --> T
```

| # | From → To | Message |
|---|---|---|
| 1 | Customer → Ticket app | booking request |
| 2 | Ticket app → Customer | booking result |
| 3 | Organiser Claire → Ticket app | request confirmed-booking list |
| 4 | Ticket app → Organiser Claire | confirmed-booking list |
| 5 | Support Daniel → Ticket app | lookup B42 |
| 6 | Ticket app → Support Daniel | B42 booking status |
| 7 | Ticket app → Email provider | send confirmation for B42 |
| 8 | Email provider → Ticket app | sent or failed |

## Inside the app (modules, kept separate from the context sketch)

| Module | Responsibility |
|---|---|
| Booking | Decides whether to confirm a request (applies R1 and R2) |
| Storage | Remembers bookings and their status |
| Notification | Tries to deliver the email and retries if it fails |

All three are parts of **one application**. Notification never decides who gets the last ticket.
