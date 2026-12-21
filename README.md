# My Life Garage

A lightweight Godot 4 first-person 3D prototype for Android/desktop testing.

## Current prototype
- First-person walking and mouse look
- Small village area with home, shop, garage, road and trees
- Starter drivable car
- Simple track area
- Lightweight Compatibility renderer configuration

## Controls
- WASD: move / drive
- Mouse: look around
- E: interact (reserved for interaction systems)
- F: enter or leave the nearest car
- Space: jump
- Esc: release mouse
- F5: save game / F9: load game
- Autosave every 30 seconds and after major actions

## Open
Open this folder in Godot 4.x and run the main scene.

This is an early prototype, not a finished game or Android APK. More systems, proper assets, traffic, animal systems, deeper vehicle repair and full mobile testing still need to be implemented. Save/load, basic jobs, food, sleep and weather are prototype systems and have not yet been runtime-tested.

- Three lightweight moving traffic cars on the village road (prototype traffic)
- Simple roaming cow and chickens around the village (visual prototype animals)
- Separate roadside gas station with an E interaction for refuelling; the garage is no longer used for fuel.


Android build workflow: SDK setup no longer requests the removed legacy `tools` package.
