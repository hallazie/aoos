extends RefCounted
## 在战场坐标系中为单位选择可达的掩护位置，管理占用和释放，确保每个位置只分配给一个单位。

var slots: Array[Dictionary] = []
var cars: Array[Transform3D] = []
var field
var regions
var assignments := {}

var navigation := preload("res://scripts/environment/ground_navigation.gd").new()
var revision: int:
    get: return navigation.revision

func setup(board,objects):
    for unit in assignments.keys(): unit.release_cover()
    assignments.clear()
    slots.clear()
    cars.clear()
    field = board
    navigation.reset(board)
    var props := []
    for obj in objects:
        if not obj is Node3D: continue
        var frame: Transform3D = board.get_parent().global_transform.affine_inverse()*obj.global_transform
        if obj.has_method("footprint"):
            if not obj.enabled: continue
            navigation.add_box(frame,obj.footprint())
            props.append([frame,obj])
        elif obj.has_method("bullet_hit"):
            cars.append(frame)
            navigation.add_box(frame,Vector2(1.33,2.42))
    navigation.rebuild_mesh(board.get_parent().get_node_or_null("Navigation"))
    var source := 0
    for pair in props:
        source += 1
        var frame: Transform3D = pair[0]
        for point in pair[1].cover_points():
            _slot(frame*point.origin,frame*point.peek,point.low,frame.basis*point.outward,source)
    for frame in cars:
        source += 1
        for side in [-1.,1.]:
            for low in [false,true]:
                var origin=(frame*Vector3(side*1.99,0,1.48 if low else -1.47)).slide(Vector3.UP)
                var peek=origin if low else (frame*Vector3(side*1.99,0,-2.59)).slide(Vector3.UP)
                _slot(origin,peek,low,frame.basis.x.normalized()*side,source)

func _slot(origin: Vector3,peek: Vector3,low: bool,outward: Vector3,source: int):
    if not clear(origin) or not clear(peek) or not walkable(origin,peek): return
    # 正值表示向角色左侧倾斜，按掩位朝向统一墙角和车头的探身方向。
    var lean := signf((peek-origin).dot(outward.cross(Vector3.UP)))
    slots.append({"source":source,"low":low,"origin":origin,"peek":peek,"user":null,"lean":lean,"outward":outward})

func clear(p: Vector3) -> bool:
    return navigation.clear(p)

func walkable(a: Vector3,b: Vector3) -> bool:
    return navigation.walkable(a,b)

func route(start: Vector3,goal: Vector3) -> Array:
    if regions and regions.region_path(regions.at(start),regions.at(goal)).is_empty(): return []
    return navigation.route(start,goal)

func release(u):
    if assignments.has(u):
        assignments[u].user=null
        assignments.erase(u)

func usable(u,slot,enemy) -> bool:
    if slot.user!=null and slot.user!=u: return false
    var toward=enemy.position-slot.origin
    if toward.dot(slot.outward)>=0: return false
    # A valid position must screen the soldier when pulled back.
    return not u.clear_shot(slot.origin+Vector3.UP*(.64 if slot.low else 1.05),enemy.get_aim_point())

func firing_slot(u,slot,enemy) -> bool:
    if not usable(u,slot,enemy): return false
    var height: float = 1.02 if slot.low and u.bounding_overwatch else u.aim_height-.03
    return slot.peek.distance_squared_to(enemy.position)<=u.attack_range*u.attack_range and u.clear_shot(slot.peek+Vector3.UP*height,enemy.get_aim_point())

func find_slot(u,enemy,attack_only := false, occupied := {}):
    if assignments.has(u): return assignments[u]
    var best=null
    var nearest=INF
    for slot in slots:
        if occupied.has(slot.source): continue
        var cost=u.position.distance_squared_to(slot.origin)
        if cost>36. or cost>=nearest: continue
        if attack_only:
            if not firing_slot(u,slot,enemy): continue
        elif not usable(u,slot,enemy): continue
        if not walkable(u.position,slot.origin): continue
        # Prefer a firing position, but a defensive position is useful even
        # when the first contact is still outside weapon range.
        if not attack_only and not u.can_attack_from(slot.peek,enemy): cost+=37.
        if cost>=nearest: continue
        best=slot
        nearest=cost
    return reserve(u,best) if best!=null else null

func reserve(u,slot: Dictionary) -> Dictionary:
    assert(slot.user==null and not assignments.has(u))
    slot.user=u
    slot.phase="approach"
    slot.wait=0.
    slot.hold_remaining=0.
    assignments[u]=slot
    return slot

func step(u,slot,dt: float,can_fire: bool,speed: float,preaim := false) -> Vector3:
    var goal: Vector3=slot.origin
    slot.wait-=dt
    if slot.phase!="approach":
        slot.hold_remaining=maxf(0.,slot.hold_remaining-dt)
    if preaim and not can_fire and slot.phase=="fire":
        slot.phase="expose"
    if not can_fire and not preaim and slot.phase in ["expose","fire"]:
        slot.phase="return"
    if slot.phase=="approach" or slot.phase=="return":
        if u.position.distance_to(goal)<.045:
            if slot.phase=="approach":
                slot.hold_remaining=randf_range(8.,10.)
            slot.phase="hide"
            slot.wait=randf_range(.53,1.05)
    elif slot.phase=="hide":
        if preaim or (can_fire and slot.wait<=0.):
            slot.phase="expose"
    elif slot.phase=="expose":
        if can_fire and u.position.distance_to(slot.peek)<.045 and u.cover_ready():
            slot.phase="fire"
            slot.wait=randf_range(.87,1.28)
    elif slot.phase=="fire" and slot.wait<=0. and not preaim:
        slot.phase="return"
    var exposed=slot.phase=="expose" or slot.phase=="fire"
    if exposed: goal=slot.peek
    u.cover_state=slot.phase
    var tilt: float = slot.lean if exposed and not slot.low else 0.
    u.take_cover(slot.low and slot.phase=="hide",tilt)
    return (goal-u.position).limit_length(speed*dt)/dt
