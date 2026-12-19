# smart_dispatch_mobile

Flutter app for incident reporting and emergency dispatch, with citizen and operator roles. It is the mobile part of a university database course project (Smart Emergency Dispatch Optimization System, Rapid Response Dispatch). The backend, admin web map, load-test scripts and database design belong to teammates. Only work on the mobile app unless told otherwise.

Use the flutter-clean-architecture skill for any change to the app.

## Product
Citizens report emergencies and operators answer them. The server alone assigns operators: there is no human dispatcher.

- **Citizen:** reports an incident with GPS location, severity (1-5) and a short description, then sees its status.
- **Operator:** registers, goes on or off duty and sends their location every 2-3 seconds while on duty. When assigned, they are on the mission at once, with no accept step. The assignment arrives live. They see the incident on a map with a route, then mark it arrived, then resolved.
- **Admin:** web only, not part of this app.

## Requirements to keep in mind
- The app exists to show the system works under real use, so live updates and clear states matter more than extra features.
- Operators must receive assignments live, and units must visibly move on the map. A demo video will show this.
- Maps use OpenStreetMap through `flutter_map`; Google Maps is not needed. Routes come from OpenRouteService, with the key in `ORS_API_KEY`.
- Never trust the app for assignment logic. Double assignment is prevented by the database and server, so the app only displays results and handles conflict errors (409).

## Conventions
- Single quotes for all Dart strings.
- Prefer the direct approach. For example, call `toJson()` instead of a `jsonEncode`/`jsonDecode` round trip.
- The UI is available in English and Arabic. Every string goes in both ARB files.

## Stack
Dart 3.14+, Flutter 3.47+, Riverpod 3 with code generation, go_router, Dio, freezed, `material_ui`, geolocator, flutter_map, a STOMP client for live updates, `mocktail` for tests.

## Commands
dart run build_runner build
flutter gen-l10n
dart format lib test
flutter analyze
flutter test

## Configuration
Configuration comes from a gitignored `.env` file passed with `--dart-define-from-file=.env` (see `.env.example`). The default API base URL is `http://localhost:8080`. `ORS_API_KEY` is readable from the built app, so it must be a restricted free-tier key.

## Docs
- API contract: docs/api.md (read it for any API work)

## Design decisions

### Session
- `SessionState` is a sealed type, so a signed-in state always has a user. The redirect reads the role from the signed-in state.
- The Dio interceptor reports an expired session by notifying a signal provider in `core`. The session controller listens to it and ends the session. Nothing registers or clears callbacks.
- Providers holding per-user data watch the signed-in user's id, so they reset when the user changes. Never rely on a manual invalidate at sign-out alone.
- Login and register requests use `Options(extra: {'public': true})`.
- Shared account widgets, such as the sign-out button, live in the auth feature. Other features import such widgets, never the session controller.

### Real-time
- `core/realtime/` holds a `RealtimeClient` interface and its STOMP implementation. Features see only the interface, so tests use a fake.
- The interface offers `connect`, `disconnect`, a status stream, `subscribe(destination)` returning a stream of events, and `send`. An event has a name, a timestamp and a data map. Feature data sources turn the data into DTOs.
- One keep-alive provider owns the connection. It connects when the session is signed in and disconnects on sign-out or expiry. It sends the token in the `CONNECT` headers, never in the URL.
- Reconnect with exponential backoff and a cap. Events are not replayed, so after every reconnect and every app resume, resubscribe and refetch the current state over REST. Features listen for the "reconnected" signal and invalidate their data.
- Operator events arrive on `/topic/operator.{userId}` (`assignment:created`). Citizen events arrive on `/topic/citizen.{userId}` or `/topic/incident.{id}` (`incident:status_updated`).
- The operator's location is sent with `PATCH /api/operators/me/location` every 2-3 seconds, by a notifier that runs only while the operator is on duty and the app is in the foreground. It stops on off-duty, sign-out and dispose. Do not show every failed send; show a subtle "location not sending" state after several in a row.
- Move unit markers smoothly between updates instead of jumping.
