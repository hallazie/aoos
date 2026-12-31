extends RefCounted
## 保存单支小队的成员、命令与决策状态，筛选幸存者并判断可执行的任务。

const Profile = preload("res://scripts/resources/squad_profile.gd")
const Order = preload("res://strategy/orders/squad_order.gd")
var brain := preload("res://strategy/squads/squad_brain.gd").new()
var title: String
var team: int
var profile: Profile
var members := []
# 名册保留阵亡者，顺位始终以最初部署次序为准。
var leader:
    get:
        for member in members:
            if is_instance_valid(member) and not member.dead: return member
        return null
var order: Order
var kits := 3
var cooldown := 0.0
var collected_hour := -1

func _init(side, spec, index):
    profile = spec
    team = side
    title = (spec.enemy_title if side == 1 and spec.enemy_title else spec.title) + str(index+1)

func survivors() -> Array:
    return members.filter(func(u): return not u.dead)

func allows(kind: int) -> bool:
    if kind == Order.Task.SWEEP: return brain.has_method("search")
    return kind >= 0 and kind < Order.TASKS.size() and not (profile.air and kind == Order.Task.GATHER)
