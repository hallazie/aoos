extends Node3D
const Ragdoll = preload("res://units/infantry/rifleman/ragdoll.gd")
var ragdoll: Ragdoll
const Tracer = preload("res://battle/simulation/tracer.gd")
@export_enum("A", "B") var team := 0
@export_range(1,1000) var max_health := 100
@export_range(1,1000) var damage := 34
@export_range(1.,500.) var bullet_speed := 38.
@export_range(0.,12.,.1) var spread_degrees := 2.2
var crouch := 0.
var lean := 0.
var cover_state := "open"
var _duck_target := 0.
var _lean_target := 0.
@export var spawn_projectiles := true
@onready var health := max_health
var dead := false
@onready var hurtbox := Area3D.new()
var _flinch := 0.
signal damaged(remaining: int)
signal died
signal fired(muzzle: Transform3D)

@onready var skeleton: Skeleton3D = $Skeleton3D
@onready var muzzle: Marker3D = $Skeleton3D/Grip/Rifle/Muzzle
@onready var legs: AnimationPlayer = $Locomotion
@onready var arms: AnimationPlayer = $Stance
@onready var action: AnimationPlayer = $Action
var velocity := Vector3.ZERO
var facing := Vector3.FORWARD
var aiming := false
var _backward := false
var _pending := false
var _hips_angle := 0.0
var _aim_angle := 0.0
var _pitch := 0.0
var _aim_time := 0.0
var _hips: int
var _spine: int
var _pivot: int
var _head: int

func _ready() -> void:
    hurtbox.collision_layer = Tracer.LAYER_A if team == 0 else Tracer.LAYER_B
    hurtbox.collision_mask = 0
    hurtbox.monitoring = false
    Ragdoll.add_hit_zones(hurtbox,skeleton)
    add_child(hurtbox)
    _hips = skeleton.find_bone("Hips")
    _spine = skeleton.find_bone("Spine")
    _pivot = skeleton.find_bone("AimPivot")
    _head = skeleton.find_bone("Head")
    for player in [legs,arms,action]:
        player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    legs.play("Stand")
    arms.play("Idle")
    _update_pose(0)

## Both vectors are world-space. Zero direction retains the last heading.
func set_motion(world_velocity: Vector3, direction: Vector3, aim: bool = true) -> void:
    if dead: return
    velocity = world_velocity
    if not direction.is_zero_approx():
        facing = direction.normalized()
    aiming = aim

func take_cover(duck: bool, side: float) -> void:
    _duck_target = float(duck)
    _lean_target = side
    if duck:
        _pending = false

func _cover_pose():
    var tilt := Quaternion(Vector3.BACK,lean*.30)
    if crouch > 0.:
        var hip := skeleton.get_bone_pose_position(_hips)
        var t := smoothstep(0.,1.,crouch)
        hip.y = lerpf(hip.y,.383,t)
        skeleton.set_bone_pose_position(_hips,hip)
        # Keep both boots grounded while shifting the left foot forward
        # and lowering the right knee to the floor. The spine stays upright.
        for side in ["L","R"]:
            var thigh := skeleton.find_bone("Thigh"+side)
            var shin := skeleton.find_bone("Shin"+side)
            var foot := skeleton.find_bone("Foot"+side)
            var forward := -.275 if side=="L" else .274
            var ankle := lerpf(.079 if side=="R" else -.079,forward,t)
            var drop := hip.y-.102
            var bend := acos(clampf(Vector2(drop,ankle).length()/.548,0.,1.))
            var angle := atan2(-ankle,drop)
            skeleton.set_bone_pose_rotation(thigh,Quaternion(Vector3.RIGHT,angle+bend))
            skeleton.set_bone_pose_rotation(shin,Quaternion(Vector3.RIGHT,-2.*bend))
            skeleton.set_bone_pose_rotation(foot,Quaternion(Vector3.RIGHT,bend-angle))
        skeleton.set_bone_pose_rotation(_head,skeleton.get_bone_pose_rotation(_head).slerp(Quaternion.IDENTITY,t))
        skeleton.set_bone_pose_rotation(_pivot,Quaternion(Vector3.UP,.46*t)*Quaternion(Vector3.RIGHT,lerpf(_pitch,.21,t)))
    skeleton.set_bone_pose_rotation(_spine,skeleton.get_bone_pose_rotation(_spine)*tilt)

func shoot() -> void:
    if not dead: _pending = true

func take_damage(amount: int, point := Vector3.INF, impulse := Vector3.ZERO, part := "Spine") -> void:
    if dead or amount <= 0: return
    health = maxi(health-amount,0)
    dead = health == 0
    damaged.emit(health)
    if not dead:
        _flinch = .18
        return
    _pending = false
    attack_target(null)
    hurtbox.collision_layer = 0
    for player in [legs,arms,action]:
        player.pause()
    set_process(false)
    ragdoll = Ragdoll.new()
    ragdoll.name = "Ragdoll"
    add_child(ragdoll)
    ragdoll.start(skeleton,$Skeleton3D/Grip/Rifle,velocity)
    ragdoll.impact(part,point,impulse)
    velocity = Vector3.ZERO
    died.emit()

## World-space blast. Nonlethal damage leaves locomotion under AI control.
func apply_explosion(center: Vector3, radius: float, impulse: float, power: int = 0) -> void:
    if radius <= 0.: return
    if not dead:
        var chest := skeleton.global_transform * skeleton.get_bone_global_pose(_spine) * Vector3(0,.236,.024)
        if chest.distance_to(center) >= radius: return
        take_damage(power)
    if dead:
        ragdoll.blast(center,radius,impulse)

func _process(delta: float) -> void:
    _update_pose(delta)

func _update_pose(delta: float) -> void:
    if dead: return
    crouch = move_toward(crouch,_duck_target,delta*3.8)
    lean = move_toward(lean,_lean_target,delta*5.)
    _flinch = maxf(0.,_flinch-delta)
    var hit_angle := .16 * sin(_flinch * PI / .18)
    var inv := global_basis.orthonormalized().inverse()
    var move := (inv * velocity).slide(Vector3.UP)
    var look := inv * facing
    var flat := look.slide(Vector3.UP)
    if not flat.is_zero_approx():
        _aim_angle = atan2(-flat.x,-flat.z)
    var moving := move.length() > .025
    var heading := _aim_angle
    if moving:
        var dot := move.normalized().dot(flat.normalized())
        if absf(dot) > .1:
            _backward = dot < 0
        heading = atan2(-move.x,-move.z) + (PI if _backward else 0.0)
    _hips_angle = rotate_toward(_hips_angle,heading,delta*13.)
    var gait := ("Backpedal" if _backward else "Run") if moving else "Stand"
    if legs.current_animation != gait:
        legs.play(gait,.13)
    legs.speed_scale = clampf(move.length() / (.817 if _backward else 1.429),.4,2.2) if moving else 1.
    var raised := aiming or _pending or action.is_playing()
    var stance := "Aim" if raised else "Idle"
    if arms.current_animation != stance:
        arms.play(stance,.16)
    _aim_time = _aim_time+delta if raised else 0.
    _pitch = rotate_toward(_pitch,clampf(asin(clampf(look.y,-1,1)),-.8,.8) if raised else 0.,delta*7.)
    var trigger := _pending and crouch<.01 and _aim_time>=.16 and not action.is_playing()
    if trigger:
        _pending = false
        action.play("Shoot")
    legs.advance(delta)
    arms.advance(delta)
    action.advance(0. if trigger else delta)
    skeleton.set_bone_pose_rotation(_hips,Quaternion(Vector3.UP,_hips_angle))
    skeleton.set_bone_pose_rotation(_spine,Quaternion(Vector3.UP,_aim_angle-_hips_angle)*Quaternion(Vector3.RIGHT,hit_angle))
    skeleton.set_bone_pose_rotation(_pivot,Quaternion(Vector3.RIGHT,_pitch-hit_angle))
    skeleton.set_bone_pose_rotation(_head,Quaternion(Vector3.RIGHT,_pitch*.65)*skeleton.get_bone_pose_rotation(_head))
    if crouch>0. or lean!=0.: _cover_pose()
    Ragdoll.pose_zones(hurtbox,skeleton)
    if trigger:
        var grip := skeleton.get_bone_global_pose(skeleton.find_bone("WeaponSocket"))
        var pose: Transform3D = skeleton.global_transform * grip * $Skeleton3D/Grip/Rifle.transform * muzzle.transform
        if spawn_projectiles:
            var shoulder := skeleton.global_transform * skeleton.get_bone_global_pose(_pivot)
            var path := PhysicsRayQueryParameters3D.create(shoulder.origin,pose.origin,Tracer.COVER)
            path.hit_from_inside = true
            var obstruction := get_world_3d().direct_space_state.intersect_ray(path)
            if obstruction:
                var wall: StaticBody3D = obstruction.collider
                wall.get_parent().bullet_hit(wall.name,obstruction.position,-pose.basis.z)
                return
            var round_node := Tracer.new()
            get_parent().add_child(round_node)
            round_node.top_level = true
            var shot := pose
            var angle := randf()*TAU
            var deviation := deg_to_rad(spread_degrees)*sqrt(randf())
            shot.basis = pose.basis * Basis(Vector3(cos(angle),sin(angle),0),deviation)
            if _ordered:
                round_node.max_distance=maxf(.05,attack_range-(pose.origin-global_position).slide(Vector3.UP).length()+.15)
            round_node.launch(shot,team,bullet_speed,damage)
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
    get: return attack_range*1.5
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
    return global_position+Vector3.UP*(1.01-crouch*.24)

func attack_target(target: Node3D):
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
    return point.distance_squared_to(_goal(target))<=attack_range*attack_range and clear_shot(point+Vector3.UP*.98,target.get_aim_point())

func _choose_opponent():
    var radius_sq:=sight_range*sight_range
    var best:=INF
    var selected=null
    var stationed: bool=_slot!=null and _slot.phase!="approach"
    var watch: Vector3=_slot.origin if stationed else position
    for other in _units:
        if other.team==team or other.dead or other==objective: continue
        var dist:=watch.distance_squared_to(other.position)
        if dist>radius_sq: continue
        # Check the peek point too so the soldier's own cover doesn't
        # cause a lost contact on every return to the hidden pose.
        var seen:=clear_shot(watch+Vector3.UP*1.42,other.get_aim_point())
        if not seen and stationed:
            seen=clear_shot(_slot.peek+Vector3.UP*1.42,other.get_aim_point())
        if not seen: continue
        if stationed and not can_attack_from(_slot.peek,other): dist+=radius_sq
        if dist<best:
            best=dist
            selected=other
    return selected

func _update_contact():
    opponent=_choose_opponent()
    if not _cover: return
    if _slot:
        if not opponent and _slot.phase=="hide" and _slot.hold_remaining<=0.:
            _cover.release(self)
            _slot=null
            cover_state="open"
            take_cover(false,0.)
    elif opponent:
        _slot=_cover.find_slot(self,opponent)

func _advance_order(dt: float) -> Vector3:
    var goal:=_goal(objective)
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
        if ally==self or ally.team!=team: continue
        var diff: Vector3=position-ally.position
        if diff.length()<.84: offset+=diff.normalized()*(.84-diff.length())
    var candidate:=step+offset.limit_length(.45)*dt*_speed
    if _cover.clear(candidate) and _cover.walkable(candidate,_route[0]): return candidate
    return step

func _physics_process(dt: float):
    if not _ordered or dead: return
    if not is_instance_valid(objective) or objective.dead or objective.team==team:
        attack_target(null)
        return
    _cooldown-=dt
    _rethink-=dt
    if _rethink<=0. or (is_instance_valid(opponent) and opponent.dead):
        _rethink=.15
        _update_contact()
    var in_range:=_slot==null and can_attack_from(position,objective)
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
        direction=target.get_aim_point()-(global_position+Vector3.UP*.97)
        if raised:
            # Compensate for the rifle's shoulder offset at the target plane.
            direction-=direction.cross(Vector3.UP).normalized()*.139
        else: direction.y=0.
    set_motion(motion,direction,raised)
    if not visible or not may_fire:
        _pending=false
    elif _cooldown<=0. and crouch<.01:
        shoot()
        _cooldown=_interval*randf_range(.91,1.09)
