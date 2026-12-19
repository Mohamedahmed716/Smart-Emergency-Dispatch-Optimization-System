# Smart Emergency Dispatch Optimization System — Backend API

Spring Boot 3.4 REST + STOMP WebSocket backend powered by **hand-written MySQL 8 SQL** (no JPA / no Hibernate / no ORM).

---

## Architecture Highlights

- **100% Hand-Written MySQL 8 SQL (`sql/schema.sql` & `src/main/resources/db/`):**
  - Normalized tables: `users`, `operators`, `incidents`, `assignments`
  - **Zero-double-assignment invariants** enforced at the database layer using MySQL 8 stored generated columns (`active_operator_id`, `active_incident_id`) with `UNIQUE` constraints + `FOR UPDATE SKIP LOCKED` inside `sp_dispatch_next`
  - **Triggers:** `trg_assignments_before_insert`, `trg_assignments_before_update`, `trg_operators_before_update`
  - **Stored Procedure:** `sp_dispatch_next` (picks highest effective priority incident `severity * 10 + minutes_waiting * 2` and nearest available operator via `ST_Distance_Sphere`)
  - **Views:** `v_response_time_stats`, `v_unit_utilization`, `v_incident_status_counts`, `v_incidents_per_hour`, `v_double_assignment_check`
- **Clean REST + STOMP WebSocket Boundary:**
  - REST handles commands, initial snapshots, Postman testing, and load-test updates (`PATCH /api/operators/me/location`).
  - STOMP WebSockets (`/ws` and `/ws-sockjs`) push live events authenticated with the same JWT.

---

## Quick Start

### Option A: Docker Compose MySQL + Local Spring Boot
```bash
docker compose up -d
DB_URL="jdbc:mysql://localhost:3307/dispatch_db?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC" \
DB_USERNAME=dispatch_user \
DB_PASSWORD=dispatch_pass \
mvn spring-boot:run
```

### Option B: Local MySQL 8
Ensure a MySQL 8 server is running on `localhost:3306` (configured via `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` in `src/main/resources/application.yml`), then run:
```bash
mvn spring-boot:run
```
On startup, `DatabaseInitializer` creates the tables, views, triggers, and stored procedure, and `SeedRunner` seeds:
- **Admin:** `admin@dispatch.local` / `Admin123!`
- **Citizen:** `citizen1@dispatch.local` / `Pass123!`
- **Operators:** `operator1@dispatch.local` / `Pass123!`, `operator2@dispatch.local` / `Pass123!`

### Admin Live Web Map, Swagger & Health
- Admin Web Map & Statistics Panel: `http://localhost:8080/admin`
- Swagger UI: `http://localhost:8080/api/docs`
- OpenAPI JSON: `http://localhost:8080/api/docs/openapi`
- Health check: `GET http://localhost:8080/api/health`

---

## WebSocket (STOMP) Reference

Full message schemas and payload examples are documented in [`WEBSOCKET.md`](WEBSOCKET.md).

- **Connect Endpoint:** `ws://localhost:8080/ws` (or SockJS at `http://localhost:8080/ws-sockjs`)
- **Auth:** Pass `Authorization: Bearer <jwt>` in the STOMP `CONNECT` headers (or `?token=<jwt>` on handshake).
- **Subscriptions & Events:**
  - Operator (`/topic/operator.{operatorId}`): `assignment:created` (immediate)
  - Citizen (`/topic/citizen.{citizenId}` or `/topic/incident.{incidentId}`): `incident:status_updated` (immediate)
  - Admin (`/topic/admin.map`): `map:batch` (coalesced every 250 ms with `incidents`, `operators`, `locations`), `map:reset`
- **Operator Location Stream:** Send `{ "lat": 31.2001, "lng": 29.9187 }` to `/app/operator.location` (or `PATCH /api/operators/me/location`).

---

## Running Tests (Integration + 60-Thread Concurrency Proof)

Requires Docker running (uses Testcontainers `mysql:8.0`):
```bash
mvn test
```
