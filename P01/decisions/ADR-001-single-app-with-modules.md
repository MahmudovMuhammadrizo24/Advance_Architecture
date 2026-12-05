# ADR-001: Start with one app containing Booking, Storage and Notification modules

**Status:** Proposed (optional note for P01)

- **Problem:** A small team needs a first version whose responsibilities are clear and easy to explain.
- **Choice:** One application with three modules: Booking, Storage and Notification.
- **Reason / benefit:** A small team can run and release one app while keeping the three jobs separate.
- **Cost:** All modules are released together, so an email change ships with the whole app.
- **Alternative:** Separate services. These would allow independent releases but add communication, recovery and operating work.
- **Reconsider when:** There is evidence that email must be released independently of booking, and that this is worth the extra work.
