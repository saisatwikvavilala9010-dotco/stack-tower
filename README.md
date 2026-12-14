# Stack Tower

One-tap stacker. Flutter + Flame, offline, no PII.

## Setup (once, on your machine)

```bash
cd stack_tower
flutter create --platforms=android --org com.yourname .   # adds android/, keeps lib/ pubspec.yaml
flutter pub get
flutter test            # run unit tests first
flutter run             # device/emulator
```

If `flutter pub get` complains about versions, run `flutter pub upgrade` or
`flutter pub add flame shared_preferences`.

## Layout

| Path | Role |
|---|---|
| `lib/logic/stack_logic.dart` | Pure rules: drop/trim/perfect, speed curve, streak |
| `lib/logic/sanitize.dart` | Validation for stored values |
| `lib/data/prefs_store.dart` | Best/streak/theme persistence (sanitized) |
| `lib/game/stack_game.dart` | Flame game: input, movement, rendering |
| `lib/main.dart` | App shell + overlays (HUD, menu, game over) |
| `test/stack_logic_test.dart` | Unit tests |

## Status

- [x] Phase 1-3: logic, tests, gameplay skeleton, menu/game-over, persistence
- [ ] Phase 4: AdMob + UMP consent + frequency cap (hook: `_onRunEnd` in `main.dart`)
- [ ] Phase 5: juice (particles, shake, sound), icon, store listing
- [ ] Phase 6: signed AAB, Data Safety form, closed test

## Release checklist (security)

- Keystore outside repo; `key.properties` git-ignored
- R8 + `shrinkResources true` in `android/app/build.gradle`
- Only `INTERNET` permission (add with ads)
- Test ad unit IDs in dev; never click own live ads
- Privacy policy URL + accurate Data Safety form + UMP consent
- Target audience 13+, not child-directed
