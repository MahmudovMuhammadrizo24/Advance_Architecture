# P04 – Refactoring the hotel-booking app

Same behaviour as P03, cleaner structure: `BookingService` depends on two interfaces (`ReservationStore` and `NotificationSender`). SMS was added without editing it, and **R6 is now met**.

| Path | Contents |
|---|---|
| [hotel-booking/lib/src/](hotel-booking/lib/src/) | `domain.dart`, `stores.dart`, `notifications.dart`, `booking.dart` |
| [hotel-booking/bin/main.dart](hotel-booking/bin/main.dart) | Demo and race demo; the one place that picks the real store and sender |
| [hotel-booking/test/booking_service_test.dart](hotel-booking/test/booking_service_test.dart) | 8 tests (6 from Step 2 plus R6 and SMS) |
| [hotel-booking/step2/](hotel-booking/step2/) | The Step 2 tests written against P03, kept unchanged |
| [hotel-booking/docs/](hotel-booking/docs/) | `requirements.md` (R6 now ✅) and `design-notes.md` (new P04 section) |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Demo, race and test output |

## Run

```text
cd hotel-booking
dart pub get
dart test                        # 8 tests, all passed
dart run bin/main.dart           # same 9 lines as P03
dart run bin/main.dart --race    # still double-books R7 (fixed in later practices)
```
