# P07 – HTTP API and PostgreSQL

The P06 modular monolith gets an address and a database. A FastAPI web app on http://localhost:5080 offers three endpoints, and reservations are rows in PostgreSQL, so they survive a restart.

| Path | Contents |
|---|---|
| [hotel-booking/docs/capacity.md](hotel-booking/docs/capacity.md) | **NEW** capacity estimate: 5 assumptions, 5 results, what to measure in P08 |
| [hotel-booking/docker-compose.yml](hotel-booking/docker-compose.yml), [db/init.sql](hotel-booking/db/init.sql) | **NEW** PostgreSQL 18 in Docker; `rooms` and `reservations` tables (one per module) |
| [hotel-booking/docs/openapi.yaml](hotel-booking/docs/openapi.yaml) | **NEW** API contract: 3 operations, 5 error titles (problem details) |
| [hotel-booking/hotel_booking/api.py](hotel-booking/hotel_booking/api.py) | **NEW** `GET /rooms/availability`, `POST /reservations`, `DELETE /reservations/{id}`, `GET /openapi.yaml`, outside the four modules |
| [hotel-booking/hotel_booking/rooms/internal.py](hotel-booking/hotel_booking/rooms/internal.py), [reservations/internal.py](hotel-booking/hotel_booking/reservations/internal.py) | **CHANGED** + `PostgresRoomCatalog`, `PostgresReservationStore` (SQLAlchemy, unit of work) |
| [hotel-booking/main.py](hotel-booking/main.py) | **CHANGED** no argument starts the API on PostgreSQL; `--demo` and `--race` work as before |
| [hotel-booking/test_api.py](hotel-booking/test_api.py) | **NEW** 4 API tests (FastAPI TestClient, list store) |
| [hotel-booking/docs/api-check.md](hotel-booking/docs/api-check.md) | **NEW** seven requests ✓ and the restart check ✓ |
| [hotel-booking/evidence/](hotel-booking/evidence/) | Test, lint-imports, demo, race and real API-check output |

## Run

```text
cd hotel-booking
python -m pip install -r requirements.txt
docker compose up -d          # PostgreSQL with R7 and R8
python -m unittest -v         # 12 tests OK (8 behaviour + 4 API)
lint-imports                  # Contracts: 3 kept, 0 broken.
python main.py                # API on http://localhost:5080
python main.py --demo         # the nine P06 lines
python main.py --race         # still double-books (P09 fixes it)
```
