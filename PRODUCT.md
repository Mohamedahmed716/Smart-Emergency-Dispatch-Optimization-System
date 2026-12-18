# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

- **Citizens** report an emergency from where they are and then watch its status. In the demo they are the people creating the incidents operators respond to.
- **Operators** register, go on duty, and respond to assigned incidents. Their live assignment and movement on the map are the central thing the demo shows.
- **Admins** belong to a separate web console and are not users of this mobile app.

## Product Purpose

The mobile app is the visible proof of the Smart Emergency Dispatch Optimization System for a university database course. A citizen reports an incident with GPS location, severity (1-5) and a short description and follows its status. An operator goes on duty, receives an assignment without an accept step, sees the incident on a map with a route, marks arrival, then resolves it.

Success means the system is demonstrably working under real use: assignments arrive live, units visibly move on the map, and every state is clear on screen. Clear states and live updates matter more than extra features.

## Positioning

The app never assigns work. The backend and database choose the operator, with database-level invariants preventing double assignment; the client only displays the result and handles 409 conflicts. This is the system's defining mechanism: the mobile app proves that the server's dispatch decisions are real, live, and observable.

## Operating Context

- Evaluated through a demo video for a database systems course, using seeded accounts and a running Spring Boot/MySQL backend.
- The repository is a course project: teammates own the backend, admin web map, load tests and database design. Only the mobile app (`mobile/`) is in scope here.
- REST under `/api` handles commands and snapshots; STOMP over WebSocket at `/ws` pushes live assignment and status events. Events are not replayed, so reconnects resubscribe and refetch.
- While on duty, an operator sends their location every 2-3 seconds; this stream is what makes units move on the admin and mobile maps.
- The app is English-only today (`mobile/lib/l10n/app_en.arb`).

## Capabilities and Constraints

- **Citizen:** report an incident with `lat`, `lng`, severity 1-5 and a description up to 500 characters; see the incident's status afterwards.
- **Operator:** register/sign in, go on or off duty, send location on an interval while on duty, receive assignments live, view the incident on a map with a route, mark arrived, then mark resolved.
- Assignment is never decided client-side. Conflict errors (409, including `OPERATOR_BUSY` and `STATE_CONFLICT`) are handled as display states, not corrected locally. `GET /api/assignments/active` returning 204 means the operator is idle and maps to null.
- Authentication is an access token only (24-hour default lifetime, no refresh token). Logout revokes the token and takes an available operator off duty.
- Maps use OpenStreetMap through `flutter_map`; Google Maps is not needed. **Open decision:** the routing source for the route to the incident has not been chosen yet.
- **Open decision:** the STOMP client package (for example `stomp_dart_client`) has not been added yet.
- Existing client stack: Flutter app in `mobile/`, Dart 3.14+, Flutter 3.47+, Riverpod 3 with code generation, go_router, Dio, freezed, `material_ui`, geolocator, flutter_map, and mocktail for tests.
- No accessibility standard or specific inclusion requirement has been established yet.

## Brand Commitments

- Product name: **Smart Dispatch**, as confirmed by the user. The full course-project title is **Smart Emergency Dispatch Optimization System**.
- No visual identity, logo, or brand assets have been committed yet.

## Evidence on Hand

- `AGENTS.md` — product rules: roles, assignment authority, live-update requirements, map choice and conventions.
- `docs/api.md` — API contract: endpoints, auth, errors, paging, timestamps and STOMP event contract.
- `backend/README.md` — system design, DB invariants (zero double assignment), dispatch priority rule, seeded demo accounts, and concurrency proof.
- `mobile/README.md` and `mobile/pubspec.yaml` — current app scope and dependencies.
- No research, copy deck, product imagery, or testimonials are present; none should be invented.

## Product Principles

1. The server decides; the app only shows the decision and handles conflicts.
2. Live state is the product: assignments arrive immediately, units move visibly, and statuses are unambiguous.
3. Prove the system under real use — a working demo beats extra features.
4. Keep the mobile scope to citizens and operators; admin stays on the web.
5. Preserve the database's guarantees instead of trying to reimplement assignment logic in the client.
