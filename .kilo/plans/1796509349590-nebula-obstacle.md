# Plan: Nebula obstacle type

## Goal
Add a new obstacle type — **nebula**. It simply exists and drifts at the world movement speed (the same speed at which meters are added), so the player flies past it and it despawns off-screen. It deals/takes no direct damage and is not destroyed by normal means. While a player or enemy is inside it (and for a configurable linger time after leaving), it applies a debuff: **motion_slow** — slows the rocket's cursor interpolation (*0.65) via the `move_speed` stat, with a darker-blue HUD outline. Spawns in the asteroid belt on waves 2 and 3 (blue).

## Key facts from codebase
- Obstacles move via `pool.speed_multiplier` (= danger mult × world_speed, i.e. the meters-added speed) in `asteroid.gd:142`; despawn off-screen via `_is_out_of_bounds` + `despawned` signal → `AsteroidPool` parks/returns to pool.
- `AsteroidSpawner._spawn_definition` (asteroid_spawner.gd:212) dispatches `AsteroidType`/`EnemyType`/`CometType`/`PackedScene` via `SpawnUtil`; `CometType` is handled inline before `SpawnUtil`.
- Waves are 0-indexed in `asteroid_belt.tres`: `Wave0`=wave 1, `Wave1`=wave 2, `Wave2`=wave 3. Ongoing entries live in `wave.entries`; `SpawnEntry.spawn` is a `Resource` (comment at spawn_entry.gd:11 says new types are expected).
- Buffs: `BuffDef` (buff_def.gd) has `id`, `icon`, `is_debuff`, `accent_color` (HUD ring), `duration`, `reapply_mode`, `modifiers` (`StatModifier`), `handlers` (BuffHandler scenes). `BuffSystem.apply` with `reapply_mode="refresh"` resets the timer each call (buff_system.gd:37-48). `BuffHud` shows active buffs (buff_hud.gd).
- `run_context._apply_stats` (run_context.gd:223) → `rocket.set_move_speed(get_stat("move_speed"))` → `FollowFinger2D.speed_multiplier` (finger_follower.gd:112). So `StatModifier stat="move_speed" op="mul" value=0.65` directly slows cursor interpolation *0.65.
- Existing `slow` buff (slow.tres) uses `move_speed`/`world_speed` *0.85 with icon `asteroid_ice.png`; not reused because the user wants a distinct debuff (*0.65, motion_slow.png icon, darker blue, 5s linger).
- `motion_slow.png` source PNG is MISSING: only `assets/sprites/buff/motion_slow.png.import` exists; `attack_speed_down.png` is the only source in that dir. Must be created (placeholder acceptable).

## Decisions
1. **New dedicated types** mirroring the asteroid pattern: `NebulaType` resource + `NebulaPool` + `Nebula` node (`Area2D`). Do NOT reuse `Asteroid`/asteroid pool (it has HP/shield/damage/shatter, which contradicts "no damage, indestructible").
2. **Nebula visuals**: 3–5 `Sprite2D` dust children from `res://assets/sprites/asteroids/dust.png`, random rotation, scale 0.85–1.1, each modulating `base_color` (blue) with per-channel random deviation `±color_deviation` (configurable). If `colors` array is non-empty, dust picks a random color from it first, then applies deviation.
3. **Movement**: `global_position += Vector2.DOWN * speed * pool.speed_multiplier * delta` (same meters-added speed as asteroids), slight horizontal spread at spawn. Despawns off-screen via same bounds logic; parks/returns to `NebulaPool`.
4. **Buff application**: Nebula's own `Area2D` (large `CircleShape2D` = detection radius, monitoring=true) emits `area_entered`/`area_exited`. Nebula does NOT join `damageable`/`collision_damage` groups → no contact damage.
   - Player inside → `run_context.apply_buff(motion_slow_def, {source: self})`; re-applied (refreshed) every frame while inside. On exit → stop refreshing; `BuffInstance` expires after `duration` = linger seconds (5.0).
   - Enemies inside → Nebula applies a direct *0.65 drift slow tracked per-enemy for inside + linger seconds after exit (enemies lack a buff system; add a `nebula_speed_multiplier` override on `ShooterEnemy`).
5. **`motion_slow` BuffDef** (`assets/resources/buffs/motion_slow.tres`): `id="motion_slow"`, `is_debuff=true`, `duration=5.0`, `reapply_mode="refresh"`, `max_stacks=1`, `accent_color` = darker blue than slow (e.g. `Color(0.18, 0.48, 0.88, 1)`), icon = `motion_slow.png`, modifier `stat="move_speed" op="mul" value=0.65`, handler = new `nebula_slow_buff_handler` (tints rocket sprite darker blue while active, reverts on end).
6. **`NebulaType` exports**: `base_color` (blue), `colors` (Array[Color]), `color_deviation` (float), `dust_count_min/max` (3/5), `dust_scale_min/max` (0.85/1.1), `detection_radius`, `speed`, `debuff` (BuffDef), `debuff_linger_seconds` (5.0), `affects_player` (true), `affects_enemies` (true).
7. **Spawning**: add `nebula_pool` export to `AsteroidSpawner`; handle `NebulaType` in `_spawn_definition` before `SpawnUtil.spawn` (like `CometType`); add a `NebulaType` `SpawnEntry` to `Wave1.entries` and `Wave2.entries` (waves 2 & 3) in `asteroid_belt.tres`.
8. **game.tscn**: add `NebulaPool` node under `Managers`; wire `nebula_pool` on `AsteroidSpawner`.
9. **Snapshot/shop persistence**: out of scope (active nebula debuffs on the player are not captured/restored in run snapshot — same limitation as existing buffs). Documented limitation.

## Files to create
- `assets/scripts/resources/nebula_type.gd` — `NebulaType` resource (class_name NebulaType)
- `assets/scripts/managers/nebula_pool.gd` — `NebulaPool` (pool/park, spawn)
- `assets/scripts/entity/nebula.gd` — `Nebula` node (Area2D; dust clump, detection, movement, despawn, buff application/linger)
- `assets/prefabs/nebula.tscn` — Nebula scene
- `assets/resources/nebula/nebula.tres` — blue NebulaType resource
- `assets/scripts/buffs/nebula_slow_buff_handler.gd` — handler tinting rocket darker blue
- `assets/prefabs/buffs/nebula_slow_buff_handler.tscn`
- `assets/resources/buffs/motion_slow.tres` — motion_slow BuffDef
- `assets/sprites/buff/motion_slow.png` — placeholder 32×32 blue icon (source PNG missing; only .import present). Generate via python3 raw PNG/PIL if available; mark as placeholder art to be replaced.

## Files to modify
- `assets/scripts/managers/asteroid_spawner.gd` — add `nebula_pool` export + `NebulaType` branch in `_spawn_definition`
- `assets/scenes/game.tscn` — add `NebulaPool` node, wire `nebula_pool` on spawner
- `assets/resources/locations/asteroid_belt.tres` — add NebulaType ext_resource/resource + SpawnEntry in Wave1 & Wave2
- `assets/scripts/entity/shooter_enemy.gd` — add `nebula_speed_multiplier` override applied to drift (for enemy slow)

## Validation
- Open project in Godot editor; confirm no "Cannot load resource"/parse errors for new .tres/.tscn/.gd.
- Run game, reach asteroid belt waves 2–3; verify blue nebula spawns (3–5 dust sprites, random rotation/scale, blue modulate with deviation), drifts at world speed, despawns off-screen, deals no damage, is not destroyed by bullets/rocket.
- Verify entering nebula adds `motion_slow` icon to BuffHud with darker-blue ring; rocket cursor interpolation slows *0.65; icon/linger persists ~5s after leaving then fades.
- Verify enemies inside nebula are slowed and recover ~5s after exit.

## Open questions / risks
- `motion_slow.png` source PNG absent — must be created before the .tres loads cleanly.
- Enemy slow requires touching `shooter_enemy.gd`; if other enemy types are added later they won't be slowed unless they expose the same override.
- Run snapshot does not persist nebula debuffs across shop exit (pre-existing buff limitation; noted as out of scope).
