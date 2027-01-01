extends RefCounted
## 为小队成员寻找可通行且互不重叠的编队落点。

const Order = preload("res://strategy/orders/squad_order.gd")

# Search for a whole formation before moving anyone. Orient ranks along
# the approach, with support behind the center and wider defensive spacing.
static func plan(squad, board, terrain, occupied: Array, assist: Vector3) -> Dictionary:
    var order = squad.order
    var alive: Array = squad.survivors()
    var origin: Vector3 = board.center(order.region)
    if assist.is_finite(): origin = assist
    var start := Vector3.ZERO
    for u in alive: start += u.position
    var forward := (origin - start / alive.size()).normalized()
    if forward.is_zero_approx(): forward = Vector3.RIGHT if squad.team == 0 else Vector3.LEFT
    var lateral := forward.cross(Vector3.UP)
    var spacing := 1.45
    if order.task == Order.Task.GUARD: spacing = 2.1
    if order.task == Order.Task.REGROUP: spacing = 1.0
    if squad.profile.air: spacing = 3.6
    if order.task == Order.Task.SUPPORT: origin -= forward * 2.5
    for n in 80:
        var anchor := origin + forward.rotated(Vector3.UP, n*2.4)*sqrt(n)*.93
        var slots := {}
        for i in alive.size():
            var u = alive[i]
            var row := floori(i / 3.0)
            var width := mini(3, alive.size()-row*3)
            # 每排先排中锋，再排两翼，错开纵深使双人队也有前后之分。
            var column := i%3
            var flank: float = [0.,-1.,1.][column] if width == 3 else column - (width-1)*.5
            var depth := row + .4*absf(flank) + (.25 if column == width-1 and width > 1 else 0.)
            var p := anchor + lateral*flank*spacing - forward*depth*spacing
            if board.at(p) != order.region: break
            if occupied.any(func(other): return other.distance_to(p) < .85): break
            if not squad.profile.air and (not terrain.clear(p) or terrain.route(u.position,p).is_empty()): break
            slots[u] = p
        if slots.size() == alive.size(): return slots
    if assist.is_finite():
        return plan(squad, board, terrain, occupied, Vector3.INF)
    return {}
