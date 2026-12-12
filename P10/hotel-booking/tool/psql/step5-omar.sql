-- P09 Step 5, terminal B (Omar): the same booking, a moment later.
\set QUIET on
\pset tuples_only on
\pset format unaligned
BEGIN;
SELECT extract(epoch FROM clock_timestamp()) || '|Omar|BEGIN';
SELECT extract(epoch FROM clock_timestamp()) || '|Omar|SELECT ... FOR UPDATE  ... waiting ...';
-- This is where terminal B stops and waits, for as long as terminal A's transaction lasts.
SELECT version FROM room_booking_guard WHERE room = 'R7' FOR UPDATE \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Omar|... the wait ends, Omar now holds the lock';
SELECT count(*) AS overlaps FROM reservations
WHERE room = 'R7' AND status = 'Confirmed'
  AND check_in < '2026-11-14' AND '2026-11-12' < check_out \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Omar|overlap check sees ' || :overlaps;
SELECT (:overlaps > 0) AS taken \gset
\if :taken
  SELECT extract(epoch FROM clock_timestamp()) || '|Omar|refuses: Unavailable';
\else
  INSERT INTO reservations (id, guest_name, guest_email, room, check_in, check_out, status)
  VALUES ('R102', 'Omar', 'omar@example.com', 'R7', '2026-11-12', '2026-11-14', 'Confirmed');
  SELECT extract(epoch FROM clock_timestamp()) || '|Omar|INSERT R102';
\endif
COMMIT;
