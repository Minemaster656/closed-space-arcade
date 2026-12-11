class_name ClaimRewardCommand
extends RefCounted

## Application-команда: применить выбранную награду к текущему забегу.

var context: RunContext
var card: CardDef


func _init(run_context: RunContext, reward_card: CardDef) -> void:
	context = run_context
	card = reward_card


func execute() -> bool:
	if context == null or card == null:
		return false
	return context.apply_card(card)
