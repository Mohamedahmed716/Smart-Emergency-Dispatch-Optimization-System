# Smart Dispatch Optimization System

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
- Maps use OpenStreetMap through `flutter_map`; Google Maps is not needed. The route to the incident needs a routing source, which is not chosen yet. Ask before picking one.
- Never trust the app for assignment logic. Double assignment is prevented by the database and server, so the app only displays results and handles conflict errors (409).

## Conventions
- Single quotes for all Dart strings.
- Prefer the direct approach. For example, call `toJson()` instead of a `jsonEncode`/`jsonDecode` round trip.

## Stack
Dart 3.14+, Flutter 3.47+, Riverpod 3 with code generation, go_router, Dio, freezed, `material_ui`, geolocator, flutter_map, `mocktail` for tests.

## Commands
dart run build_runner build
flutter gen-l10n
dart format lib test
flutter analyze
flutter test

## Docs
- API contract: docs/api.md (read it for any API work)
