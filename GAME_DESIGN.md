# Game Design — GTA Kashmir: Sopore

## Product direction
A compact Android-first open-world adventure set in a stylized, recognizable Sopore district. The goal is a dense, connected playable area rather than a huge empty map. Gameplay focuses on exploration, teamwork, driving, collection and timed arcade challenges.

## World zones
1. **Sopore town centre:** market lanes, shopfronts, tea-stall-style counters, street furniture and festival square.
2. **Jhelum riverfront:** promenade, lamps, benches, bridge and riverside road.
3. **Apple mandi:** market stalls, crates and delivery routes.
4. **Orchard outskirts:** rows of trees, apples, outer roads and viewpoint routes.

## Playable cast
Four same-age friends: two brothers and two close friends. All four can be selected. The prototype uses four imported rigged friend models with idle/walk/run clip selection. Eight town pedestrians use four varied rigged models and patrol animations. The models are stylized generic assets rather than Kashmir-specific character designs.

## Seven-mission campaign
1. **Back in Sopore** — reunite at the Jhelum riverfront.
2. **Mandi Mayhem** — recover five misplaced apple shipments.
3. **Four Routes, One Plan** — visit four town checkpoints.
4. **The Midnight Delivery** — collect a parcel at the apple mandi and deliver it to the market square under a 90-second deadline.
5. **Signal by the River** — locate three clues along the promenade.
6. **Orchard Switchback** — pass three orchard route gates.
7. **The Sopore Showdown** — collect three festival ribbons and finish the team challenge.

Completing a mission awards 100 points. Mission progress, collected objective counts, timer, active friend, player/car positions and audio setting are saved locally. Players can pause, inspect the current objective, save manually, toggle sound or confirm a campaign restart.

## Controls
- Touch directional buttons to move.
- Drag the right side of the screen to rotate the camera.
- RUN sprints.
- SWITCH changes the active friend.
- DRIVE enters/exits the nearby red hatchback.
- Pause opens save, map/objectives, sound and restart options.

## Current implementation vs production target
The current build is a functional stylized prototype: primitive-mesh town, imported low-poly buildings/bridge/vehicles, four rigged playable characters, varied rigged town pedestrians and a mixed imported/procedural tree line, basic player movement, animated pickups and vehicle wheels, animated pedestrian patrols, moving traffic with physics collision bodies, a seven-mission campaign, a timed parcel pickup-and-delivery mission, HUD and local persistence. It is not yet a polished GTA-scale game. High-detail authored environment/character/vehicle art, professional animation, robust collision and navigation, richer NPC interaction, full narrative/cutscenes, professional music/ambience, performance profiling, release signing and physical-device testing remain.

## Android constraints
Use Godot 4.3 with the GL Compatibility renderer and landscape layout. Keep the eventual install download under 300 MB if practical. The debug artifact size is not the installed APK size; measure a release export on target phones before claiming the size target.
