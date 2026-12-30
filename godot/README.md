# ASCII 3D Survivor (Godot 4.8, GDScript)

A 3D action roguelike whose whole world is rebuilt from coloured ASCII glyphs.

## Run
Open this folder in Godot 4.8 and press F5.

Desktop: WASD/arrows move · left or right drag, or Q/E, rotate · wheel zoom · Esc/P pause · 1-3 pick card · R reroll.
Touch: left side floating joystick · right side drag rotates, pinch zooms · on-screen pause and zoom buttons.

## Layout
    scenes/            main, game, player
    scripts/core/      composition root and run controller
    scripts/render/    ASCII pipeline and world shaders
    scripts/models/    procedural meshes
    scripts/player/    astronaut rig, movement, camera
    scripts/enemies/   pooled enemy simulation and spawn director
    scripts/combat/    weapons and projectiles
    scripts/world/     planets, hazards, merchant
    scripts/ui/        menus, HUD, touch input
    scripts/autoload/  save data, audio
    data/              weapon, enemy and planet resources (.tres)
    tests/             headless gameplay test, balance bot, screenshot scripts

## ASCII renderer
1. The 3D world renders into a SubViewport at 2x the character grid.
2. `ascii_cells.gdshader` runs once per cell: colour, brightness to glyph density, edge direction to | / - \\.
3. `ascii_glyphs.gdshader` draws the glyphs from a bitmap atlas generated in code.

## Extending
- Weapon: add `data/weapons/<id>.tres` and the id to `WEAPON_IDS` in `core/game.gd`. A new `kind` also needs a mesh in `projectile_manager.gd`.
- Enemy: add `data/enemies/<id>.tres`, a mesh in `models/enemy_models.gd`, the id in `game.gd`, and list it in a planet roster.
- Audio: drop `res://audio/<hook>.ogg` (hooks are the keys of `SFX` in `audio_manager.gd`, plus `music_<planet>`, `ambient_<planet>`). Otherwise sounds are synthesized.
- Twitch (not implemented): a chat client only needs `director.request_spawn(enemy_id, viewer_name, elite)`. The HUD already draws `display_name` above enemies. Cooldowns and limits belong in that client.

Keep `editor/export/convert_text_resources_to_binary=false`: with conversion on, the 4.8 export
dropped the packed arrays (planet rosters, upgrade notes) from the `.tres` files.

## Tests
    godot --headless --path . --import
    godot --headless --path . -s res://tests/test_runner.gd
    godot --headless --path . -s res://tests/balance.gd

## Android
The `Android` preset builds an arm64 APK (landscape, immersive). Set the Android SDK, JDK 17 and a
keystore in Editor Settings, then:

    godot --headless --path . --export-debug Android build/android/ascii_survivor.apk

Status: the debug APK builds and its signature verifies. It has **not** been run on a phone or emulator.
Before release, check on devices: frame rate at each quality level, safe areas around notches,
multitouch, back button, audio. A Play Store release also needs your own release key and an AAB.

## Known limits
- Physics is custom circle collision and particle gravity, not Godot's physics server (cheaper with 200+ enemies).
- Enemy animation is done in the vertex shader; they have no skeletons or death poses (they burst into parts).
- The save file is local only.

Font: DejaVu Sans Mono (`fonts/LICENSE-DejaVu.txt`).
