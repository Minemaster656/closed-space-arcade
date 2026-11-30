# Челленджи: план реализации

## 1. Архитектура

- `ChallengeDef` (Resource, `res://assets/scripts/resources/challenge_def.gd`) — данные:
  `id`, `title_key`, `description_key`, `bonus_key`, `icon`, `handler_script: Script`.
- `ChallengeHandler` (Node, `res://assets/scripts/challenges/challenge_handler.gd`) — базовый
  класс с хуками `_on_start/_on_stop` и доступом к `RunContext`. Наследники подписываются на
  сигналы `GameState` и меняют события/сущности, не touching код забега.
- `ChallengeSystem` (autoload, `res://assets/scripts/challenges/challenge_system.gd`) —
  читает `GameState.active_challenges`, на старте забега создаёт handler-ы из `def.handler_script`,
  считает модификаторы и раскладывает их по `RunContext.modifiers` / `GameState.run_metal_multiplier`.
- Модификаторы — словарь в `RunContext`:
  `hp_multiplier`, `damage_multiplier`, `enemy_spawn_multiplier`, `metal_multiplier`,
  `collect_radius_multiplier` и т.д. Системы забега читают `modifiers.get(key, 1.0)` и не знают
  о челленджах.
- Стартовые челленджи: `low_hp`, `low_damage`, `more_enemies`.

## 2. GameState

- `UPGRADE_CHALLENGES = &"challenges"`, `max_level = 1`, иконка/тексты в `en.csv`.
- `CHALLENGE_DEFS` + `CHALLENGE_ORDER` (preload `.tres`).
- `active_challenges: Array[StringName]`, сигнал `challenges_changed`.
- `toggle_challenge(id, on)`, `is_challenge_active(id)`, `get_active_challenge_count()`,
  `can_change_challenges()` (false, если `run_snapshot` не пуст).
- `run_metal_multiplier: float` (не сохраняется), учитывается в `get_metal_multiplier()`.
- Сохранение: секция `challenges` в локальном ConfigFile, ключ `active_challenges` в облаке,
  `SAVE_VERSION -> 4`, сброс в `reset_save()`.
- `deallocate_upgrade_point(&"challenges")` возвращает false при активном забеге.

## 3. Интеграция в забег

- `RunContext.modifiers` + `multiply_modifier(key, factor)` + `apply_challenge_modifiers()`
  (умножает `rocket.damage`, `rocket.max_hp`, пересчитывает `StatSheet`).
- `game.gd`: `ChallengeSystem.start_run(run_context)` в `_setup_run()`,
  `ChallengeSystem.end_run()` при смерти/выходе в магазин/`_exit_tree`.
- `AsteroidSpawner._spawn_definition`: для `EnemyType` спавнит `enemy_spawn_multiplier` копий.
- `GameState.add_metal` уже идёт через `get_metal_multiplier()` — металл-бонус работает сам.

## 4. UI мета-меню

- `ChallengesButton` рядом с `ShopButton`: без апгрейда — `shake()` + переход в магазин и
  подсветка строки `challenges` (твин-вспышка/панч); с апгрейдом — открытие страницы.
- `ChallengesPage` справа от `MainPage` (по X), скроллируемый список `ChallengeRow`.
  Магазин скрывается на время твина, чтобы не пролетать через него.
- `ChallengeRow`: иконка, `CheckButton`, заголовок, описание, бонус.
  Активные — жёлтые, неактивные — белые. Тоггл заблокирован при активном забеге.
- `RunPanel`: жёлтый фон и строка `x challenges active`, если активных больше нуля.
- Тост-уведомление «сначала уничтожьте корабль» (резиновый твин) при попытке снять очко
  с апгрейда «Челленджи» во время забега.

## 5. HUD

- `ChallengeCounter` (красный кружок с числом) закреплён сверху в `BuffHud`.

## 6. Локализация

- `meta_challenges_button`, `meta_challenges_title`, `meta_challenges_active`,
  `meta_challenges_locked_run`, `upgrade_challenges_title/desc`,
  `challenge_low_hp_*`, `challenge_low_damage_*`, `challenge_more_enemies_*`.

## 7. Проверка

- `godot --headless --import` (перегенерация `.translation`).
- Ручной прогон: покупка апгрейда, тогглы, блокировки, старт забега, HUD, сохранение.