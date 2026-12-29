extends RefCounted

const Squad = preload("res://strategy/deployment/squad.gd")
const Task = Squad.Order.Task
var squads := []
var units := []
var alive := [0,0]
var supplies := [0,0]

func deploy(arena, terrain, profiles: Array):
    for side in 2:
        var index := 0
        for spec in profiles:
            for n in spec.groups:
                var squad := Squad.new(side,spec,n)
                squads.append(squad)
                for k in spec.size:
                    var u = spec.factory.call(side)
                    var x := 23.0 - floorf(index/10.0)*2.5
                    u.position = Vector3(x if side else -x,0,(index%10-4.5)*2.2)
                    index += 1
                    u.rotation.y = PI*.5 if side else -PI*.5
                    arena.add_child(u)
                    units.append(u)
                    squad.members.append(u)
                    alive[side] += 1
                    u.configure_battle(units,null if spec.air else terrain,spec.speed,spec.interval)
                    u.died.connect(_remove.bind(u))

func _remove(u):
    alive[u.team] -= 1
    units.erase(u)

func stop(squad):
    for u in squad.survivors():
        u.attack_target(null)
        u.detection_multiplier = squad.profile.vision

func dispatch(squad, board, terrain) -> bool:
    var order = squad.order
    var occupied := []
    for other in squads:
        if other == squad or other.team != squad.team or other.profile.air != squad.profile.air: continue
        for ally in other.survivors():
            if ally.destination.is_finite(): occupied.append(ally.destination)
    var rank := 0
    for u in squad.survivors():
        var point := Vector3.INF
        for attempt in 32:
            var radius := 1.15 * sqrt(rank + 1)
            if order.task == Task.GUARD: radius += 1.6
            if squad.profile.air: radius = 2.2 + rank*.6
            var offset := Vector3.RIGHT.rotated(Vector3.UP,rank*2.4)*radius
            rank += 1
            if squad.team == 1: offset = -offset
            if order.task == Task.SUPPORT:
                offset.x += 2.5 if squad.team else -2.5
            var candidate: Vector3 = board.rally(order.region,offset,terrain)
            if occupied.any(func(p): return p.distance_to(candidate) < .85): continue
            if not squad.profile.air and (not terrain.clear(candidate) or terrain.route(u.position,candidate).is_empty()): continue
            point = candidate
            break
        if not point.is_finite():
            stop(squad)
            return false
        occupied.append(point)
        u.detection_multiplier = squad.profile.vision * (1.4 if order.task == Task.RECON else 1.0)
        u.move_to(point, order.task not in [Task.ASSAULT, Task.MOVE, Task.WITHDRAW])
        u.disengaging = order.task == Task.WITHDRAW

    return true
