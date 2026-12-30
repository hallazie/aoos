extends RefCounted
## 汇总成员感知到的敌情和求援信息，为小队本轮决策提供共享信息并分配目标。

# One snapshot per squad decision. Contacts come exclusively from member
# observations. Never sample the enemy roster or the global region counts here.
var contacts := {}
var wounded := []
var center := Vector3.ZERO
var spread := 0.0
var nearby_threats := 0
var supported := false
var request := ""
var request_region := -1
var request_point := Vector3.INF
var needs_medic := false

func request_help(detail: String, point: Vector3, board, medical := false):
    request = detail
    request_point = point
    request_region = board.at(point)
    needs_medic = medical

func observe(alive: Array):
    center = Vector3.ZERO
    spread = 0.0
    supported = false
    nearby_threats = 0
    wounded.clear()
    contacts.clear()
    request = ""
    request_region = -1
    request_point = Vector3.INF
    needs_medic = false
    for u in alive:
        center += u.position
        if u.health < u.max_health: wounded.append(u)
        supported = supported or u.supported
        for enemy in u.sensor.visible:
            if not is_instance_valid(enemy) or enemy.dead: continue
            contacts[enemy] = contacts.get(enemy, 0) + 1
    if alive.is_empty(): return
    center /= alive.size()
    for u in alive:
        spread = maxf(spread, center.distance_to(u.position))
    for enemy in contacts:
        if alive.any(func(u): return u.position.distance_to(enemy.position) <= u.attack_range):
            nearby_threats += 1

# Prefer a wounded, confirmed contact. Spread fire once enough shooters
# have been assigned. Each member still needs a clear shot of its own.
func assign_targets(alive: Array) -> Dictionary:
    var allocated := {}
    var targets := {}
    for u in alive:
        var best := INF
        for enemy in contacts:
            if enemy not in u.sensor.visible: continue
            var distance: float = u.position.distance_to(enemy.position)
            if distance > u.attack_range: continue
            var assigned: int = allocated.get(enemy, 0)
            var score: float = distance + float(enemy.health)/enemy.max_health * 3.0 - contacts[enemy]
            if assigned * u.damage >= enemy.health: score += 100
            if score < best:
                targets[u] = enemy
                best = score
        if targets.has(u):
            var target = targets[u]
            allocated[target] = allocated.get(target, 0) + 1
    return targets
