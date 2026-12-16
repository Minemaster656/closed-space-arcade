class_name CardCategory
extends RefCounted

## Категории карточек забега. Категория хранится в CardDef строкой,
## поэтому наружу отдаём StringName через этот каталог, а не пишем
## литералы в игровой логике.
##
## Чтобы добавить категорию:
## 1. добавить константу в ALL;
## 2. добавить цвет в _COLORS;
## 3. добавить ключ локализации в _TITLE_KEYS;
## 4. добавить значение в @export_enum у CardDef.category.

enum Type {
	ATTACK,
	DEFENSE,
	UTILITY,
	RISK,
	OTHER,
}

const ATTACK: StringName = &"attack"
const DEFENSE: StringName = &"defense"
const UTILITY: StringName = &"utility"
const RISK: StringName = &"risk"
const OTHER: StringName = &"other"

const ALL: Array[StringName] = [ATTACK, DEFENSE, UTILITY, RISK, OTHER]

const _COLORS: Dictionary = {
	ATTACK: Color(1.0, 0.55, 0.15),
	DEFENSE: Color(1.0, 0.85, 0.2),
	UTILITY: Color(0.35, 0.9, 0.45),
	RISK: Color(0.95, 0.25, 0.25),
	OTHER: Color(0.6, 0.62, 0.66),
}

const _TITLE_KEYS: Dictionary = {
	ATTACK: "card_category_attack",
	DEFENSE: "card_category_defense",
	UTILITY: "card_category_utility",
	RISK: "card_category_risk",
	OTHER: "card_category_other",
}


## Неизвестная категория безопасно отображается как «прочее».
static func normalize(category: StringName) -> StringName:
	return category if _COLORS.has(category) else OTHER


static func color(category: StringName) -> Color:
	return _COLORS[normalize(category)]


static func title_key(category: StringName) -> String:
	return _TITLE_KEYS[normalize(category)]
