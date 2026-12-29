extends RefCounted
## One reservation per position. Points are in battlefield coordinates.
var slots: Array[Dictionary] = []
var cars: Array[Transform3D] = []
var field
var regions
var assignments := {}

var navigation := preload("res://battle/battlefield/ground_navigation.gd").new()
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
    for pair in props:
        var frame: Transform3D = pair[0]
        for point in pair[1].cover_points():
            _slot(frame*point.origin,frame*point.peek,point.low,point.lean,frame.basis*point.outward)
    for frame in cars:
        for side in [-1.,1.]:
            for low in [false,true]:
                var origin=(frame*Vector3(side*1.99,0,1.48 if low else -1.47)).slide(Vector3.UP)
                var peek=origin if low else (frame*Vector3(side*1.99,0,-2.59)).slide(Vector3.UP)
                _slot(origin,peek,low,-side,frame.basis.x.normalized()*side)

func _slot(origin,peek,low,lean,outward):
    if not clear(origin) or not clear(peek) or not walkable(origin,peek): return
    slots.append({"low":low,"origin":origin,"peek":peek,"user":null,"lean":lean,"outward":outward})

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

func find_slot(u,enemy):
    if assignments.has(u): return assignments[u]
    var best=null
    var nearest=INF
    for slot in slots:
        var cost=u.position.distance_squared_to(slot.origin)
        if cost>36. or cost>=nearest or not usable(u,slot,enemy): continue
        if not walkable(u.position,slot.origin): continue
        # Prefer a firing position, but a defensive position is useful even
        # when the first contact is still outside weapon range.
        if not u.can_attack_from(slot.peek,enemy): cost+=37.
        if cost>=nearest: continue
        best=slot
        nearest=cost
    if best!=null:
        best.user=u
        best.phase="approach"
        best.wait=0.
        best.hold_remaining=0.
        assignments[u]=best
    return best

func step(u,slot,dt: float,can_fire: bool,speed: float) -> Vector3:
    var goal: Vector3=slot.origin
    slot.wait-=dt
    if slot.phase!="approach":
        slot.hold_remaining=maxf(0.,slot.hold_remaining-dt)
    if not can_fire and slot.phase in ["expose","fire"]:
        slot.phase="return"
    if slot.phase=="approach" or slot.phase=="return":
        if u.position.distance_to(goal)<.045:
            if slot.phase=="approach":
                slot.hold_remaining=randf_range(8.,10.)
            slot.phase="hide"
            slot.wait=randf_range(.53,1.05)
    elif slot.phase=="hide":
        if can_fire and slot.wait<=0.:
            slot.phase="expose"
    elif slot.phase=="expose":
        if u.position.distance_to(slot.peek)<.045 and u.crouch<.01:
            slot.phase="fire"
            slot.wait=randf_range(.87,1.28)
    elif slot.phase=="fire" and slot.wait<=0.:
        slot.phase="return"
    var exposed=slot.phase=="expose" or slot.phase=="fire"
    if exposed: goal=slot.peek
    u.cover_state=slot.phase
    var tilt=0.
    if exposed and not slot.low: tilt=slot.lean
    u.take_cover(slot.low and slot.phase=="hide",tilt)
    return (goal-u.position).limit_length(speed*dt)/dt
