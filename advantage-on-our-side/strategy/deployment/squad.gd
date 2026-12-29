extends RefCounted

const Order = preload("res://strategy/orders/squad_order.gd")
var brain := preload("res://strategy/squads/squad_brain.gd").new()
var title: String
var team: int
var profile: Dictionary
var members := []
var order: Order
var kits := 3
var cooldown := 0.0
var collected_hour := -1

func _init(side, spec, index):
    profile = spec
    team = side
    title = spec.title + str(index+1)

func survivors() -> Array:
    return members.filter(func(u): return not u.dead)

func allows(kind: int) -> bool:
    return kind >= 0 and kind < Order.TASKS.size() and not (profile.air and kind == Order.Task.GATHER)
