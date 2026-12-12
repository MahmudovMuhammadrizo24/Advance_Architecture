-- P09 Step 6, terminal B (Omar): reads the same version, and claims it first.
\set QUIET on
\pset tuples_only on
\pset format unaligned
BEGIN;
SELECT extract(epoch FROM clock_timestamp()) || '|Omar|BEGIN';
SELECT version FROM room_booking_guard WHERE room = 'R7' \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Omar|reads version = ' || :version || '   (the same version; Omar did not wait either)';
SELECT count(*) AS overlaps FROM reservations
WHERE room = 'R7' AND status = 'Confirmed'
  AND check_in < '2026-11-14' AND '2026-11-12' < check_out \gset
SELECT extract(epoch FROM clock_timestamp()) || '|Omar|overlap check sees ' || :overlaps;
WITH claim AS (
  UPDATE room_booking_guard SET version = version + 1
  WHERE room = 'R7' AND version = :version
  RETURNING 1
) SELECT count(*) AS claimed FROM claim \gset
\if :claimed
  SELECT extract(epoch FROM clock_timestamp()) || '|Omar|UPDATE ... WHERE version = ' || :version || ' matched 1 row, so Omar owns the claim';
  INSERT INTO reservations (id, guest_name, guest_email, room, check_in, check_out, status)
  VALUES ('R102', 'Omar', 'omar@example.com', 'R7', '2026-11-12', '2026-11-14', 'Confirmed');
  SELECT extract(epoch FROM clock_timestamp()) || '|Omar|INSERT R102';
  COMMIT;
  SELECT extract(epoch FROM clock_timestamp()) || '|Omar|COMMIT';
\else
  SELECT extract(epoch FROM clock_timestamp()) || '|Omar|UPDATE matched 0 rows';
  ROLLBACK;
\endif
