# Peer feedback and limits

> Swap one requirement with another pair. Ask them to retell it: start, action, visible message and saved-data result. Replace the example below with your real review.

| | |
|---|---|
| **Reviewed by** | _other pair's names_ |
| **Requirement reviewed** | Sold out |
| **Before** | "When Friday is full, show Sold out." |
| **Unclear phrase** | "full": what count? Is another booking saved or not? |
| **Suggestion** | State the starting count, whether a booking is saved, and the final count |
| **After** | "When Friday has 20 confirmed bookings, show Sold out, save no new booking and keep the count at 20." |
| **Rule that applies** | R1 – Capacity |

## Limits
This is a **reviewed plan**. The rules are checked by tests against an in-memory Dart model only; no real app has been tested.
When a real test happens later, record the inputs, app version, expected result, actual result and limits.
