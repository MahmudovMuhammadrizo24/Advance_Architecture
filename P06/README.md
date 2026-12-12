# P06 – Modular monolith: the borders become real in the code

The P05 design turned into Dart code: four modules (Rooms, Reservations, Payments, Notifications), each with a public contract and internal code. `bin/main.dart` is the only app file that names internal classes. A small Dart border checker guards the 3 borders, and `dart test` runs it too.

| Path | Contents |
|---|---|
| [hotel-booking/lib/](hotel-booking/lib/) | `rooms/`, `reservations/`, `payments/` and `notifications/`: `<module>.dart` is each module's contract, `internal/` its internal code |
| [hotel-booking/bin/main.dart](hotel-booking/bin/main.dart) | The wiring: the only app file that imports `internal/` |
| [hotel-booking/tool/](hotel-booking/tool/) | `border_check.dart` (the 3 rules) and `check_borders.dart` (command line) |
| [hotel-booking/test/](hotel-booking/test/) | The same 8 behaviour tests (only imports and the fake sender changed) and `architecture_test.dart` (3 borders + 1 self-test) |
| [hotel-booking/docs/adr-001-modular-monolith.md](hotel-booking/docs/adr-001-modular-monolith.md) | **NEW** ADR-001 |
| [hotel-booking/docs/design-notes.md](hotel-booking/docs/design-notes.md) | **NEW** P06 sections: Before, Modules, Architecture rules, Broken on purpose, After |
| [hotel-booking/docs/diagrams.drawio](hotel-booking/docs/diagrams.drawio) | **NEW** page "Modules" |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Test, border check (green and broken on purpose), demo and race output |

## Run

```text
cd hotel-booking
dart pub get
dart test                          # 12 tests: 8 behaviour + 4 architecture
dart run tool/check_borders.dart   # Borders: 3 kept, 0 broken.
dart run bin/main.dart             # same nine lines as P04
dart run bin/main.dart --race      # still double-books (fixed in P09)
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
    R -. "Forbidden (border check fails)" .-> NI
    linkStyle 4 stroke:#CC0000,color:#CC0000
    classDef green fill:#D5E8D4,stroke:#82B366
    classDef purple fill:#E1D5E7,stroke:#9673A6,stroke-dasharray: 4 3
```

## Why a custom checker

Python had import-linter; Dart has no ready tool for borders inside one package. `lib/src/` privacy only works between packages, and here all four modules are one package. So `tool/border_check.dart` reads the import lines itself (about 100 lines, no extra dependencies). ADR-001 notes the alternative: one package per module.
