class_name SelectCardCommand
extends RefCounted

## Application-команда: игрок выбрал карточку в модальном оверлее.
## Проверяет состояние потока наград и передаёт применение ClaimReward.

var flow: Node
var card: CardDef


func _init(run_flow: Node, selected: CardDef) -> void:
	flow = run_flow
	card = selected


func execute() -> bool:
	if flow == null or card == null:
		return false
	if not flow.can_select_card():
		return false
	var context: RunContext = flow.get_context()
	return ClaimRewardCommand.new(context, card).execute()
