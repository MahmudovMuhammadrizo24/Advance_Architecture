# ticket_booking (P01, Dart)

An executable model of the P01 version-one rules. It has no UI, no database and no real email; everything is in memory.

| File | Module (Context.md) | Job |
|---|---|---|
| `lib/src/model.dart` | — | `Concert`, `Booking`, `EmailStatus`, results `Confirmed` / `SoldOut` |
| `lib/src/booking.dart` | Booking | `BookingService`: `available` (FN1), `book` (FN2, R1, R2), `myBookings` (FN3), `retryEmail` (Q3) |
| `lib/src/storage.dart` | Storage | `InMemoryBookingStore` |
| `lib/src/notification.dart` | Notification | `EmailSender` interface and `FakeEmailSender` |
| `lib/src/broken_model.dart` | — | `CheckThenSaveBookingService`: the broken model from worked example 1, kept to show the bug |
| `test/worked_examples_test.dart` | — | 8 tests, one per worked example / requirement |

## Run

```text
dart pub get
dart test                    # 8 tests
dart run example/demo.dart   # last-ticket example: broken model vs BookingService
```

## Why R1 holds here

In `BookingService._decideAndSave` the capacity check and the save run with no `await` between them.
Dart runs one isolate on one event loop, so that synchronous block finishes before any other request can start.
`CheckThenSaveBookingService` puts an `await` between the check and the save, and the demo shows it saving ticket 21.

This only holds inside one Dart process with memory storage. With a real database or several server processes the check and save must be made atomic in another way (lock, transaction or constraint), which later practices cover.
