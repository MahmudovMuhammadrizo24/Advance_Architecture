# Runs two psql scripts at the same time (the second 0.1 s after the first) against hotel_lab,
# then prints their lines in time order, in seconds since the first line.
# Usage: bash tool/psql/merge-timeline.sh tool/psql/step5-maya.sql tool/psql/step5-omar.sql
P="${PSQL:-psql}"
OUT=$(mktemp -d)
"$P" -X -h localhost -p "${HOTEL_DB_PORT:-5432}" -U hotel -d hotel_lab -f "$1" > "$OUT/a.txt" 2>&1 &
sleep 0.1
"$P" -X -h localhost -p "${HOTEL_DB_PORT:-5432}" -U hotel -d hotel_lab -f "$2" > "$OUT/b.txt" 2>&1
wait
cat "$OUT/a.txt" "$OUT/b.txt" | grep '|' | sort -t'|' -k1,1n | awk -F'|' 'NR==1{t0=$1} {printf "%6.2fs  %-5s  %s\n", $1-t0, $2, $3}'
grep -v '|' "$OUT/a.txt" "$OUT/b.txt" | grep -v ':$' || true
rm -rf "$OUT"
