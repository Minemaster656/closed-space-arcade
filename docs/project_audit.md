# Отчёт по проекту `closed-space-arcade`

## 1. Временные файлы и мусор

### Явные временные/черновые артефакты в корне
- `test_fix.gd` (+ `.uid`)
- `test_hp_tmp.gd` (+ `.uid`), `test_hp_tmp.tscn`
- `test_shield_tmp.gd` (+ `.uid`), `test_shield_tmp.tscn`
- `test_roguelike.gd` (+ `.uid`), `test_roguelike.tscn`
- `test_shooter.gd` (+ `.uid`), `test_shooter.tscn`
- `test_vfx_movie.gd` (+ `.uid`), `test_vfx_movie.tscn`

Это ad-hoc сцены/скрипты для ручной проверки. Они не относятся к продуктовой структуре и засоряют корень. Рекомендуется перенести в `tests/manual/` или удалить, если проверки уже не нужны.

### Игнорируемые/генерируемые файлы
- `.godot/` — кэш движка, корректно игнорируется.
- `assets/localization/en.en.translation`, `en.ru.translation` — сгенерированные переводы, игнорируются, но присутствуют локально.
- `.kilo/plans/*.md` — планы агента, не часть игры. Можно оставить в `.kilo/`, но стоит не коммитить как продукт.

### Мелкий мусор
- `test_fix.gd.uid`, `*.uid` у временных сцен.
- Экспортный конфиг `export_presets.cfg` содержит локальные пути/настройки — проверить, не тянет ли он секреты.
- `tools/` пустой или почти пустой — либо использовать, либо удалить.

## 2. Архитектура и точки роста

### Сильные стороны
- Чёткое разделение по папкам: `entity`, `managers`, `run`, `buffs`, `cards`, `challenges`, `resources`, `spawn`, `ui`, `vfx`.
- Данные вынесены в `Resource`-классы (`*_def.gd`, `*_type.gd`) — хорошая база для баланса и контента.
- Пулы объектов (`bullet_pool`, `asteroid_pool`, `enemy_pool` и т.д.) — правильный подход для arcade.
- Автозагрузки ограничены доменными сервисами (`GameState`, `ChallengeSystem`, `AudioSettings`, `PauseManager`, `PlatformIntegration`, `Transition`, `Music`).

### Риски перед ростом

1. **God-object `game.gd`**
   - Вероятно центральный оркестратор сцены. При росте логики (новые враги, события, режимы) станет нечитаемым.
   - Рекомендация: вынести подсистемы `WaveDirector`, `CombatResolver`, `PickupSpawner`, `RunSessionController` в отдельные компоненты/менеджеры.

2. **Глобальное состояние**
   - `GameState` как autoload — удобно, но затрудняет тестирование и может приводить к скрытым зависимостям.
   - Рекомендация: ввести явные контексты (`RunContext` уже есть) и передавать зависимости через сцену/инициализацию, а не через глобалы.

3. **Строковые группы**
   - `global_group` использует строки (`player_bullet`, `enemy`, `damageable`). Опечатки ловятся только в runtime.
   - Рекомендация: завести константы/enum для групп и использовать их в коде.

4. **Смешение UI и доменной логики**
   - UI-скрипты (`reward_overlay`, `card_view`, `meta_progression`) могут напрямую менять прогрессию.
   - Рекомендация: ввести application-слой/команды (`UnlockUpgrade`, `SelectCard`, `ClaimReward`), чтобы UI был тонким.

5. **Локализация**
   - CSV → `.translation` генерируется автоматически. Нужно зафиксировать процесс генерации в CI/документации, чтобы не было рассинхрона.

6. **Отсутствие тестов**
   - Нет unit/integration тестов. Регрессии ловятся только вручную.

7. **Архитектура спавна**
   - `spawn_util`, `spawn_structure`, `spawn_node`, `spawn_pool*` — много похожих сущностей. Нужна единая модель: `SpawnRule` (условие) + `SpawnAction` (что создать) + `SpawnContext`.

## 3. План юнит-тестов

Рекомендуемый фреймворк: **GUT (Godot Unit Test)**. Запуск: headless `godot --headless --script addons/gut/gut_cmdln.gd`.

### Приоритет 1 — чистая логика (без сцены)
- `run/stat_sheet.gd` — расчёт статов, модификаторы.
- `run/run_progression.gd` — XP, уровни, кривая.
- `run/card_pool.gd` — выбор карт, дедупликация, веса.
- `combat/shot_spec.gd`, `shot_context.gd` — параметры выстрела.
- `buffs/buff_instance.gd` — тики, стаки, истечение.
- `spawn/spawn_util.gd` — расчёты позиций/весов.
- `resources/stat_modifier.gd` — применение модификаторов.

### Приоритет 2 — доменные системы
- `buffs/buff_system.gd` — добавление/снятие/обновление буффов.
- `challenges/challenge_system.gd` и handlers (`low_hp`, `low_damage`, `more_enemies`).
- `managers/bullet_pool.gd`, `asteroid_pool.gd`, `enemy_pool.gd` — выдача/возврат, лимиты.
- `managers/asteroid_spawner.gd`, `comet_spawner.gd` — spawn-логика в изолированном контексте.

### Приоритет 3 — интеграция
- `entity/bullet.gd`, `enemy_bullet.gd` — коллизии/урон через тестовые сцены.
- `entity/shooter_enemy.gd` — поведение стрельбы.
- `entity/nebula.gd` — замедление/эффекты.

### Как пилить тесты по модулям

1. **Выделить чистые функции**
   - Перенести расчёты из `_process`/`_physics_process` в методы, принимающие параметры.
   - Избегать прямого обращения к `get_tree()`, `Engine`, autoload-ам внутри тестируемой логики.

2. **Внедрить зависимости**
   - Вместо `GameState.x` передавать `RunContext`/`StatSheet` как аргумент.
   - Для пулов — тестировать через фейковые сцены или моки.

3. **Структура тестов**
   - `tests/unit/` — чистая логика.
   - `tests/integration/` — сцены/пулы.
   - `tests/fixtures/` — ресурсы/префабы для тестов.

4. **CI**
   - Запускать `godot --headless --script addons/gut/gut_cmdln.gd -gexit` в GitHub Actions.
   - Добавить проверку, что нет неиспользуемых `.uid` и дублей префабов.

### Распределение по «кому» (условные владельцы)
- **Core gameplay (пули, враги, астероиды)** — тесты пулов и коллизий.
- **Progression (run, cards, upgrades)** — тесты расчётов и выбора.
- **Buffs** — тесты тиков и стаков.
- **Challenges** — тесты условий и прогресса.
- **UI** — smoke-тесты сцен (открытие/закрытие оверлеев), без глубокой логики.
- **Platform (Yandex)** — моки `Bridge`, проверка вызовов рекламы/лидербордов.

## 4. Рекомендованные ближайшие шаги
1. Удалить/перенести `test_*` из корня.
2. Ввести константы для строковых групп.
3. Вынести god-object логику из `game.gd`.
4. Подключить GUT и написать первые тесты для `stat_sheet`, `run_progression`, `card_pool`.
5. Добавить CI с headless-тестами и проверкой линтинга (gdlint, если применимо).
