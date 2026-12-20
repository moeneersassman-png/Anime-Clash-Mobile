# Anime Clash Mobile — Godot remake foundation

This branch starts the Godot-based remake alongside the existing Android/WebView prototype. The original prototype and its build workflow on `main` remain unchanged.

## Current milestone
- Landscape 1280×720 2D fighting sandbox
- Original placeholder fighters Kairo and Vex
- Player movement, jump, guard, light/heavy attacks and ki burst
- Health and ki HUD, CPU opponent, touch controls and keyboard test controls

## Controls
- Keyboard: A/D move, Space jump, Shift guard, J light, K heavy, L ki burst
- Touch: on-screen movement, jump, guard, light, heavy and ki buttons

## Next
1. Validate the Godot project and Android export pipeline.
2. Replace procedural placeholder fighters with original sprite sheets and frame-based animations.
3. Add hitstun, knockback, combo routes, air recovery and proper input buffering.
4. Add tag-team/assist systems and expand to 3v3.

All characters, art, audio and effects will be original. The game is inspired by the broad mechanics and presentation of 2.5D anime fighters, not a reproduction of Dragon Ball FighterZ assets.

Android APK builds are handled by the GitHub Actions workflow in `.github/workflows/godot-android.yml`.
