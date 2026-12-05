# P06 – Modular monolith: the borders become real in the code

The P05 design turned into code: four modules (Rooms, Reservations, Payments, Notifications), each with a public contract and internal code. `main.py` is the only app file that names internal classes. Three import-linter contracts guard the borders.

| Path | Contents |
|---|---|
| [hotel-booking/hotel_booking/](hotel-booking/hotel_booking/) | `rooms/`, `reservations/`, `payments/` and `notifications/`: `__init__.py` is each module's contract, `internal.py` its internal code |
| [hotel-booking/main.py](hotel-booking/main.py) | The wiring: the only app file that imports `internal` |
| [hotel-booking/pyproject.toml](hotel-booking/pyproject.toml) | The 3 border checks (import-linter) |
| [hotel-booking/test_booking_service.py](hotel-booking/test_booking_service.py) | The same 8 behaviour tests (only imports and the fake sender changed) |
| [hotel-booking/docs/adr-001-modular-monolith.md](hotel-booking/docs/adr-001-modular-monolith.md) | **NEW** ADR-001 |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | **NEW** P06 sections: Before, Modules, Architecture rules, Broken on purpose, After |
| [hotel-booking/docs/diagrams.drawio](hotel-booking/docs/diagrams.drawio) | **NEW** page "Modules" |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Test, lint-imports (green and broken on purpose), demo and race output |

## Run

```text
cd hotel-booking
python -m pip install import-linter   # once
python -m unittest -v                 # 8 tests OK
lint-imports                          # Contracts: 3 kept, 0 broken.
python main.py                        # same nine lines as P04
python main.py --race                 # still double-books (fixed in P09)
```

```mermaid
flowchart TB
    R["<b>Reservations</b><br/>BookingService"]:::green
    RC["Rooms contract<br/>Room, RoomCatalog"]
    PC["Payments contract<br/>PaymentService, PaymentStatus"]
    NC["Notifications contract<br/>Confirmation, NotificationSender"]
    NI["Notifications internal<br/>EmailNotificationSender"]:::purple
    R -. Uses .-> RC
    R -. Uses .-> PC
    R -. Uses .-> NC
    NI -. Implements .-> NC
    R -. "Forbidden (lint-imports fails)" .-> NI
    linkStyle 4 stroke:#CC0000,color:#CC0000
    classDef green fill:#D5E8D4,stroke:#82B366
    classDef purple fill:#E1D5E7,stroke:#9673A6,stroke-dasharray: 4 3
```
