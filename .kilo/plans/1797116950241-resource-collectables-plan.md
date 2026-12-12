# Resource Collectables System Plan

## Goal
Split bottom "metal" HUD into three juicy counters: Metal (persistent), Graphite (run-only), Golden Spheres (persistent). Add magnetized collectable drops for graphite and golden spheres, with abstract collectable resource pool.

## Decisions
- Persistent resources: `metal`, `golden_spheres` in PlayerProgress + save.
- Run-only: `graphite` stored in RunSnapshotStore (or RunSessionService), cleared on run end/reset.
- Upgrade points purchased with golden spheres: `can_buy_upgrade_point` and `buy_upgrade_point` use `golden_spheres`.
- Abstract base `CollectableResource` (RefCounted/Resource) with `id`, `amount`, `texture`, `magnet` params; pool manager `CollectablePool` for spawning/reuse.
- Drops:
  - Graphite replaces metal drop from asteroids/enemies? Actually "графит заменяет дроп металла": metal no longer drops from small asteroids? Metal drops only from giant asteroids (0-1) and enemies (1-2 normal, 1-3 shielded). Graphite drops where metal used to (metal_shard collectible) maybe.
  - Golden spheres from large/giant asteroids and enemies.
- UI: 3 counters with icons, signals `graphite_changed`, `golden_spheres_changed`.

## Migration
- SAVE_VERSION bump 4->5.
- Add fields to PlayerProgress save data and apply.

## Tasks
1. PlayerProgress: add `golden_spheres`, signals, save/load.
2. RunSessionService/RunSnapshot: add `graphite`, reset on run end.
3. GameState: proxies + signals.
4. MetaProgressionService: buy points with golden spheres.
5. Collectable abstract + pool.
6. AsteroidType / drops: graphite/golden sphere values; spawn logic.
7. Enemy drops.
8. UI counters + scene.
9. Localization.

## Risks
- Save compatibility; migration defaults 0.
- Run snapshot clearing graphite.
- Tests update.

## Validation
- Unit tests for meta services and run progression.
- Manual gameplay.
