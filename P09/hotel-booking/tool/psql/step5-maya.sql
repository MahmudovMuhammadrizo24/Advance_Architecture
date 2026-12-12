-- P09 Step 5, terminal A (Maya): SELECT ... FOR UPDATE on the room's guard row.
-- Every line it prints is: seconds since 1970 | who | what happened.
\set QUIET on
\pset tuples_only on
\pset format unaligned
BEGIN;
SELECT extract(epoch FROM clock_timestamp()) || '|Maya|BEGIN';
-- Take the room's guard row. Any other session that asks for the same row now waits here.
SELECT version FROM room_booking_guard WHERE room = 'R7' FOR UPDATE \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Maya|SELECT ... FOR UPDATE returned, so Maya holds the lock on R7';
SELECT count(*) AS overlaps FROM reservations
WHERE room = 'R7' AND status = 'Confirmed'
  AND check_in < '2026-11-14' AND '2026-11-12' < check_out \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Maya|overlap check sees ' || :overlaps;
-- The booking's other work, with the transaction (and the lock) still open: one second.
SELECT pg_sleep(1) \gset
SELECT (:overlaps > 0) AS taken \gset
\if :taken
  SELECT extract(epoch FROM clock_timestamp()) || '|Maya|refuses: Unavailable';
\else
  INSERT INTO reservations (id, guest_name, guest_email, room, check_in, check_out, status)
  VALUES ('R101', 'Maya', 'maya@example.com', 'R7', '2026-11-12', '2026-11-14', 'Confirmed');
  SELECT extract(epoch FROM clock_timestamp()) || '|Maya|INSERT R101';
\endif
COMMIT;
SELECT extract(epoch FROM clock_timestamp()) || '|Maya|COMMIT, which releases the lock';
