---
name: Add Enemy
description: Add a new enemy type to Closed Space Arcade (sprite, EnemyType resource, scene/script, spawn registration in location waves). Use when creating, reskinning, or registering a new enemy.
---

# Добавление нового врага

Враг в проекте = спрайт + `EnemyType` (данные) + сцена (визуал/коллизия/скрипт
поведения) + запись в спавне локации. Поведение конкретного врага живёт в его
собственной сцене/скрипте, а не в общем `ShooterEnemy`: не добавляй поля
«под одного врага» в `enemy_type.gd` или `shooter_enemy.gd`.

## Куда что кладётся

| Что | Путь |
| --- | --- |
| Спрайт | `assets/sprites/enemies/<id>.png` (32×32, импорт `.png.import` создаётся Godot) |
| Данные типа | `assets/resources/enemies/<id>.tres` (`EnemyType`) |
| Сцена врага | `assets/prefabs/<id>_enemy.tscn` |
| Скрипт поведения | `assets/scripts/entity/<id>_enemy.gd` |
| Спавн | `assets/resources/locations/*.tres` (`WaveDef` → `SpawnEntry` / `SpawnPool`) |

Пул врагов — `Managers/EnemyPool` в `assets/scenes/game.tscn`,
`default_scene = res://assets/prefabs/shooter_enemy.tscn`. Пул создаёт экземпляры
из `EnemyType.scene` (или `default_scene`, если `scene` не задана) и требует,
чтобы корень сцены был `Area2D` и inherits `ShooterEnemy` (или его наследник —
см. ниже).

## Шаг 1. Спрайт

Положи PNG в `assets/sprites/enemies/`. Спрайты врагов — 32×32, в сцене масштаб
`Vector2(2, 2)`, радиус коллизии `CircleShape2D` = `26.0`. UID текстуры смотри в
`<id>.png.import` (`uid="uid://..."`).

## Шаг 2. Данные типа (`EnemyType`)

Создай `assets/resources/enemies/<id>.tres` по образцу
`assets/resources/enemies/shooter.tres`. Поля `EnemyType`:

- `id` (`StringName`) — стабильный идентификатор, латиницей, например `&"aimer"`.
- `display_name` — человекочитаемое имя.
- `scene` (`PackedScene`) — сцена этого врага (обязательно, если поведение/спрайт
  отличаются от shooter).
- `texture` (`Texture2D`) — необязательный оверрайд спрайта сцены.
- `shield_max_ratio`, `shield_ratio` (доли от `max_hp`), `shield_reflective`.
- `base_drift` — скорость сноса вниз (px/s, умножается на `speed_multiplier`
  пула и множители волны/локации).
- `max_hp`, `contact_damage`, `shoot_interval`, `bullet_offset`.
- `drops` (`Array[CollectableDrop]`), `xp_value`.

Подсказка по HP: у shooter `max_hp` не задан → дефолт `5.0`. «0.75 от shooter» =
`3.75`.

Дроп и XP копируй с ближайшего аналога (shooter), если не сказано иное.

## Шаг 3. Сцена и поведение

### Вариант A: только другой спрайт/статы

Можно переиспользовать `assets/prefabs/shooter_enemy.tscn` и задать
`EnemyType.texture`. Новую сцену не создавай.

### Вариант B: собственное поведение (рекомендуется для новых врагов)

1. Скопируй `assets/prefabs/shooter_enemy.tscn` в
   `assets/prefabs/<id>_enemy.tscn`:
   - замени `script` на новый скрипт;
   - замени `texture` на спрайт врага;
   - оставь `CollisionShape2D`, `HPBar`, `Shield` и группы
     `["collision_damage", "damageable", "enemy"]` (плюс свой тег, например
     `"aimer"`).
2. Создай `assets/scripts/entity/<id>_enemy.gd`, наследуясь от `ShooterEnemy`:

```gdscript
extends ShooterEnemy
class_name AimerEnemy

## Дополнительное поведение поверх общего ShooterEnemy.
@export var track_speed: float = 40.0
```

   `ShooterEnemy` уже даёт пул, HP, щит, урон, дроп, смерть, выход за экран и
   вертикальный дрейф. Наследник может:
   - переопределить `_shoot()` (базовый `_process` вызывает его динамически);
   - добавить `_physics_process(delta)` для горизонтального движения — базовый
     `_process` уже занят вертикальным дрейфом и таймером стрельбы;
   - читать унаследованные `type`, `_dead`, `_bullet_pool`, `_pool`,
     `_damage_multiplier`, `_nebula_speed_mult`.

   Обязательно проверяй `_dead` в `_physics_process`: `park()` выключает
   `_process`, но не `_physics_process`.
3. Игрок ищется по группе:

```gdscript
get_tree().get_first_node_in_group(
    GameGroups.name(GameGroups.Group.PLAYER)
) as Node2D
```

   Кэшируй ссылку и проверяй `is_instance_valid` — игрок пересоздаётся между
   забегами.
4. В `<id>.tres` укажи `scene = <id>_enemy.tscn`. `texture` не нужен, если она
   уже в сцене.

Не добавляй специфичные для одного врага поля в `EnemyType` или
`ShooterEnemy` — это ломает общий код остальных врагов. Общие для всех врагов
свойства выноси в `EnemyType`, всё остальное — в скрипт наследника.

## Шаг 4. Регистрация спавна

Спавн задаётся в `assets/resources/locations/<location>.tres`
(`LocationDef.waves: Array[WaveDef]`, волны идут по дистанции; индексы с нуля).

- Постоянный спавн всю волну → `WaveDef.entries: Array[SpawnEntry]`.
  Вес — относительная частота: «в 2 раза реже shooter» = вес вдвое меньше веса
  shooter в этой волне (например shooter 2.0 → новый враг 1.0).
- Разовый спавн в начале/конце волны → `WaveDef.start_pool` / `end_pool`
  (`SpawnPool` → `SpawnPoolEntry.chance` + `SpawnVariant`).
- Структуры (враг за астероидами и т.п.) → `SpawnNode` в
  `assets/scenes/spawn/*.tscn` (`definition` или взвешенные `variants`).

Добавляй `[ext_resource type="Resource" path="res://assets/resources/enemies/<id>.tres" id="..."]`
и `[sub_resource type="Resource" id="SE_<id>_<wave>"]` с `spawn` + `weight`,
затем допиши `SubResource(...)` в `entries` нужной `WaveDef`. ID ресурсов должны
быть уникальны в файле.

Пример: aimer добавлен в `asteroid_belt.tres` в `Wave1` (вес 1.0 при shooter
2.0) и `Wave2` (вес 1.5 при shooter 3.0); в `Wave0` его нет.

## Шаг 5. Проверка

```bash
godot --headless --editor --quit      # импорт, .uid, проверка парсинга
godot --headless --path . --quit-after 30   # загрузка проекта без ошибок скриптов
```

Быстрый smoke-тест ресурсов (временный скрипт `--script`, затем удалить):

```gdscript
extends SceneTree
func _init() -> void:
    var type = load("res://assets/resources/enemies/aimer.tres")
    var node = type.scene.instantiate()
    print(type.id, " hp=", type.max_hp, " is_aimer=", node is AimerEnemy)
    node.free()
    quit()
```

Проверь вручную в игре: враг появляется только с нужной волны, движется как
задумано, стреляет, умирает, дропает лут и корректно возвращается в пул.

## Чек-лист

- [ ] PNG 32×32 лежит в `assets/sprites/enemies/`
- [ ] `<id>.tres` создан, `id`/`display_name`/`scene`/`max_hp`/`drops`/`xp_value` заданы
- [ ] сцена (если нужна) содержит нужный скрипт, текстуру, коллизию, `HPBar`, `Shield` и группы
- [ ] поведение — в наследнике `ShooterEnemy`, общий код не тронут
- [ ] враг добавлен в `entries`/пулы нужных волн с правильными весами
- [ ] `godot --headless --editor --quit` проходит без ошибок
- [ ] smoke-тест загружает ресурс и инстанцирует сцену
