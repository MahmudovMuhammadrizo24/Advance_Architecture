-- P09 Step 6, terminal A (Maya): optimistic version checking on the same guard row.
\set QUIET on
\pset tuples_only on
\pset format unaligned
BEGIN;
SELECT extract(epoch FROM clock_timestamp()) || '|Maya|BEGIN';
-- A plain SELECT. No lock, so no other session waits for this one.
SELECT version FROM room_booking_guard WHERE room = 'R7' \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Maya|reads version = ' || :version || '   (a plain SELECT: no lock, no wait)';
SELECT count(*) AS overlaps FROM reservations
WHERE room = 'R7' AND status = 'Confirmed'
  AND check_in < '2026-11-14' AND '2026-11-12' < check_out \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Maya|overlap check sees ' || :overlaps;
-- The booking's other work: one second, during which terminal B claims the version first.
SELECT pg_sleep(1) \gset
-- Claim the version we read. If somebody else already moved it on, this matches no row.
WITH claim AS (
  UPDATE room_booking_guard SET version = version + 1
  WHERE room = 'R7' AND version = :version
  RETURNING 1
) SELECT count(*) AS claimed FROM claim \gset
\if :claimed
  INSERT INTO reservations (id, guest_name, guest_email, room, check_in, check_out, status)
  VALUES ('R101', 'Maya', 'maya@example.com', 'R7', '2026-11-12', '2026-11-14', 'Confirmed');
  SELECT extract(epoch FROM clock_timestamp()) || '|Maya|UPDATE ... WHERE version = ' || :version || ' matched 1 row; INSERT R101';
  COMMIT;
\else
  SELECT extract(epoch FROM clock_timestamp()) || '|Maya|UPDATE ... WHERE version = ' || :version || ' matched 0 rows, so somebody else booked first';
  ROLLBACK;
  SELECT extract(epoch FROM clock_timestamp()) || '|Maya|ROLLBACK, then try again';
  -- Try again from the start. This time the overlap check tells the truth.
  BEGIN;
  SELECT version FROM room_booking_guard WHERE room = 'R7' \gset
  SELECT extract(epoch FROM clock_timestamp()) || '|Maya|reads version = ' || :version;
  SELECT count(*) AS overlaps FROM reservations
  WHERE room = 'R7' AND status = 'Confirmed'
    AND check_in < '2026-11-14' AND '2026-11-12' < check_out \gset
  SELECT extract(epoch FROM clock_timestamp()) || '|Maya|overlap check sees ' || :overlaps;
  SELECT (:overlaps > 0) AS taken \gset
  \if :taken
    SELECT extract(epoch FROM clock_timestamp()) || '|Maya|refuses: Unavailable';
  \endif
  COMMIT;
\endif
