# Capacity estimate: hotel booking app

These are estimates from assumptions, not measurements. P08 measures the real app.

## Assumptions
| Assumption | Value | Reason |
|---|---|---|
| Visitors per day | 1,440 | the booking page today: about one visitor a minute |
| Searches per visitor | 20 | guests try several dates |
| Bookings per day | 20 | 40 rooms, most stays are two nights |
| Peak factor | 10 | Friday evenings and holiday sales |
| Queries per search | 40 | `findFreeRooms` asks once per room |

## Results
| Number | Calculation | Result |
|---|---|---|
| Searches, average | 28,800 ÷ 86,400 s | 0.33 per second |
| Searches, peak | 0.33 × 10 | 3.33 per second = 200 a minute (S1) |
| Database queries, peak | 3.33 × 40 rooms | 133 per second |
| Storage | 20 × 365 × 600 bytes | 4.38 MB a year |
| Bandwidth, peak | 3.33 × 2 KB and 0.17 × 2 MB | search 6.67 KB/s, photos 333 KB/s |

## To measure later
- p95 of 1,000 searches for 12–14 Nov, target ≤ 1 s (S1): P08.
- Database queries per search (GET /stats): P08.

## How the results were calculated
`dart run tool/capacity.dart` prints every result from the five assumptions (plus row size, answer size and photo size). Output: [../evidence/capacity-output.txt](../evidence/capacity-output.txt).

## Measured in P08
- 1,000 searches for 12–14 Nov without a cache: p95 23.9 ms (target ≤ 1 s, met), 2,000 database queries: 2 per search, one per room, as estimated.
- With the Redis cache: p95 4.6 ms and 2 database queries for all 1,000 searches. See docs/cache-experiment.md.
