extends Node3D
## 统一处理战术单位的移动、感知、交战和生命值。移动使用战场局部 XZ 坐标，表现接口使用世界坐标。

const Tracer = preload("res://scripts/combat/tracer.gd")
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
var sensor = preload("res://scripts/characters/components/contact_sensor.gd").new()
var weapon = preload("res://scripts/weapons/projectile_weapon.gd").new()
const Intent = preload("res://strategy/squads/member_intent.gd")
var intent: Intent
var supported := false
var fire_rate := 1.0
var aim_offset := 0.0
@export var aim_height := 1.01
@export var eye_height := 1.42
@export var can_use_cover := false
@export var can_capture := true
@export var organic := false
@export var elevation := 0.0
@export var bounding_overwatch := false
var squad
var detection_multiplier := 1.0
var destination := Vector3.INF
var disengaging := false
var use_cover := true

func _ready():
    hurtbox.collision_layer = Tracer.LAYER_A if team == 0 else Tracer.LAYER_B
    hurtbox.collision_mask = 0
    hurtbox.monitoring = false
    add_child(hurtbox)

func apply_explosion(center: Vector3, radius: float, _impulse: float, power: int = 0):
    if not dead and get_aim_point().distance_to(center) < radius:
        take_damage(power)

## Both vectors are world-space. Zero direction retains the last heading.
func set_motion(world_velocity: Vector3, direction: Vector3, aim: bool = true) -> void:
    if dead: return
    velocity = world_velocity
    if not direction.is_zero_approx():
        facing = direction.normalized()
    aiming = aim

func take_cover(_duck: bool, _side: float) -> void:
    pass

func cover_ready() -> bool:
    return crouch<.01

func firing_height() -> float:
    return elevation+aim_height-.03

func firing_offset() -> float:
    return aim_offset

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
    get: return attack_range*(2.0 if squad and bounding_overwatch else 1.5)*detection_multiplier
var _cooldown:=0.
var movement = preload("res://scripts/characters/components/path_follower.gd").new()
var path_blocked: bool:
    get: return movement.blocked and _cover != null and movement.revision == _cover.revision
var _rethink:=0.
var _slot
var _ordered:=false
var flank:=false
var _waypoint:=Vector3.INF

func configure_battle(units: Array, terrain, speed: float, interval: float):
    _units=units
    _cover=null if elevation > 0.0 else terrain
    _speed=speed
    _interval=interval

func get_aim_point() -> Vector3:
    return global_position+Vector3.UP*(elevation+aim_height-crouch*.24)

func move_to(point: Vector3, seek_cover := true):
    attack_target(null)
    destination = point.slide(Vector3.UP)
    use_cover = seek_cover
    _ordered = true

func release_cover():
    if _cover: _cover.release(self)
    _slot = null
    cover_state = "open"
    take_cover(false, 0.0)

func occupy_cover(slot: Dictionary):
    release_cover()
    _slot = _cover.reserve(self,slot)
    cover_state = "approach"

func apply_intent(next: Intent):
    # Keep navigation, cooldowns and cover reservations across identical ticks.
    if not intent or intent.waypoint != next.waypoint:
        movement.reset()
    intent = next
    disengaging = next.role == Intent.Role.WITHDRAW
    use_cover = next.seek_cover and not disengaging
    if not use_cover and _slot:
        release_cover()

func attack_target(target: Node3D):
    intent = null
    sensor.visible.clear()
    disengaging = false
    destination = Vector3.INF
    use_cover = true
    release_cover()
    movement.reset()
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
    return point.distance_squared_to(_goal(target))<=attack_range*attack_range and clear_shot(point+Vector3.UP*firing_height(),target.get_aim_point())

func _update_contact():
    if disengaging: return
    opponent=sensor.choose(self,_units,_slot,objective)
    if intent and is_instance_valid(intent.focus) and intent.focus in sensor.visible:
        if can_attack_from(_slot.peek if _slot else position, intent.focus):
            opponent = intent.focus
    if not _cover: return
    if _slot:
        if not opponent and _slot.phase=="hide" and _slot.hold_remaining<=0.:
            _cover.release(self)
            _slot=null
            cover_state="open"
            take_cover(false,0.)
    elif opponent and can_use_cover and use_cover:
        _slot=_cover.find_slot(self,opponent)

func _advance_order(dt: float) -> Vector3:
    var goal:=destination if destination.is_finite() else _goal(objective)
    if intent and intent.waypoint.is_finite(): goal = intent.waypoint
    if _waypoint.is_finite():
        if position.distance_to(_waypoint)<.28 or position.distance_to(goal)<_waypoint.distance_to(goal):
            _waypoint=Vector3.INF
        else:
            goal=_waypoint
    return movement.advance(self,goal,dt*_speed,_cover,_units)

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
    var watching: bool = intent and intent.role==Intent.Role.COVER and is_instance_valid(intent.focus) and not intent.focus.dead
    var preaim: bool = watching and intent.preaim
    var next:=position
    if _slot:
        movement.reset()
        var can_peek:=is_instance_valid(opponent) and can_attack_from(_slot.peek,opponent)
        next+=_cover.step(self,_slot,dt,can_peek,_speed,preaim)*dt
    elif not in_range and not (intent and intent.holds()):
        next=_advance_order(dt)
    if _cover: next=_cover.field.constrain(next)
    var motion: Vector3=_parent_frame().basis*((next-position)/dt)
    position=next
    var visible=is_instance_valid(target) and can_attack_from(position,target)
    var may_fire=not _slot or _slot.phase in ["approach","fire"]
    var raised=visible and (may_fire or _slot.phase=="expose")
    var direction: Vector3=motion if not motion.is_zero_approx() else facing
    # 掩护组面对已发现的威胁，开火仍独立校验本人的射程和射界。
    if preaim and _slot and _slot.phase=="expose":
        raised=true
    if watching and not visible:
        direction = _parent_frame().basis * (intent.watch_point-position)
    if target and (raised or _slot) and (visible or not watching):
        direction=target.get_aim_point()-(global_position+Vector3.UP*(firing_height()-.01))
        if raised:
            # Compensate for the rifle's shoulder offset at the target plane.
            direction-=direction.cross(Vector3.UP).normalized()*firing_offset()
        else: direction.y=0.
    set_motion(motion,direction,raised or (watching and not _slot))
    if not visible or not may_fire:
        _pending=false
    elif _cooldown<=0. and crouch<.01:
        shoot()
        _cooldown=_interval/fire_rate*randf_range(.91,1.09)
