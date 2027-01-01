extends "res://scripts/characters/tactical_unit.gd"
## 在通用战术单位基础上处理步兵的持枪姿态、掩体动作、受击和倒地表现。

const CoverPose = preload("res://scripts/characters/infantry/cover_pose.gd")
const Ragdoll = preload("res://scripts/characters/infantry/rifleman/ragdoll.gd")
var ragdoll: Ragdoll
var _duck_target := 0.
var _kneel := 0.
var _lean_target := 0.
var _flinch := 0.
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
    if _low_cover(): return 1.02
    return super()

func firing_offset() -> float:
    return aim_offset - lean*.18

func get_aim_point() -> Vector3:
    if _kneel>0. or lean!=0.:
        var spine := skeleton.get_bone_global_pose(_spine)
        return skeleton.global_transform * (spine * Vector3(0,.38,0))
    return super()

func _on_hit():
    _flinch = .18

func _on_killed(point, impulse, part):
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
        take_damage(power)
    if dead:
        ragdoll.blast(center,radius,impulse)

func _process(delta: float) -> void:
    _update_pose(delta)

func _turn(current: float, target: float, delta: float) -> float:
    # 剩余角度小于 60 度时减速，最低保持半速以跟踪移动目标。
    var remaining := absf(angle_difference(current,target))
    var speed := deg_to_rad(turn_speed_degrees) * clampf(remaining / deg_to_rad(60.),.5,1.)
    return rotate_toward(current,target,speed*delta)

func _update_pose(delta: float) -> void:
    if dead: return
    crouch = move_toward(crouch,_duck_target,delta*3.8)
    _kneel = move_toward(_kneel,float(_low_cover() or (bounding_overwatch and _duck_target>0.)),delta*3.8)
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
    var moving := move.length() > .025
    var heading := desired_yaw
    if moving:
        var dot := move.normalized().dot(flat.normalized())
        if absf(dot) > .1:
            _backward = dot < 0
        heading = atan2(-move.x,-move.z) + (PI if _backward else 0.0)
    _hips_angle = _turn(_hips_angle,heading,delta) if smooth_turn else rotate_toward(_hips_angle,heading,delta*13.)
    var gait := ("Backpedal" if _backward else "Run") if moving else "Stand"
    if legs.current_animation != gait:
        legs.play(gait,.13)
    if moving:
        var clip := legs.get_animation(gait)
        var base_speed := .817 if _backward else 1.429
        if clip.has_meta("stride"):
            base_speed = float(clip.get_meta("stride")) / clip.length
        legs.speed_scale = clampf(move.length() / base_speed,.4,2.2)
    else:
        legs.speed_scale = 1.
    var jogging := shoulder_on_move and moving
    _jog_weight = move_toward(_jog_weight, float(jogging), delta*6.)
    var raised := jogging or aiming or _pending or action.is_playing()
    var stance := "Aim" if raised else "Idle"
    if arms.current_animation != stance:
        arms.play(stance,.16)
    _aim_time = _aim_time+delta if raised else 0.
    var desired_pitch := clampf(asin(clampf(look.y,-1,1)),-.8,.8) if raised else 0.
    _pitch = rotate_toward(_pitch,desired_pitch,delta*7.)
    var aligned := absf(angle_difference(_aim_angle,desired_yaw)) < .001 and absf(_pitch-desired_pitch) < .001
    var trigger := _pending and crouch<.01 and _aim_time>=.16 and not action.is_playing() and (not smooth_turn or aligned)
    if trigger:
        _pending = false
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
    if crouch>0. or lean!=0. or _kneel>0.:
        CoverPose.apply(skeleton,crouch,lean,_pitch,_kneel)
    Ragdoll.pose_zones(hurtbox,skeleton)
    if trigger:
        var pose := muzzle_pose()
        var shoulder := skeleton.global_transform * skeleton.get_bone_global_pose(_pivot)
        fire_weapon(pose, shoulder.origin)
