extends Resource
class_name ChallengeDef

## Описание одного челленджа: иконка, тексты и скрипт-обработчик.
## Данные-driven: список челленджей задаётся ресурсами, логика — в handler_script.

@export_group("Identity")
@export var id: StringName = &"challenge"
@export var title_key: String = ""
@export_multiline var description_key: String = ""
@export_multiline var bonus_key: String = ""
@export var icon: Texture2D

@export_group("Logic")
## Скрипт-наследник ChallengeHandler. Создаётся ChallengeSystem на старте забега.
@export var handler_script: Script