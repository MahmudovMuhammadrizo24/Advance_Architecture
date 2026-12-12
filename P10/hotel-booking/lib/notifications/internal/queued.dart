import 'dart:async';
import 'dart:collection';

import '../notifications.dart';

/// Takes confirmations off the request and gives them to a background worker.
///
/// It keeps the NotificationSender promise, so BookingService cannot tell the
/// difference: the booking hands over a Confirmation and carries on. What
/// changes is when the email is sent, and what happens when there are more of
/// them than the worker can keep up with.
///
/// The queue is bounded. When it is full a confirmation is refused and
/// counted rather than waited for, because making the booking wait is the
/// thing this class exists to stop. A refused confirmation is not a failed
/// booking - the room is already the guest's - but it is not free either, and
/// the rejected counter is what makes that cost visible.
///
/// No locks anywhere, and none are needed: Dart runs one piece of code at a
/// time on this isolate, so adding to the queue and reading its length cannot
/// be interleaved with anything.
class QueuedNotificationSender implements CountingNotificationSender {
  QueuedNotificationSender(
    this._sender, {
    this.capacity = 10,
    int workers = 1,
  }) {
    _workers = List.generate(workers, (_) => _work());
  }

  final NotificationSender _sender;

  /// The most confirmations that may wait at once (HOTEL_QUEUE_CAPACITY).
  final int capacity;
  final Queue<Confirmation> _jobs = Queue<Confirmation>();
  late final List<Future<void>> _workers;
  int _accepted = 0;
  int _rejected = 0;
  int _completed = 0;
  bool _stopping = false;

  /// Never waits and never throws: the whole point is that the booking is
  /// not held up. It either fits, or it is refused and counted.
  @override
  void sendConfirmation(Confirmation confirmation) {
    if (_jobs.length >= capacity) {
      _rejected++;
      return;
    }
    _jobs.add(confirmation);
    _accepted++;
  }

  @override
  NotificationCounts counts() =>
      NotificationCounts(_accepted, _rejected, _completed, _jobs.length);

  /// Stops the workers. With drain the queue is emptied first, so a polite
  /// shutdown owes nobody an email; without it, whatever is still queued dies
  /// with the process. Either way a job a worker has already started is
  /// finished.
  Future<void> close({bool drain = true}) async {
    if (drain) {
      while (_jobs.isNotEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }
    _stopping = true;
    await Future.wait(_workers);
  }

  /// One worker: take a job, send it, count it, repeat, until told to stop.
  /// The short sleep on an empty queue is what lets it notice the stop.
  Future<void> _work() async {
    while (!_stopping) {
      if (_jobs.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        continue;
      }
      final confirmation = _jobs.removeFirst();
      try {
        await _sender.sendConfirmation(confirmation);
        _completed++;
      } on Object {
        // A confirmation that could not be sent is lost, and saying so is
        // the point: it stays counted as accepted but never completed, so
        // accepted != completed + queued, which is exactly the signal that
        // work went missing.
      }
    }
  }
}
