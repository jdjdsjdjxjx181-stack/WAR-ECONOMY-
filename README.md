# WAR ECONOMY

Android-first, top-down real-time territory strategy prototype made with Godot 4.3.

## Prototype features
- Landscape mobile UI and top-down map.
- Starting credits and timed passive income.
- Five abstract unit classes with different movement/control attributes.
- Real-time movement and touch/mouse selection.
- Three control points contested by a simple computer opponent.
- Opinion prompts that grant a small in-game credit bonus.
- Match timer, score, and result screen.

This prototype uses abstract territory-control mechanics only. It does not model weapons, attacks, damage, or real-world military tactics. Online multiplayer is not included in this first build.

## Open in Godot
1. Install Godot 4.3 stable.
2. Import `project.godot`.
3. Run the main scene.

## Android APK
Push to `main` or run **Actions → Android APK → Run workflow**. The workflow exports a debug APK and uploads it as an artifact named `WAR-ECONOMY-Android-APK`.

The debug APK is for local testing, not Play Store distribution. Release signing can be added later with encrypted GitHub Secrets; never commit a keystore or passwords.
