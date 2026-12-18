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
| Citizen | `POST /api/incidents` (`lat`, `lng`, `severity` 1-5, `description` up to 500 characters), `GET /api/incidents/mine` |
| Operator | `GET /api/operators/me`, `PATCH /api/operators/me/status` (`available`, `off_duty`), `PATCH /api/operators/me/location`, `GET /api/assignments/active`, `GET /api/assignments/mine`, `PATCH /api/assignments/{id}/arrive`, `PATCH /api/assignments/{id}/resolve` |
| Any signed in | `GET /api/incidents/{id}` (server checks access) |

Admin endpoints exist too; check the backend before using them.

## Live updates

STOMP over WebSocket at `/ws`. Needs a STOMP package such as `stomp_dart_client` (not added yet).

- Send `Authorization: Bearer <token>` in the `CONNECT` headers. Avoid `?token=`, since URLs get logged.
- Events are `{event, timestamp, data}`.
- Operator: `/topic/operator.{userId}` (`assignment:created`). Citizen: `/topic/citizen.{userId}` or `/topic/incident.{id}` (`incident:status_updated`).
- Operators may send location to `/app/operator.location`; REST is the primary route.
- After reconnecting, resubscribe and refetch over REST, since events are not replayed. Disconnect on logout.
