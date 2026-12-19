# Smart Dispatch Mobile

Mobile app for reporting and handling incidents through GPS and a smart dispatch system.

## Build configuration

Configuration is fixed per build with a gitignored `.env` file:

```sh
cp .env.example .env
flutter run --dart-define-from-file=.env
```

Keys:

| Key | Default | Purpose |
|---|---|---|
| `API_BASE_URL` | `http://localhost:8080` | Backend base URL. On a real device use the host machine's LAN IP. |
| `ORS_API_KEY` | empty | OpenRouteService key; routing is added in a later phase. |

Use the same flag when building or running tests that exercise configuration:

```sh
flutter build apk --dart-define-from-file=.env
```

## Development

```sh
flutter pub get
dart run build_runner build
flutter gen-l10n
dart format lib test
flutter analyze
flutter test
```

The UI is available in English and Arabic; the device locale selects the language.
