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

- [x] v0.1: logic, tests, gameplay skeleton, menu/game-over, persistence
- [x] Phase 1 (v0.2): juice (particles, ripple, shake, glow, gradient), generated sounds, sound/haptics toggles
- [x] Zones (v0.3): 6 zones at 0/10/30/60/100/200 (Neon, Glass, Circuit, Cosmic, Gold, Prism) with own block styles and backgrounds; unlock moment (slow-mo, punch, confetti, banner, fanfare); new-best confetti; progress line; combo fire; SO CLOSE; speed lines; zone collection saved
- [ ] Phase 2: extra themes + settings screen
- [ ] Phase 3: daily challenge, share
- [ ] Phase 4: AdMob + UMP consent + frequency cap (hook: `_onRunEnd` in `main.dart`)
- [ ] Phase 5: signing, AAB, privacy policy, store listing, Data Safety form
- [ ] Phase 6: closed test (12+ testers, 14 days), production

Audience: 13+ (not child-directed). Sounds are generated (assets/audio), no third-party audio.

## Release checklist (security)

- Keystore outside repo; `key.properties` git-ignored
- R8 + `shrinkResources true` in `android/app/build.gradle`
- Only `INTERNET` permission (add with ads)
- Test ad unit IDs in dev; never click own live ads
- Privacy policy URL + accurate Data Safety form + UMP consent
- Target audience 13+, not child-directed
