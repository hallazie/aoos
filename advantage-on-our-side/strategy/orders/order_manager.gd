extends RefCounted
## 校验和替换小队命令，暂存暂停期间的改令，并跟踪执行、受阻重试和结束状态。

const Order = preload("res://strategy/orders/squad_order.gd")
const Task = Order.Task
const Status = Order.Status

var force
var board
var terrain
var history: Array[Order] = []
# Only edited squads are committed on resume, including cancelled orders.
var _dirty := {}

func _init(roster, regions, cover):
    force = roster
    board = regions
    terrain = cover

func defaults():
    for index in force.squads.size():
        var squad = force.squads[index]
        match squad.profile.skill:
            "medic": submit(squad.team, index, Task.SUPPORT, board.map.OBJECTIVE)
            "supply": submit(squad.team, index, Task.GATHER, board.map.SUPPLY[squad.team])
            "scout": submit(squad.team, index, Task.RECON, board.map.RECON[squad.team])
            _: submit(squad.team, index, Task.ASSAULT, board.map.OBJECTIVE)

func _authorized(side: int, index: int) -> bool:
    if index < 0 or index >= force.squads.size(): return false
    var squad = force.squads[index]
    return squad.team == side and not squad.survivors().is_empty()

func submit(side: int, index: int, kind: int, zone: int, stance: int = Order.Stance.STANDARD) -> bool:
    if not _authorized(side, index) or zone < 0 or zone >= board.owners.size(): return false
    var squad = force.squads[index]
    if stance < 0 or stance >= Order.STANCES.size(): return false
    if not squad.allows(kind): return false
    var previous: Order = squad.order
    if previous and previous.active():
        if previous.status != Status.BLOCKED and previous.task == kind and previous.region == zone and previous.stance == stance: return true
        previous.finish(Status.CANCELLED, "被新命令替换")
    var order := Order.new(history.size()+1, side, index, kind, zone, stance)
    history.append(order)
    squad.order = order
    _dirty[index] = true
    return true

func cancel(side: int, index: int) -> bool:
    if not _authorized(side, index): return false
    var order: Order = force.squads[index].order
    if not order.active(): return false
    order.finish(Status.CANCELLED, "撤销命令")
    _dirty[index] = true
    return true

func commit():
    for index in _dirty:
        var squad = force.squads[index]
        var order: Order = squad.order
        if not order.active():
            force.stop(squad)
        elif squad.survivors().is_empty():
            order.finish(Status.FAILED, "全队阵亡")
        else:
            _dispatch(squad)
    _dirty.clear()

func _dispatch(squad):
    squad.order.status = Status.EXECUTING
    squad.order.reason = ""
    if not force.dispatch(squad, board, terrain):
        _block(squad, "缺少可达编队位置")

func _block(squad, reason: String):
    force.stop(squad)
    squad.order.status = Status.BLOCKED
    squad.order.reason = reason + "，等待通路或改令"
    squad.order.blocked_revision = terrain.revision

func update(delta: float):
    for squad in force.squads:
        var order: Order = squad.order
        if order.status not in [Status.EXECUTING,Status.BLOCKED]: continue
        var alive = squad.survivors()
        if alive.is_empty():
            order.finish(Status.FAILED, "全队阵亡")
            squad.brain.reset()
            continue
        if order.status == Status.BLOCKED:
            if order.blocked_revision != terrain.revision: _dispatch(squad)
            continue
        if alive.any(func(u): return u.path_blocked):
            _block(squad, "路线中断")
            continue
        squad.brain.tick(squad, alive, board, terrain, delta)
        if order.task in [Task.MOVE, Task.WITHDRAW, Task.REGROUP]:
            if alive.all(func(u): return u.position.distance_to(u.destination) < .25):
                order.finish(Status.COMPLETED, "已抵达")
                force.stop(squad)
        elif order.task == Task.GATHER and board.stock[order.region] == 0:
            order.finish(Status.COMPLETED if order.collected > 0 else Status.FAILED, "物资耗尽")
            force.stop(squad)

func close():
    for squad in force.squads:
        squad.order.finish(Status.CANCELLED, "行动结束")
    _dirty.clear()
