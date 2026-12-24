<div align="center">

# Smart Emergency Dispatch Optimization System

*An automated emergency dispatch platform powered by hand-written MySQL 8 transactions, priority aging, and real-time STOMP WebSockets — featuring a Spring Boot REST API, a Flutter mobile app for citizens and operators, a live admin web map, and distributed load-testing tools.*

![Java](https://img.shields.io/badge/Java_21-ED8B00?style=for-the-badge&logo=openjdk&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot_3.4-6DB33F?style=for-the-badge&logo=springboot&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL_8.0-4479A1?style=for-the-badge&logo=mysql&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![Python](https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white)

</div>

---

## Overview

Smart Emergency Dispatch Optimization System automates emergency unit assignment without a human dispatcher. Citizens report incidents with GPS coordinates, severity (`1–5`), and a short description. The backend assigns the **highest effective-priority unassigned incident** (`severity * 10 + minutes_waiting * 2`, preventing low-severity starvation) to the **nearest available on-duty operator** (`ST_Distance_Sphere`) inside a database transaction. Zero-double-assignment invariants are enforced directly in MySQL 8 using stored generated columns with `UNIQUE` constraints, triggers, and `FOR UPDATE SKIP LOCKED` row locking.

---

## UI

### Admin Live Map & Statistics Panel

<div align="center">
  <img src="assets/admin_map.png" alt="Admin Live Map and System Statistics Panel" width="85%">
</div>

### Mobile App (Citizen & Operator)

| Citizen — Home | Citizen — Report Incident | Citizen — My Incidents |
|----------------|---------------------------|------------------------|
| <img src="assets/mobile_citizen_home.jpeg" alt="Citizen Home Screen" width="220"> | <img src="assets/mobile_citizen_report.jpeg" alt="Citizen Report Incident Screen" width="220"> | <img src="assets/mobile_citizen_incidents.jpeg" alt="Citizen My Incidents Screen" width="220"> |

| Operator — Duty Setup | Operator — Available on Map | Operator — Resolved History |
|-----------------------|-----------------------------|-----------------------------|
| <img src="assets/mobile_operator_duty.jpeg" alt="Operator Duty Screen" width="220"> | <img src="assets/mobile_operator_available.jpeg" alt="Operator Available Map Screen" width="220"> | <img src="assets/mobile_operator_history.jpeg" alt="Operator History Screen" width="220"> |

---

## Features

- **Database-Enforced Concurrency:** Stored generated columns (`active_operator_id`, `active_incident_id`) with `UNIQUE` indexes, triggers, and `FOR UPDATE SKIP LOCKED` inside `sp_dispatch_next` guarantee zero double assignments
- **Priority Aging:** Effective priority increases over waiting time (`severity * 10 + minutes_waiting * 2`) so low-severity incidents are never starved under heavy load
- **100% Hand-Written SQL:** Normalized MySQL 8 schema, views (`v_response_time_stats`, `v_unit_utilization`, `v_incidents_per_hour`, `v_double_assignment_check`), triggers, and stored procedures with no ORM
- **Real-Time STOMP WebSockets:** Live assignment pushes to operators, status updates to citizens, and batched location/map broadcasts (`OperatorLocationBuffer`) to the admin map
- **Cross-Platform Mobile App:** Flutter app supporting Citizen reporting/tracking and Operator duty toggling, live GPS streaming, street routing, and `arrived → resolved` transitions (English & Arabic)
- **Admin Web Map:** Live OpenStreetMap dashboard displaying all incidents, units, and SQL-backed statistics
- **Load & Concurrency Verification:** Citizen & OSMnx road-network Operator simulators, 50+ thread concurrency proof (`concurrency_test.py`), and database verification scripts (`proofs/verify.py`)

---

## Architecture

| Component | Technology | Role |
|-----------|------------|------|
| **Database** | MySQL 8.0 (`backend/src/main/resources/db/`) | Normalized tables, views, triggers, `sp_dispatch_next`, spatial distance & locking |
| **Backend API & WS** | Java 21 + Spring Boot 3.4 (`backend/`) | JWT auth, REST endpoints, STOMP WebSocket broker, batched admin map updates |
| **Admin Web Map** | Vanilla JS + Leaflet (`backend/.../static/admin/`) | Live map of incidents/units and SQL-backed statistics panel |
| **Mobile App** | Flutter (`mobile/`) | Citizen incident reporting/tracking and Operator mission navigation |
| **Load Simulators** | Python + OSMnx + aiohttp (`load_test/`) | Concurrent citizen incident generator and street-routed operator simulator |
| **Proofs & Verification** | Python + Bash (`proofs/`, `concurrency_test.py`) | Bulk account setup, DB reset, and zero-double-assignment SQL verification |

---

## Load Testing Results

Evaluated across a ~2 km × 2 km area of Alexandria (`120 km/h` operator speed, `2–3 s` location updates, `0–2 s` on-scene time):

| Tier | Operators | Incidents | Window (s) | Success Rate | Avg Latency (ms) | P95 Latency (ms) | Total Resolution (s) |
|------|-----------|-----------|------------|--------------|------------------|------------------|----------------------|
| **Baseline** | 100 | 1,000 | 300 | 100% | 17.39 | 45.00 | 600.74 |
| **Stress** | 500 | 5,000 | 300 | 100% | 19.75 | 52.31 | 622.37 |
| **Spike** | 1,000 | 1,000 | 30 | 100% | 100.16 | 242.41 | 147.54 |

---

## Project Structure

```text
Smart-Emergency-Dispatch-Optimization-System/
├── backend/              # Spring Boot 3.4 REST + STOMP WebSocket API & hand-written MySQL 8 SQL
├── mobile/               # Flutter mobile app (Citizen & Operator roles)
├── load_test/            # Citizen & Operator load simulators, shared config.json, and results
├── proofs/               # DB reset, bulk account generator, and zero-double-assignment verification
├── assets/               # UI screenshots for documentation
└── concurrency_test.py   # 50+ concurrent assignment stress script
```

---

## Getting Started

### 1. Backend & Admin Web Map
```bash
cd backend
docker compose up -d
DB_URL="jdbc:mysql://localhost:3307/dispatch_db?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC" \
DB_USERNAME=dispatch_user \
DB_PASSWORD=dispatch_pass \
mvn spring-boot:run
```
- **Admin Live Map:** `http://localhost:8080/admin` (`admin@dispatch.local` / `Admin123!`)
- **Swagger UI:** `http://localhost:8080/api/docs`

### 2. Mobile App
```bash
cd mobile
cp .env.example .env
flutter pub get
flutter run --dart-define-from-file=.env
```

### 3. Load Testing
```bash
cd load_test
pip install -r requirements.txt
pip install requests

# Terminal 1: Start operator simulator
python3 operator_load.py --tier baseline

# Terminal 2: Start citizen load generator
python3 citizen_load.py --tier baseline
```
