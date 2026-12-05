# P04 – Refactoring the hotel-booking app

Same behaviour as P03, cleaner structure: `BookingService` depends on two protocols (`ReservationStore` and `NotificationSender`). SMS was added without editing it, and **R6 is now met**.

| Path | Contents |
|---|---|
| [hotel-booking/hotel_booking/](hotel-booking/hotel_booking/) | `domain.py`, `stores.py`, `notifications.py`, `booking.py` |
| [hotel-booking/main.py](hotel-booking/main.py) | Demo and race demo; the one place that picks the real store and sender |
| [hotel-booking/test_booking_service.py](hotel-booking/test_booking_service.py) | 8 tests (6 from Step 2 plus R6 and SMS) |
| [hotel-booking/Step2/](hotel-booking/Step2/) | The Step 2 tests written against P03 |
| [hotel-booking/docs/](hotel-booking/docs/) | `requirements.md` (R6 now ✅) and `design-notes.md` (new P04 section) |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Demo, race and test output |

## Run

```text
cd hotel-booking
python -m unittest -v    # 8 tests, OK
python main.py           # same 9 lines as P03
python main.py --race    # still double-books R7 (fixed in later practices)
```
