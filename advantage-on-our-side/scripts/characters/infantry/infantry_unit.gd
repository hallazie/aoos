extends "res://scripts/characters/tactical_unit.gd"
## 在通用战术单位基础上处理步兵的持枪姿态、掩体动作、受击和倒地表现。

const CoverPose = preload("res://scripts/characters/infantry/cover_pose.gd")
const Ragdoll = preload("res://scripts/characters/infantry/rifleman/ragdoll.gd")
var ragdoll: Ragdoll
var _duck_target := 0.
var _kneel := 0.
var _lean_target := 0.
var _flinch := 0.
var hit_pause := 0.
var _aid_time := 0.
const BURST_SIZE := 5
const REST_SECONDS := 1.5
const RISE_SECONDS := .36
var _burst_shots := 0
var _since_shot := 1.
var _shot_delay := 0.
var trigger_held := false
var _prone := 0.
var _crawl_phase := 0.
var _half_kneel := false
var _pace_center := Vector3.ZERO
var _pace_goal := Vector3.ZERO
var _pace_wait := 0.
var _pace_side := 1.
var _step_phase := 0.
var _step_weight := 0.
@onready var skeleton: Skeleton3D = $Skeleton3D
# Concrete infantry supplies a mounted weapon. Other equipment can override
# muzzle_pose without duplicating the humanoid animation and hit zones.
var mounted_weapon: Node3D
var muzzle: Marker3D

func muzzle_pose() -> Transform3D:
    var grip := skeleton.get_bone_global_pose(skeleton.find_bone("WeaponSocket"))
    var socket_to_muzzle := mounted_weapon.global_transform.affine_inverse() * muzzle.global_transform
    return skeleton.global_transform * grip * mounted_weapon.transform * socket_to_muzzle

@onready var legs: AnimationPlayer = $Locomotion
@onready var arms: AnimationPlayer = $Stance
@onready var action: AnimationPlayer = $Action
@export var shoulder_on_move := false
## 水平转速上限，单位为度/秒。零保留原步枪兵的即时瞄准。
@export_range(0, 1080, 10) var turn_speed_degrees := 0.0
var _jog_weight := 0.0
var _backward := false
var _hips_angle := 0.0
var _aim_angle := 0.0
var _pitch := 0.0
var _aim_time := 0.0
var _hips: int
var _spine: int
var _pivot: int
var _head: int

func _ready() -> void:
    aim_offset = .139
    can_use_cover = true
    organic = true
    super()
    Ragdoll.add_hit_zones(hurtbox,skeleton)
    _hips = skeleton.find_bone("Hips")
    _spine = skeleton.find_bone("Spine")
    _pivot = skeleton.find_bone("AimPivot")
    _head = skeleton.find_bone("Head")
    for player in [legs,arms,action]:
        player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
    legs.play("Stand")
    arms.play("Idle")
    _update_pose(0)

func preview_idle(delta := -1.0):
    _update_pose(randf()*arms.current_animation_length if delta < 0 else delta)

func take_cover(duck: bool, side: float) -> void:
    _duck_target = float(duck)
    _lean_target = side
    if duck:
        _pending = false

func _low_cover() -> bool:
    return bounding_overwatch and _slot!=null and _slot.low and cover_state!="approach"

func cover_ready() -> bool:
    return super() and (not _low_cover() or _kneel>=.99) and absf(lean-_lean_target)<.01

func firing_height() -> float:
    if _low_cover() or _half_kneel: return 1.02
    return super()

func firing_offset() -> float:
    return aim_offset - lean*.18

func get_aim_point() -> Vector3:
    if _kneel>0. or lean!=0.:
        var spine := skeleton.get_bone_global_pose(_spine)
        return skeleton.global_transform * (spine * Vector3(0,.38,0))
    return super()

func _on_hit():
    hit_pause = 1.5
    _flinch = .18

func _on_killed(point, impulse, part):
    _end_aid_pose()
    for player in [legs,arms,action]:
        player.pause()
    ragdoll = Ragdoll.new()
    ragdoll.name = "Ragdoll"
    add_child(ragdoll)
    ragdoll.start(skeleton,mounted_weapon,velocity)
    ragdoll.impact(part,point,impulse)

## World-space blast. Nonlethal damage leaves locomotion under AI control.
func apply_explosion(center: Vector3, radius: float, impulse: float, power: int = 0) -> void:
    if radius <= 0.: return
    if not dead:
        var chest := skeleton.global_transform * skeleton.get_bone_global_pose(_spine) * Vector3(0,.236,.024)
        if chest.distance_to(center) >= radius: return
        take_damage(power,center)
    if dead:
        ragdoll.blast(center,radius,impulse)

# 自动和手动射击共用实际击发时刻，避免转身和举枪时间占用射击冷却。
func _request_fire():
    shoot()

func apply_intent(next: Intent):
    if next.pace and (not intent or not intent.pace or intent.focus!=next.focus):
        _pace_center = position
        _pace_goal = position
        _pace_side = 1. if get_index()%2==0 else -1.
        _pace_wait = .07*(get_index()%5)
    super(next)

# 以交火点为中心交替短移。转角、射程边缘和同伴附近缩小步幅。
func _pace_step(dt: float,target) -> Vector3:
    if _prone>0. or _kneel>.01: return position
    _pace_wait -= dt
    if _pace_wait<=0.:
        var goal := _goal(target)
        var lateral := _pace_center.direction_to(goal).cross(Vector3.UP)
        _pace_goal = position
        for width in [.58,.29,0.]:
            var point: Vector3 = _pace_center+lateral*_pace_side*width
            if point.distance_to(goal)>attack_range:
                point = goal.move_toward(point,attack_range-.01)
                if point.distance_to(_pace_center)>.6: continue
            if _cover and (not _cover.clear(point) or not _cover.walkable(position,point)): continue
            if not can_attack_from(point,target): continue
            if _units.any(func(u): return u!=self and not u.dead and u.position.distance_to(point)<.78): continue
            _pace_goal = point
            break
        _pace_side *= -1.
        _pace_wait = .93+.07*(get_index()%4)
    var step := position.move_toward(_pace_goal,dt*minf(_speed,1.55))
    if _cover and (not _cover.clear(step) or not _cover.walkable(position,step)): return position
    return step if can_attack_from(step,target) else position

func _advance_order(dt: float) -> Vector3:
    # 警戒也会举枪；起身后只短暂停步，避免等待射程外的目标而卡住队形。
    var rising := _half_kneel and _burst_shots==0 and _since_shot<REST_SECONDS+.08
    if _prone>0. or rising:
        if _prone<1.: return position
        return super(dt*.35)
    return super(dt*.8 if patrolling else dt)

func _update_burst_pose(delta: float):
    _shot_delay -= delta
    _since_shot += delta
    if _since_shot>.12:
        extra_spread = move_toward(extra_spread,0.,delta*10.)
    if _since_shot>.45:
        _burst_shots = 0
    var resting := _ordered and not disengaging and burst_rest>0. and _slot==null
    if intent and intent.pace: resting = false
    if resting:
        _half_kneel = true
    elif _prone<=0. and (not _ordered or disengaging or _slot!=null or (intent and intent.pace) or not aiming or not velocity.is_zero_approx()):
        _half_kneel = false
    var down := resting and burst_rest>RISE_SECONDS
    _prone = move_toward(_prone,float(down),delta/RISE_SECONDS)
    if _prone>0.:
        _crawl_phase += delta*TAU*1.35
        _pending = false

func _record_shot():
    var interval := _interval/fire_rate
    # 连射时保留帧间余量，停火后不补发积攒的子弹。
    _shot_delay = interval + clampf(_shot_delay,-interval*.5,0.) if _since_shot<.12 else interval
    _since_shot = 0.
    if spread_degrees>0.: extra_spread = minf(6.,extra_spread+.65)
    if not bounding_overwatch or not _ordered: return
    _burst_shots += 1
    if _burst_shots>=BURST_SIZE:
        _burst_shots = 0
        burst_rest = REST_SECONDS
        _rethink = 0.

func _physics_process(dt: float):
    hit_pause = maxf(0.,hit_pause-dt)
    super(dt)

func _process(delta: float) -> void:
    _update_pose(delta)

# 视野跟随实际躯干转角，转身途中不能提前看到身后的目标。
func sight_forward() -> Vector3:
    return global_basis * Vector3.FORWARD.rotated(Vector3.UP,_aim_angle)

func _turn(current: float, target: float, delta: float) -> float:
    # 剩余角度小于 60 度时减速，最低保持半速以跟踪移动目标。
    var remaining := absf(angle_difference(current,target))
    var speed := deg_to_rad(turn_speed_degrees) * clampf(remaining / deg_to_rad(60.),.5,1.)
    return rotate_toward(current,target,speed*delta)

func _update_pose(delta: float) -> void:
    if dead: return
    var treating: bool = intent and intent.aid in [Intent.Aid.TREAT,Intent.Aid.RECEIVE,Intent.Aid.SELF]
    if treating:
        _pending = false
        _aid_time += delta
        mounted_weapon.hide()
    elif _aid_time>0.:
        _end_aid_pose()
    _update_burst_pose(delta)
    crouch = move_toward(crouch,_duck_target,delta*3.8)
    _kneel = move_toward(_kneel,float(treating or _half_kneel or _low_cover() or (bounding_overwatch and _duck_target>0.)),delta*3.8)
    lean = move_toward(lean,_lean_target,delta*5.)
    _flinch = maxf(0.,_flinch-delta)
    var hit_angle := .16 * sin(_flinch * PI / .18)
    var inv := global_basis.orthonormalized().inverse()
    var move := (inv * velocity).slide(Vector3.UP)
    var look := inv * facing
    var flat := look.slide(Vector3.UP)
    var desired_yaw := _aim_angle if flat.is_zero_approx() else atan2(-flat.x,-flat.z)
    var smooth_turn := turn_speed_degrees > 0.
    _aim_angle = _turn(_aim_angle,desired_yaw,delta) if smooth_turn else desired_yaw
    var moving := move.length() > .025 and _prone<=0.
    var walking := moving and patrolling
    var sidestepping: bool = intent and intent.pace and moving
    _step_weight = move_toward(_step_weight,float(sidestepping),delta*10.)
    if sidestepping:
        _step_phase += move.dot(flat.normalized().cross(Vector3.UP))*delta*TAU/.86
    var heading := desired_yaw
    if moving and not sidestepping:
        var dot := move.normalized().dot(flat.normalized())
        if walking:
            _backward = false
        elif absf(dot) > .1:
            _backward = dot < 0
        heading = atan2(-move.x,-move.z) + (PI if _backward else 0.0)
    _hips_angle = _turn(_hips_angle,heading,delta) if smooth_turn else rotate_toward(_hips_angle,heading,delta*13.)
    var gait := ("Backpedal" if _backward else "Run") if moving and not sidestepping else "Stand"
    if walking: gait = "PatrolWalk"
    if legs.current_animation != gait:
        legs.play(gait,.13)
    if moving and not sidestepping:
        var clip := legs.get_animation(gait)
        var base_speed := .817 if _backward else 1.429
        if clip.has_meta("stride"):
            base_speed = float(clip.get_meta("stride")) / clip.length
        legs.speed_scale = clampf(move.length() / base_speed,.4,2.2)
    else:
        legs.speed_scale = 1.
    var jogging := shoulder_on_move and moving and not sidestepping and not walking
    _jog_weight = move_toward(_jog_weight, float(jogging), delta*6.)
    var raised := _prone>0. or jogging or aiming or trigger_held or _pending or action.is_playing()
    var stance := "Aim" if raised else "Idle"
    if arms.current_animation != stance:
        arms.play(stance,.16)
    _aim_time = _aim_time+delta if raised else 0.
    var desired_pitch := clampf(asin(clampf(look.y,-1,1)),-.8,.8) if raised else 0.
    _pitch = rotate_toward(_pitch,desired_pitch,delta*7.)
    var aligned := absf(angle_difference(_aim_angle,desired_yaw)) < .001 and absf(_pitch-desired_pitch) < .001
    var ready_to_fire := not treating and _prone<=0. and burst_rest<=0. and _shot_delay<=.00001
    if _half_kneel: ready_to_fire = ready_to_fire and _kneel>=.99
    var trigger := ready_to_fire and (_pending or trigger_held) and crouch<.01 and _aim_time>=.16 and (not smooth_turn or aligned)
    if trigger:
        _pending = false
        action.stop()
        action.play("Shoot")
    legs.advance(delta)
    arms.advance(delta)
    action.advance(0. if trigger else delta)
    skeleton.set_bone_pose_rotation(_hips,Quaternion(Vector3.UP,_hips_angle))
    # 躯干向前压，枪和头反向补偿，保持枪口对准目标。
    var weight := _jog_weight * (1.-crouch)
    var forward_tilt := -.20 * weight
    if shoulder_on_move:
        var shoulder_rest := skeleton.get_bone_rest(_pivot).origin
        skeleton.set_bone_pose_position(_pivot,shoulder_rest + Vector3(0,.021,-.055)*weight)
    var torso := hit_angle + forward_tilt
    skeleton.set_bone_pose_rotation(_spine,Quaternion(Vector3.UP,_aim_angle-_hips_angle)*Quaternion(Vector3.RIGHT,torso))
    skeleton.set_bone_pose_rotation(_pivot,Quaternion(Vector3.RIGHT,_pitch-torso))
    skeleton.set_bone_pose_rotation(_head,Quaternion(Vector3.RIGHT,_pitch*.65-forward_tilt*.75)*skeleton.get_bone_pose_rotation(_head))
    if _step_weight>0.:
        CoverPose.sidestep(skeleton,_step_phase,_step_weight)
    if crouch>0. or lean!=0. or _kneel>0.:
        CoverPose.apply(skeleton,crouch,lean,_pitch,_kneel)
    if _prone>0.:
        CoverPose.crawl(skeleton,_prone,_crawl_phase,_aim_angle)
    if treating:
        _aid_pose(intent.aid)
    Ragdoll.pose_zones(hurtbox,skeleton)
    if trigger:
        var pose := muzzle_pose()
        var shoulder := skeleton.global_transform * skeleton.get_bone_global_pose(_pivot)
        fire_weapon(pose, shoulder.origin)
        _record_shot()

func _end_aid_pose():
    if _aid_time<=0.: return
    _aid_time = 0.
    mounted_weapon.show()
    for side in ["L","R"]:
        skeleton.reset_bone_pose(skeleton.find_bone("Hand"+side))

# 单膝跪地，施救者交替伸手包扎，伤员低头护臂，自救时双手收回胸前。
func _aid_pose(mode: Intent.Aid):
    var cycle := sin(_aid_time*TAU*1.6)
    var giving := mode==Intent.Aid.TREAT
    var receiving := mode==Intent.Aid.RECEIVE
    var tilt := -.38+.08*cycle if giving else -.19+.035*cycle
    skeleton.set_bone_pose_rotation(_spine,Quaternion(Vector3.UP,_aim_angle-_hips_angle)*Quaternion(Vector3.RIGHT,tilt))
    skeleton.set_bone_pose_rotation(_head,Quaternion(Vector3.RIGHT,-.3+.08*cycle))
    skeleton.set_bone_pose_rotation(_pivot,Quaternion.IDENTITY)
    for side in ["L","R"]:
        var sign_x := 1. if side=="L" else -1.
        var reach := 1.48+sign_x*cycle*.14 if giving else .55
        var bend := .52-sign_x*cycle*.23 if giving else 1.65
        if receiving and side=="L":
            reach = .85
            bend = .65
        elif mode==Intent.Aid.SELF:
            bend += sign_x*cycle*.25
        var inward := sign_x*(.23 if giving else .62)
        skeleton.set_bone_pose_rotation(skeleton.find_bone("UpperArm"+side),
            Quaternion(Vector3.UP,-inward)*Quaternion(Vector3.RIGHT,reach))
        var forearm := skeleton.find_bone("Forearm"+side)
        skeleton.set_bone_pose_rotation(forearm,Quaternion(Vector3.RIGHT,bend))
        # SWAT 的手掌以枪托为原点。收枪后按网格握点偏移把手掌贴回腕部。
        var hand := skeleton.find_bone("Hand"+side)
        var socket := skeleton.get_bone_global_pose(skeleton.get_bone_parent(hand))
        var wrist := skeleton.get_bone_global_pose(forearm)*(Vector3.DOWN*.29)
        var grip := Vector3(-.01,.008,-.239) if side=="L" else Vector3(.013,-.027,.006)
        skeleton.set_bone_pose_position(hand,socket.affine_inverse()*wrist-grip)
