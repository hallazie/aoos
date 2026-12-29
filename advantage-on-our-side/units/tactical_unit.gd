extends Node3D
## World-space presentation hooks, battlefield-local movement on the XZ plane.
const Tracer = preload("res://battle/simulation/tracer.gd")
@export_enum("A", "B") var team := 0
@export_range(1,1000) var max_health := 100
@export_range(1,1000) var damage := 34
@export_range(1.,500.) var bullet_speed := 38.
@export_range(0.,12.,.1) var spread_degrees := 2.2
var crouch := 0.
var lean := 0.
var cover_state := "open"
@export var spawn_projectiles := true
@onready var health := max_health
var dead := false
@onready var hurtbox := Area3D.new()
signal health_changed(remaining: int)
signal damaged(remaining: int)
signal died
signal fired(muzzle: Transform3D)

var velocity := Vector3.ZERO
var facing := Vector3.FORWARD
var aiming := false
var _pending := false
var sensor = preload("res://units/contact_sensor.gd").new()
var weapon = preload("res://weapons/projectile_weapon.gd").new()
var fire_rate := 1.0
var aim_offset := .139
var elevation := 0.0
var detection_multiplier := 1.0
var destination := Vector3.INF
var disengaging := false
var use_cover := true

## Both vectors are world-space. Zero direction retains the last heading.
func set_motion(world_velocity: Vector3, direction: Vector3, aim: bool = true) -> void:
    if dead: return
    velocity = world_velocity
    if not direction.is_zero_approx():
        facing = direction.normalized()
    aiming = aim

func take_cover(_duck: bool, _side: float) -> void:
    pass

func shoot() -> void:
    if not dead: _pending = true

func take_damage(amount: int, point := Vector3.INF, impulse := Vector3.ZERO, part := "Spine") -> void:
    if dead or amount <= 0: return
    health = maxi(health-amount,0)
    dead = health == 0
    damaged.emit(health)
    health_changed.emit(health)
    if not dead:
        _on_hit()
        return
    _pending = false
    attack_target(null)
    hurtbox.collision_layer = 0
    set_process(false)
    _on_killed(point, impulse, part)
    velocity = Vector3.ZERO
    died.emit()

func heal(amount: int):
    if dead or amount <= 0: return
    health = mini(max_health, health + amount)
    health_changed.emit(health)

func _on_hit():
    pass

func _on_killed(_point, _impulse, _part):
    hide()

func fire_weapon(pose: Transform3D, origin: Vector3):
    if spawn_projectiles and not weapon.launch(self,pose,origin,_ordered): return
    fired.emit(pose)


## The order can target any opposing node with team, dead and get_aim_point().
## Geometry and troop positions use the battlefield parent's local coordinates.
@export_range(2.,40.,.5) var attack_range := 10.
var objective: Node3D
var opponent: Node3D
var _units: Array=[]
var _cover
var _speed:=2.15
var _interval:=.53
var sight_range: float:
    get: return attack_range*1.5*detection_multiplier
var _cooldown:=0.
var _route: Array=[]
var _rethink:=0.
var _slot
var _ordered:=false
var flank:=false
var _waypoint:=Vector3.INF

func configure_battle(units: Array, terrain, speed: float, interval: float):
    _units=units
    _cover=terrain
    _speed=speed
    _interval=interval

func get_aim_point() -> Vector3:
    return global_position+Vector3.UP*(elevation+1.01-crouch*.24)

func move_to(point: Vector3, seek_cover := true):
    attack_target(null)
    destination = point.slide(Vector3.UP)
    use_cover = seek_cover
    _ordered = true

func attack_target(target: Node3D):
    disengaging = false
    destination = Vector3.INF
    use_cover = true
    if _cover: _cover.release(self)
    _slot=null
    _route.clear()
    _pending=false
    _rethink=0.
    opponent=null
    objective=target
    _waypoint=Vector3.INF
    if target and flank and _cover:
        var goal:=_goal(target)
        var axis: Vector3=(goal-position).normalized()
        if position.distance_to(goal)>attack_range*4.:
            var side:=axis.cross(Vector3.UP)
            for offset in [1.16,1.05,.85]:
                var lane: Vector3=goal-axis*attack_range*1.35+side*attack_range*offset
                if _cover.clear(lane):
                    _waypoint=lane
                    break
    _ordered=target!=null
    cover_state="open"
    take_cover(false,0.)
    if not _ordered: set_motion(Vector3.ZERO,facing,false)

func _parent_frame() -> Transform3D:
    var parent:=get_parent_node_3d()
    return parent.global_transform if parent else Transform3D.IDENTITY

func clear_shot(start: Vector3, end_world: Vector3) -> bool:
    var ray:=PhysicsRayQueryParameters3D.create(_parent_frame()*start,end_world,Tracer.COVER)
    ray.hit_from_inside=true
    return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _goal(target) -> Vector3:
    return (_parent_frame().affine_inverse()*target.global_position).slide(Vector3.UP)

func can_attack_from(point: Vector3, target) -> bool:
    return point.distance_squared_to(_goal(target))<=attack_range*attack_range and clear_shot(point+Vector3.UP*(elevation+.98),target.get_aim_point())

func _update_contact():
    if disengaging: return
    opponent=sensor.choose(self,_units,_slot,objective)
    if not _cover: return
    if _slot:
        if not opponent and _slot.phase=="hide" and _slot.hold_remaining<=0.:
            _cover.release(self)
            _slot=null
            cover_state="open"
            take_cover(false,0.)
    elif opponent and use_cover:
        _slot=_cover.find_slot(self,opponent)

func _advance_order(dt: float) -> Vector3:
    var goal:=destination if destination.is_finite() else _goal(objective)
    if not _cover: return position.move_toward(goal,dt*_speed)
    if _waypoint.is_finite():
        if position.distance_to(_waypoint)<.28 or position.distance_to(goal)<_waypoint.distance_to(goal):
            _waypoint=Vector3.INF
        else:
            goal=_waypoint
    if _route.is_empty() or _route.back().distance_to(goal)>.3:
        _route=_cover.route(position,goal)
    while not _route.is_empty() and position.distance_to(_route[0])<.03:
        _route.pop_front()
    if _route.is_empty(): return position
    var step:=position.move_toward(_route[0],dt*_speed)
    var offset:=Vector3.ZERO
    for ally in _units:
        if ally==self or ally.team!=team or ally.elevation!=elevation: continue
        var diff: Vector3=position-ally.position
        if diff.length()<.84: offset+=diff.normalized()*(.84-diff.length())
    var candidate:=step+offset.limit_length(.45)*dt*_speed
    if _cover.clear(candidate) and _cover.walkable(candidate,_route[0]): return candidate
    return step

func _physics_process(dt: float):
    if not _ordered or dead: return
    if not destination.is_finite() and (not is_instance_valid(objective) or objective.dead or objective.team==team):
        attack_target(null)
        return
    _cooldown-=dt
    _rethink-=dt
    if _rethink<=0. or (is_instance_valid(opponent) and opponent.dead):
        _rethink=.15
        _update_contact()
    var in_range:=not destination.is_finite() and _slot==null and can_attack_from(position,objective)
    var target=objective if in_range else opponent
    var next:=position
    if _slot:
        _route.clear()
        var can_peek:=is_instance_valid(opponent) and can_attack_from(_slot.peek,opponent)
        next+=_cover.step(self,_slot,dt,can_peek,_speed)*dt
    elif not in_range:
        next=_advance_order(dt)
    if _cover: next=_cover.field.constrain(next)
    var motion: Vector3=_parent_frame().basis*((next-position)/dt)
    position=next
    var visible=is_instance_valid(target) and can_attack_from(position,target)
    var may_fire=not _slot or _slot.phase in ["approach","fire"]
    var raised=visible and (may_fire or _slot.phase=="expose")
    var direction: Vector3=motion if not motion.is_zero_approx() else facing
    if target and (raised or _slot):
        direction=target.get_aim_point()-(global_position+Vector3.UP*(elevation+.97))
        if raised:
            # Compensate for the rifle's shoulder offset at the target plane.
            direction-=direction.cross(Vector3.UP).normalized()*aim_offset
        else: direction.y=0.
    set_motion(motion,direction,raised)
    if not visible or not may_fire:
        _pending=false
    elif _cooldown<=0. and crouch<.01:
        shoot()
        _cooldown=_interval/fire_rate*randf_range(.91,1.09)
