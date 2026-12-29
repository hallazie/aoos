extends RefCounted

const Squad = preload("res://strategy/deployment/squad.gd")
const Formation = preload("res://strategy/squads/formation.gd")
const Task = Squad.Order.Task
var squads := []
var units := []
var alive := [0,0]
var supplies := [0,0]

func deploy(arena, terrain, profiles: Callable, spawn: Callable):
    for side in 2:
        var index := 0
        for spec in profiles.call(side):
            for n in spec.groups:
                var squad := Squad.new(side,spec,n)
                squads.append(squad)
                for k in spec.size:
                    var u = spec.factory.call(side)
                    u.position = spawn.call(side,index)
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
    squad.brain.reset()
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
    var assist := Vector3.INF
    if order.task == Task.SUPPORT:
        # Acknowledging a request requires an explicit support order in its
        # region. Never retask a squad or pursue a requester across a border.
        for other in squads:
            if other == squad or other.team != squad.team: continue
            if other.order.status != Squad.Order.Status.EXECUTING: continue
            var info = other.brain.memory
            if info.request_region != order.region: continue
            if info.needs_medic and squad.profile.skill != "medic": continue
            assist = info.request_point
            if info.needs_medic: break
    var slots := Formation.plan(squad, board, terrain, occupied, assist)
    if slots.is_empty():
        stop(squad)
        return false
    for u in slots:
        u.detection_multiplier = squad.profile.vision * (1.4 if order.task == Task.RECON else 1.0)
        u.move_to(slots[u], false)
    squad.brain.begin(squad)
    return true
