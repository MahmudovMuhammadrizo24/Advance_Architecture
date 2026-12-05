# P03 – Requirements and the first hotel-booking version

| Path | Contents |
|---|---|
| [hotel-booking/hotel_booking.py](hotel-booking/hotel_booking.py) | The P03 program (one file, in memory) |
| [hotel-booking/docs/requirements.md](hotel-booking/docs/requirements.md) | Requirements R1–R6 with examples and evidence |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | P03 structure, the double-booking race and the plan for P04 |
| [hotel-booking/test_booking_service.py](hotel-booking/test_booking_service.py) | 6 tests that describe P03 behaviour (Step 2 safety net) |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Output of the normal demo and the race demo |

## Run

```text
cd hotel-booking
python hotel_booking.py          # normal demo
python hotel_booking.py --race   # two guests book R7 at the same moment -> double booking
```

Result: the demo prints the expected 9 lines. The race demo shows **2** Confirmed reservations for R7, which breaks R3. This is fixed in later practices.
