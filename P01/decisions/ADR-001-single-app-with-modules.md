# ADR-001: Start with one Dart app containing Booking, Storage and Notification modules

**Status:** Proposed (optional note for P01)

- **Problem:** A small team needs a first version whose responsibilities are clear and easy to explain.
- **Choice:** One Dart application (one package) with three modules: Booking, Storage and Notification. In the P01 model they are the files `booking.dart`, `storage.dart` and `notification.dart` under `ticket_booking/lib/src/`.
- **Reason / benefit:** A small team can run and release one app while keeping the three jobs separate. Booking talks to Notification only through the `EmailSender` interface, so a failing email can be simulated in a test.
- **Cost:** All modules are released together, so an email change ships with the whole app. Inside one package Dart does not stop one module from importing another's internals; that border is kept by review only for now.
- **Alternative:** Separate services. These would allow independent releases but add communication, recovery and operating work.
- **Reconsider when:** There is evidence that email must be released independently of booking, and that this is worth the extra work.
