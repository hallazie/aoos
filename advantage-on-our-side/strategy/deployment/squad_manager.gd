extends RefCounted
## 部署双方小队并维护存活名单，按编队为指定小队分派移动目标或停止行动。

const Squad = preload("res://strategy/deployment/squad.gd")
const Formation = preload("res://strategy/squads/formation.gd")
const Task = Squad.Order.Task
var squads := []
var units := []
var alive := [0,0]
var supplies := [0,0]

func deploy(arena, terrain, profiles: Array[Squad.Profile]):
    for side in 2:
        var index := 0
        for spec in profiles:
            for n in spec.groups:
                var squad := Squad.new(side,spec,n)
                squads.append(squad)
                var anchor: Vector2 = terrain.regions.map.DEPLOYMENT[side][index]
                index += 1
                var center := Vector3(anchor.x,0,anchor.y)
                var angle := randf_range(0,TAU)
                for k in spec.size:
                    var heading: float = angle + TAU*k/spec.size + randf_range(-.22,.22)
                    _add_member(arena,terrain,squad,_member_position(center,heading,spec.air,terrain))

func _create_member(squad: Squad):
    return squad.profile.create_unit(squad.team)

func _add_member(arena, terrain, squad: Squad, point: Vector3):
    var spec := squad.profile
    var side := squad.team
    var u = _create_member(squad)
    u.squad = squad
    u.position = point
    u.rotation.y = (PI*.5 if side else -PI*.5) + randf_range(-.85,.85)
    u.facing = arena.global_basis * -u.basis.z
    arena.add_child(u)
    if u.has_method("preview_idle"): u.preview_idle()
    units.append(u)
    squad.members.append(u)
    alive[side] += 1
    u.configure_battle(units,null if spec.air else terrain,spec.speed,spec.interval)
    u.died.connect(_remove.bind(u))

# 优先在成员各自的扇区内散开，遇到掩体或其他小队时在同一区域重新选点。
func _member_position(center: Vector3, heading: float, air: bool, terrain) -> Vector3:
    var zone: int = terrain.regions.at(center)
    var spacing := 3.6 if air else 1.0
    for attempt in 64:
        var radius := 2.1 if air else randf_range(1.05,1.8)
        if attempt >= 8: radius += (attempt-8)*.08
        var p := center + Vector3.RIGHT.rotated(Vector3.UP,heading+attempt*2.4)*radius
        if terrain.regions.at(p) != zone or not terrain.clear(p): continue
        if units.any(func(u): return (u.elevation > 0) == air and u.position.distance_to(p) < spacing): continue
        return p
    push_error("集结点附近没有可用的部署位置 %s" % center)
    return center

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
