extends RefCounted
## 保存单支小队的成员、命令与决策状态，筛选幸存者并判断可执行的任务。

const Profile = preload("res://scripts/resources/squad_profile.gd")
const Order = preload("res://strategy/orders/squad_order.gd")
var brain := preload("res://strategy/squads/squad_brain.gd").new()
var title: String
var team: int
var profile: Profile
var members := []
# 领队随健康状况交接，原始名册不变。
var leader:
    get:
        var alive := survivors()
        return alive.front() if not alive.is_empty() else null
var order: Order
var kits := 3
var cooldown := 0.0
var collected_hour := -1

func _init(side, spec, index):
    profile = spec
    team = side
    title = (spec.enemy_title if side == 1 and spec.enemy_title else spec.title) + str(index+1)

func survivors() -> Array:
    # 稳定插入，同血量比例按部署顺序排列。
    var alive := []
    for u in members:
        if not is_instance_valid(u) or u.dead: continue
        var i := alive.size()
        while i > 0 and u.health * alive[i-1].max_health > alive[i-1].health * u.max_health:
            i -= 1
        alive.insert(i,u)
    return alive

func allows(kind: int) -> bool:
    if kind == Order.Task.SWEEP: return brain.has_method("search")
    return kind >= 0 and kind < Order.TASKS.size() and not (profile.air and kind == Order.Task.GATHER)
