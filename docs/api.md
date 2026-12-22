# API contract

Spring Boot backend, REST under `/api`.

## Conventions

- JSON is **camelCase**. Query parameters are mixed (`operator_id`, `incident_id`, `minSeverity`): copy them from the backend.
- Errors: `{"error": {"code": "...", "message": "..."}}`. Validation is 400 `VALIDATION_ERROR`; conflicts are 409 (`EMAIL_EXISTS`, `OPERATOR_BUSY`, `STATE_CONFLICT`); bad login is 401 `INVALID_CREDENTIALS`.
- Paged lists: `{items, page, limit, total}`, `page` starts at 1.
- Timestamps are UTC. Assignment and arrival times can be null.
- `GET /api/assignments/active` returns 204 with no body when the operator is idle. Return null.

## Auth and roles

- Access token only, no refresh token; expires after 24 hours by default.
- `POST /api/auth/login` and `/register` return `{token, user}`. `GET /api/auth/me` returns the user. `POST /api/auth/logout` revokes the token and sets an available operator off duty.
- Roles: `citizen`, `operator`, `admin`. Admins cannot self-register.

## Endpoints

| Role | Endpoints |
|---|---|
| Citizen | `POST /api/incidents` (`lat`, `lng`, `severity` 1-5, `description` up to 500 characters and non-blank), `GET /api/incidents/mine` |
| Operator | `GET /api/operators/me`, `PATCH /api/operators/me/status` (`available`, `off_duty`), `PATCH /api/operators/me/location`, `GET /api/assignments/active`, `GET /api/assignments/mine`, `PATCH /api/assignments/{id}/arrive`, `PATCH /api/assignments/{id}/resolve` |
| Any signed in | `GET /api/incidents/{id}` (server checks access) |

Admin endpoints exist too; check the backend before using them.

### Operators

`GET /api/operators/me`, `PATCH /api/operators/me/status` and
`PATCH /api/operators/me/location` are operator-only.

- `GET /api/operators/me` returns the operator:

```json
{
  "userId": 7,
  "name": "Sam Operator",
  "email": "sam@example.com",
  "status": "available",
  "lat": 24.713552,
  "lng": 46.675297,
  "updatedAt": null,
  "activeAssignmentId": null,
  "activeIncidentId": null
}
```

- Status values: `off_duty`, `available`, `on_mission`. `lat`/`lng` are null
  until the first location update; `activeAssignmentId`/`activeIncidentId`
  are set only while on a mission. `updatedAt` may be null.
- `PATCH /api/operators/me/status` takes `{"status": "available" | "off_duty"}`
  and returns the updated operator. It returns 409 `OPERATOR_BUSY` while the
  operator has an active assignment.
- `PATCH /api/operators/me/location` takes `{"lat": ..., "lng": ...}` and
  returns 204 with no body.

### Incidents

`POST /api/incidents` returns `201` with the stored incident:

```json
{
  "id": 12,
  "citizenId": 3,
  "lat": 24.713552,
  "lng": 46.675297,
  "severity": 4,
  "description": "Car crash at the intersection",
  "status": "pending",
  "effectivePriority": 10.5,
  "createdAt": "2026-12-21T10:15:30.123Z",
  "assignedAt": null,
  "arrivedAt": null,
  "resolvedAt": null,
  "assignment": null
}
```

- Status values: `pending`, `assigned`, `arrived`, `resolved`.
- `lat` and `lng` are stored as `DECIMAL(9,6)`, so coordinates are rounded to six decimal places.
- `assignment` is null until an operator is assigned; otherwise it carries the assignment summary: `{assignmentId, operatorId, operatorName, status, assignedAt, arrivedAt, resolvedAt}`. Assignment `status` is one of `assigned`, `arrived`, `resolved`; its timestamps mirror the incident-level `assignedAt`/`arrivedAt`/`resolvedAt`.
- `GET /api/incidents/mine?status=&page=&limit=` returns `{items, page, limit, total}`, newest first (`reported_at DESC, incident_id DESC`). `limit` is capped at 100.

### Assignments

`GET /api/assignments/active` returns the operator's active assignment, or 204 with no body when idle. `GET /api/assignments/mine` returns a paged list. Both use this shape:

```json
{
  "id": 5,
  "incidentId": 12,
  "operatorId": 7,
  "operatorName": "Sam Operator",
  "status": "assigned",
  "assignedAt": "2026-12-21T10:16:00Z",
  "arrivedAt": null,
  "resolvedAt": null,
  "incident": {
    "id": 12,
    "citizenId": 3,
    "lat": 24.713552,
    "lng": 46.675297,
    "severity": 4,
    "description": "Car crash at the intersection",
    "status": "assigned",
    "createdAt": "2026-12-21T10:15:30.123Z"
  }
}
```

- Assignment `status` is one of `assigned`, `arrived`, `resolved` (derived from its timestamps). The nested `incident` is a summary: it has no `effectivePriority`, `assignedAt`/`arrivedAt`/`resolvedAt`, or nested `assignment`.
- The `assignment:created` live event on `/topic/operator.{userId}` carries this same object as its `data`, so clients can apply it directly and refetch over REST after reconnects.

## Live updates

STOMP over WebSocket at `/ws` (the mobile app uses `stomp_dart_client`).

- Send `Authorization: Bearer <token>` in the `CONNECT` headers. Avoid `?token=`, since URLs get logged.
- Events are `{event, timestamp, data}`. For `incident:status_updated`, `data` is the full incident object (same shape as `GET /api/incidents/{id}`), so clients can apply it directly and refetch over REST after reconnects.
- Operator: `/topic/operator.{userId}` (`assignment:created`). Citizen: `/topic/citizen.{userId}` or `/topic/incident.{id}` (`incident:status_updated`).
- Operators may send location to `/app/operator.location`; REST is the primary route.
- After reconnecting, resubscribe and refetch over REST, since events are not replayed. Disconnect on logout.
