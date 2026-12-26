# GTA Kashmir — Sopore

An Android-first, compact 3D open-world adventure set in a stylized interpretation of Sopore, Kashmir.

## Verified build status
The GitHub Actions Android debug pipeline validates/imports the Godot 4.3 project, runs a headless gameplay smoke test, exports a debug APK and uploads it as an artifact. CI success is not a substitute for physical-device testing.

## Implemented prototype gameplay
- Four switchable friends with distinct jacket colors and basic procedural limb movement.
- Bounded pedestrian patrol routes with animated limbs and nearby conversations.
- Rotating/bobbing mission pickups, animated vehicle wheels and a live speed readout.
- Third-person camera, camera-relative walking, sprinting, touchscreen movement and camera-look gestures.
- Enter/exit and drive a player hatchback; lightweight moving traffic.
- Procedural Sopore-inspired district with market, Jhelum riverfront, bridge, orchard, festival square, shopfront signage, roof parapets, crosswalks, lane markings, river railings, buildings, stalls, street furniture and pedestrians.
- Seven connected campaign objectives: riverfront reunion, mandi collection, town checkpoints, timed delivery, river clues, orchard gates and festival challenge.
- Objective guidance, progress HUD, mission rewards/points, pause menu, map/objective summary and sound toggle.
- Local save/load for campaign position, character, vehicle, objective counters, delivery timer, points and sound setting.
- Restart campaign confirmation and local progress reset.
- Original synthesized UI chimes and a quiet looping ambient music bed.
- A contextual car horn while driving.

## Current limitations — not a finished commercial game
The world, characters and vehicles are still made from procedural primitive geometry. There are no authored high-detail character/vehicle models, professional animation rigs, full voiced story/cutscenes, rich NPC schedules, advanced traffic/pathfinding, multiplayer, or production soundtrack. Visual quality and gameplay need physical Android testing and further art/gameplay production.

## Android target
Landscape orientation, Godot 4.3 GL Compatibility renderer. The project aims to stay below a 300 MB download, but final release size, frame rate, thermal behaviour and touch usability must be measured on real devices. The current workflow creates a debug build, not a Play Store-signed release.
