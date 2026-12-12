# P01 – Ticket-booking app: project baseline

**Course:** Advanced Software Design and Architecture (PDP University)
**Practice:** P01 – Course introduction workshop and project baseline
**Group:** 23-314 SW
**Language for the course project:** Dart (SDK 3.14)
**Type:** Planning and review. The only code is a small in-memory Dart model that turns the worked examples into tests. No real concert data.

## The brief (fictional)

Claire organises concerts. Right now she takes ticket requests through messages and cannot keep an accurate list.
She needs an app that keeps a correct list of confirmed bookings and tells each customer what happened.

Version-one classroom rules: **20 unnumbered tickets per concert, one ticket per customer, no payment.**

## Files

| File | Contents |
|---|---|
| [Worked-example.md](Worked-example.md) | Example scenarios: last ticket, double click, missing reply, email failure |
| [Scope.md](Scope.md) | People, needs, version-one scope and unresolved policy questions |
| [Requirements.md](Requirements.md) | 3 functional needs, 2 booking rules, 3 quality concerns, acceptance examples |
| [Context.md](Context.md) | Context sketch (who talks to the app) and internal modules |
| [Glossary.md](Glossary.md) | 5 business terms |
| [Team.md](Team.md) | Who drafted and who checked each part |
| [Tool-access.md](Tool-access.md) | Tool-access checklist |
| [Peer-review.md](Peer-review.md) | Peer feedback, before/after revision and limits |
| [decisions/ADR-001-single-app-with-modules.md](decisions/ADR-001-single-app-with-modules.md) | Decision record: one Dart app with three modules |
| [reflections/Individual-reflection.md](reflections/Individual-reflection.md) | Personal reflection (each person writes their own) |
| [ticket_booking/](ticket_booking/) | Dart model of the rules: Booking, Storage and Notification modules, 8 tests |
| [evidence/](evidence/) | `dart analyze`, `dart test` and demo output |

## Run the model

```text
cd ticket_booking
dart pub get
dart test
dart run example/demo.dart
```

## Evidence status

- **Tested:** the 8 worked examples and acceptance examples run as tests against an in-memory model ([evidence/test-output.txt](evidence/test-output.txt)). The broken check-then-save model really does save ticket 21 ([evidence/demo-output.txt](evidence/demo-output.txt)).
- **Not tested:** a real app. There is no UI, database, network or email provider yet, so Q1 (keyboard access), Q2 (a real timeout) and performance are still *proposed*.
- The model proves the rules hold inside one Dart process only. It says nothing yet about several servers or a database.
