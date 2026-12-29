# JEX — Escape the Pump Room

A VR horror fan prototype inspired by Gilla's arm-only knuckle locomotion and horror chases, and Gorilla Tag's legless, hand-driven body movement. This repository currently contains **only** the first milestone: a solo pump-room escape prototype for Meta Quest / Android OpenXR.

Everything in the project is original and made from scratch in code: the long-armed legless cave ape, the eye-less "Listener" creature, the pump room geometry, materials, procedural noise textures, UI text and synthesized sound effects. No third-party art, audio or code assets are bundled. Gilla and Gorilla Tag are referenced only for broad mechanics.

## What is playable

- First-person, legless ape body with a torso/head capsule, tracked Touch controllers and long furry arms.
- Arm-push locomotion: move a hand against any solid surface (floor, wall, pipe, platform) to launch, climb or swing; release to coast under gravity and drag.
- Hand, head and torso collisions; hard landings and heavy pushes make noise.
- Three wall-mounted breakers on an escalating climb route. Throw a lever by pushing a hand through its handle volume, or pull the trigger while touching it.
- A powered lift: all three breakers open the gate. Step inside to escape.
- The Listener, an original noise-seeking cave creature. It wakes on a timer or when the first breaker is struck, walks toward recent noise, speeds up while alert, and catches you on contact.
- Capture and escape end screens with a physical restart button. In VR, press **A/X** (or **B/Y**) to restart, or reach out and pull the trigger on the button. Escape captures the result too.
- Flat development fallback when no OpenXR runtime is present: WASD, mouse look, Space to jump, E to use a nearby breaker, R/Space/Enter to restart.

Multiplayer, story chapters, lobby, skin colours, gore settings, graphics presets and the two playable monster roles are intentionally not in this milestone.

## Controls (VR)

| Action | Input |
| --- | --- |
| Push / climb / coast | Move your tracked hands while they touch a surface |
| Throw a breaker | Push a hand through the lever handle, or touch it and pull Trigger |
| Restart after capture or escape | A/X or B/Y, or touch the RESTART pad and pull Trigger |
| Let go / stop pushing | Stop moving your hands; gravity and drag take over |

Keep a clear play space. Arm-driven launches can be fast. This is a comfort-minded prototype but not a comfort-guaranteed experience.

## APK build

The GitHub Actions workflow `.github/workflows/build-apk.yml` builds the Android OpenXR APK on every push to `main` and on manual dispatch. It downloads Godot 4.8, imports the project, runs the headless rule tests, launches the real scene headlessly to catch runtime setup errors, exports the arm64-v8a Quest APK, verifies the signature and manifest with `apksigner`/`aapt2`, and uploads the APK as the **Jex-pump-room-apk** artifact.

The APK is a debug-signed development build (`com.dorz3449.jex`) intended for sideloading / Quest developer mode, not a store release.

### Build locally

Requirements: Godot 4.8, Java 17, Android SDK build-tools 36.1.0, platform android-36, and Godot's Android export templates.

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/test_rules.gd
godot --headless --path . --export-debug "Quest" build/Jex-pump-room.apk
```

### Project structure

- `scenes/main.tscn` — entry scene; builds the whole room from code.
- `scripts/main.gd` — game state, breakers, lift, noise routing, HUD, end panel, restart.
- `scripts/player.gd` — XR rig, arm-push locomotion, Gravity/drag, hand/head queries, flat fallback.
- `scripts/creature.gd` — the Listener's body, patrol/noise pursuit and capture.
- `scripts/breaker.gd`, `scripts/lift.gd` — interactive pump control and escape lift.
- `scripts/world_builder.gd` — procedural pump-room geometry, lighting, generated textures and climb route.
- `scripts/sfx.gd` — runtime-synthesized sound bank.
- `scripts/game_rules.gd`, `scripts/locomotion_math.gd` — deterministic logic covered by headless tests.
- `tests/test_rules.gd` — headless regression checks.

## Known limits of this prototype

- It has been built and statically/logically verified in CI; a physical Quest headset is required to feel the arm locomotion and confirm the OpenXR runtime hand-off on-device.
- The flat fallback is a development aid, not the intended game.
- Only one solo room and one solo creature exist in this milestone.
