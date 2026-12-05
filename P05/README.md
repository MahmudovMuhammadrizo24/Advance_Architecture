# P05 – Business contexts for the hotel app

Design only: the P04 code is **unchanged** (still 8 passing tests). Today the hotel is split into four bounded contexts, so that P06 can turn each one into a module.

| Path | Contents |
|---|---|
| [hotel-booking/docs/quality-scenarios.md](hotel-booking/docs/quality-scenarios.md) | **NEW:** stakeholders and S1–S6, seven lines each, every measure has a number |
| [hotel-booking/docs/contexts.md](hotel-booking/docs/contexts.md) | **NEW:** 18 words, 4 contexts, same word with different meanings, 8 rule owners, 3 borders |
| [hotel-booking/docs/diagrams.drawio](hotel-booking/docs/diagrams.drawio) | **NEW** page "Context map" (open in app.diagrams.net) |
| [hotel-booking/docs/requirements.md](hotel-booking/docs/requirements.md), [design-notes.md](hotel-booking/docs/design-notes.md) | R1–R6 and the P03/P04 notes, unchanged |
| [hotel-booking/evidence/test-output.txt](hotel-booking/evidence/test-output.txt) | 8 tests still pass |

## Context map (same as the draw.io page)

```mermaid
flowchart LR
    R["<b>Reservations</b><br/>guests, stays, R101<br/>Confirmed / Cancelled"]
    Ro["<b>Rooms (Inventory)</b><br/>number, type, nightly price<br/>in / out of service"]
    P["<b>Payments</b><br/>deposits<br/>Paid / Declined"]
    N["<b>Notifications</b><br/>email / SMS<br/>Sent / Failed"]
    R -- "Asks: which rooms exist?" --> Ro
    R -- "Asks: take a deposit (P17)" --> P
    R -. "Announces: ReservationConfirmed" .-> N
    style R fill:#D5E8D4,stroke:#82B366
```

## Checklist

| Item | Done |
|---|---|
| quality-scenarios.md: stakeholders and S1–S6 with numbers | ✅ |
| contexts.md: Words (18) | ✅ |
| contexts.md: 4 context sections (Job, Words, Rules, Needs, Tells) | ✅ |
| contexts.md: Same word, different meaning (Room, Status, Cancel) and the danger sentence | ✅ |
| contexts.md: Rule owners (8 cards) | ✅ |
| contexts.md: Between contexts (3 borders with fields) | ✅ |
| diagrams.drawio: Context map (4 boxes, Reservations green, 3 arrows, 2 solid and 1 dotted) | ✅ |
| Code unchanged, 8 tests pass (`python -m unittest -v`) | ✅ |
