# GTA Kashmir — Sopore

An Android-first, compact 3D open-world adventure set in a stylized interpretation of Sopore.

## Current project status
This is an early playable prototype, not a finished commercial-quality open-world game. The Android debug export pipeline is working; real-device testing is still required.

## Implemented prototype systems
- Four switchable friends with basic procedural limb movement.
- Walk, sprint, camera-relative touchscreen movement and third-person camera.
- One drivable player car plus lightweight moving town traffic.
- Procedural Sopore-inspired town, market, Jhelum riverfront, bridge and apple-orchard outskirts.
- Seven campaign mission frameworks with collection/checkpoint objectives and a timed delivery.
- On-screen mission objective progress and mobile controls.
- Android debug APK export through GitHub Actions.

## Remaining production work
Custom character/vehicle/environment assets, authored animations, sound and music, richer NPC and traffic behaviour, mission scripting and polish, performance profiling, release signing, and testing on multiple real Android devices.

## Target
Android first. Keep the install download below 300 MB if practical; final size must be measured from an actual release build. Godot 4.3 / GL Compatibility is used for broad mobile compatibility.
