# GTA Kashmir — Sopore

An Android-first, compact 3D open-world adventure set in a stylized interpretation of Sopore, Kashmir.

## Verified build status
The GitHub Actions Android debug pipeline validates/imports the Godot 4.3 project, runs a headless gameplay smoke test, exports a debug APK and uploads it as an artifact. CI success is not a substitute for physical-device testing.

## Implemented prototype gameplay
- Four switchable playable friends using imported rigged character models with idle/walk/run animation selection.
- Eight town pedestrians using four varied rigged models, patrol movement, walking animation playback and nearby conversations.
- Imported low-poly shops, houses, market stalls, bridge, vehicles and woodland trees, combined with procedural Sopore-inspired street details.
- Third-person camera, camera-relative walking, sprinting, touchscreen movement and camera-look gestures.
- Enter/exit and drive a player hatchback; lightweight moving traffic with collision bodies.
- Connected town district with market, Jhelum riverfront, bridge, orchard, festival square, shopfront signage, roof parapets, crosswalks, lane markings, river railings and street furniture.
- Seven campaign missions: riverfront reunion, mandi collection, town checkpoints, timed mandi-to-market parcel delivery, river clues, orchard gates and festival challenge.
- Objective guidance, progress HUD, mission rewards/points, pause menu, map/objective summary and sound toggle.
- Local save/load for campaign position, character, vehicle, objective counters, delivery timer, points and sound setting.
- Original synthesized UI chimes and a quiet looping ambient music bed.
- A contextual car horn while driving.

## Automated verification
The headless smoke test checks imported character assets and animation players, eight pedestrian animation players, traffic collision bodies, imported trees, all objective pickup counts and the full seven-mission progression through the real mission handlers, including the 700-point campaign completion total and the timed parcel pickup/delivery gate.

A passing smoke test verifies code paths and asset loading in headless Godot; it does not verify visual quality, touch usability, frame rate, thermal behaviour or stability on a physical Android device.

## Current limitations — not a finished commercial game
This is still a stylized prototype, not a GTA-scale production. The town layout and many environmental details are procedural; imported characters, vehicles and buildings are generic low-poly assets, not custom Kashmir-specific art. The game still needs richer Sopore-specific environment art, more authored mission/story content and cutscenes, more advanced driving and traffic behaviour, richer NPC interactions, performance profiling, and extensive physical-device testing. The current workflow creates a debug APK, not a Play Store-signed release.

## Android target
Landscape orientation, Godot 4.3 GL Compatibility renderer. The current debug APK is approximately 26.5 MB; the eventual release size, frame rate, thermal behaviour and touch usability must still be measured on target phones. The project aims to stay below a 300 MB download if practical.
