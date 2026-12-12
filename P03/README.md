# P03 – Requirements and the first hotel-booking version

| Path | Contents |
|---|---|
| [hotel-booking/lib/hotel_booking.dart](hotel-booking/lib/hotel_booking.dart) | The P03 program (one library, in memory) |
| [hotel-booking/bin/main.dart](hotel-booking/bin/main.dart) | The normal demo and the race demo |
| [hotel-booking/docs/requirements.md](hotel-booking/docs/requirements.md) | Requirements R1–R6 with examples and evidence |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | P03 structure, the double-booking race and the plan for P04 |
| [hotel-booking/test/booking_service_test.dart](hotel-booking/test/booking_service_test.dart) | 6 tests that describe P03 behaviour (Step 2 safety net) |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Output of the tests, the normal demo and the race demo |

## Run

```text
cd hotel-booking
dart pub get
dart test                         # 6 tests
dart run bin/main.dart            # normal demo
dart run bin/main.dart --race     # two guests book R7 at the same moment -> double booking
```

Result: the demo prints the expected 9 lines. The race demo shows **2** Confirmed reservations for R7, which breaks R3. In Dart there are no threads here: the race comes from the `await` between the check and the save. This is fixed in later practices.
