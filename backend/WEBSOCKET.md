# WebSocket Protocol Reference (STOMP 1.2)

Contract for **Member 1 (Mobile App)**, **Member 2 (Admin Web Map)**, and **Member 3 (Operator Load Script)**.

## Connection & Authentication

- **Native WebSocket (STOMP):** `ws://<host>:8080/ws`
- **SockJS fallback:** `http://<host>:8080/ws-sockjs`
- **JWT Auth (required):** obtained from `POST /api/auth/login` or `POST /api/auth/register`.
  - Option A (recommended): pass `Authorization: Bearer <jwt>` in the STOMP `CONNECT` frame headers.
  - Option B: pass `?token=<jwt>` on the WebSocket handshake URL.
- Unauthenticated `CONNECT` frames and unauthorized `SUBSCRIBE` / `SEND` frames are rejected and close the session.

## Standard Event Envelope

Every server-to-client message uses the same JSON envelope:

```json
{
  "event": "<event_name>",
  "timestamp": "2026-12-19T20:15:30.120Z",
  "data": {}
}
```

---

## 1. Operator Channel (Members 1 & 3)

### Receive Assignments (pushed immediately)
- **Subscribe:** `/topic/operator.{operatorId}` (allowed for that `operator` or `admin`)
- **Event:** `assignment:created`

```json
{
  "event": "assignment:created",
  "timestamp": "2026-12-19T20:15:30.120Z",
  "data": {
    "id": 42,
    "incidentId": 108,
    "operatorId": 7,
    "operatorName": "Alpha Unit 1",
    "status": "assigned",
    "assignedAt": "2026-12-19T20:15:30.100Z",
    "arrivedAt": null,
    "resolvedAt": null,
    "incident": {
      "id": 108,
      "citizenId": 3,
      "lat": 31.204500,
      "lng": 29.921200,
      "severity": 5,
      "description": "Multi-car collision",
      "status": "assigned",
      "createdAt": "2026-12-19T20:15:28.000Z"
    }
  }
}
```

### Send Operator Location (non-blocking, zero per-message DB query)
- **Option A — STOMP Send:** `/app/operator.location` (`operator` role only)
- **Option B — REST:** `PATCH /api/operators/me/location`
- **Payload:**

```json
{
  "lat": 31.200100,
  "lng": 29.918700
}
```

Location updates are buffered in memory, coalesced per operator, batch-flushed to MySQL every 500 ms (or immediately when calling `PATCH /api/operators/me/status`), and broadcast to admins in throttled 250 ms batches.

---

## 2. Citizen / Incident Channels (Member 1)

- **Subscribe:** `/topic/citizen.{citizenId}` (that `citizen` or `admin`) or `/topic/incident.{incidentId}` (reporting `citizen`, assigned `operator`, or `admin`)
- **Event:** `incident:status_updated` (pushed immediately on `assigned`, `arrived`, `resolved`)

```json
{
  "event": "incident:status_updated",
  "timestamp": "2026-12-19T20:16:05.050Z",
  "data": {
    "id": 108,
    "citizenId": 3,
    "lat": 31.204500,
    "lng": 29.921200,
    "severity": 5,
    "description": "Multi-car collision",
    "status": "arrived",
    "effectivePriority": 50.07,
    "createdAt": "2026-12-19T20:15:28.000Z",
    "assignedAt": "2026-12-19T20:15:30.100Z",
    "arrivedAt": "2026-12-19T20:16:05.010Z",
    "resolvedAt": null,
    "assignment": {
      "assignmentId": 42,
      "operatorId": 7,
      "operatorName": "Alpha Unit 1",
      "status": "arrived",
      "assignedAt": "2026-12-19T20:15:30.100Z",
      "arrivedAt": "2026-12-19T20:16:05.010Z",
      "resolvedAt": null
    }
  }
}
```

---

## 3. Admin Live Map Channel (Member 2)

- **Subscribe:** `/topic/admin.map` (`admin` role only)
- **Event:** `map:batch` (coalesced per entity ID and flushed every 250 ms; at most 4 frames/s under any load)

```json
{
  "event": "map:batch",
  "timestamp": "2026-12-19T20:15:30.250Z",
  "data": {
    "incidents": [
      {
        "id": 108,
        "citizenId": 3,
        "lat": 31.204500,
        "lng": 29.921200,
        "severity": 5,
        "description": "Multi-car collision",
        "status": "assigned",
        "effectivePriority": 50.07,
        "createdAt": "2026-12-19T20:15:28.000Z",
        "assignedAt": "2026-12-19T20:15:30.100Z",
        "arrivedAt": null,
        "resolvedAt": null,
        "assignment": {
          "assignmentId": 42,
          "operatorId": 7,
          "operatorName": "Alpha Unit 1",
          "status": "assigned",
          "assignedAt": "2026-12-19T20:15:30.100Z",
          "arrivedAt": null,
          "resolvedAt": null
        }
      }
    ],
    "operators": [
      {
        "userId": 7,
        "name": "Alpha Unit 1",
        "email": "operator1@dispatch.local",
        "status": "on_mission",
        "lat": 31.200100,
        "lng": 29.918700,
        "updatedAt": null,
        "activeAssignmentId": 42,
        "activeIncidentId": 108
      }
    ],
    "locations": [
      {
        "userId": 7,
        "lat": 31.201500,
        "lng": 29.919400,
        "updatedAt": "2026-12-19T20:15:30.210Z"
      }
    ]
  }
}
```

- **Event:** `map:reset` (published when `POST /api/dispatch/reset` clears incidents/assignments)

```json
{
  "event": "map:reset",
  "timestamp": "2026-12-19T20:20:00.000Z",
  "data": {}
}
```

---

## REST Hooks Publishing Real-Time Events

| REST / STOMP Action | Published Real-Time Effect |
|---|---|
| `POST /api/incidents` | Queues created incident for `/topic/admin.map`; if dispatched immediately, also fires assignment events |
| `PATCH /api/operators/me/location` or `/app/operator.location` | Buffers latest coordinates (0 DB queries on hot path) and queues for `/topic/admin.map` `locations` batch |
| `PATCH /api/operators/me/status` / `POST /api/auth/logout` | Flushes operator location if buffered, updates status, queues operator for `/topic/admin.map`; if `available`, attempts dispatch |
| Dispatch (`sp_dispatch_next`) | Immediately pushes `assignment:created` to `/topic/operator.{operatorId}` and `incident:status_updated` to citizen/incident topics; queues incident & operator for `/topic/admin.map` |
| `PATCH /api/assignments/{id}/arrive` | Immediately pushes `incident:status_updated` to citizen/incident topics; queues incident for `/topic/admin.map` |
| `PATCH /api/assignments/{id}/resolve` | Immediately pushes `incident:status_updated` to citizen/incident topics; queues incident & freed operator for `/topic/admin.map`; triggers next dispatch |
| `POST /api/dispatch/reset` | Publishes `map:reset` to `/topic/admin.map` |
