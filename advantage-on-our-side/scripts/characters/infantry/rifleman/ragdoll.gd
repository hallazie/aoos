extends Node3D
## 将骨骼局部命中盒复用为死亡后的刚体，连接关节并处理命中冲量、爆炸和休眠。

## Parent, mass, center, box dimensions, swing limit and twist limit in degrees.
const PARTS = {
	"Hips": ["", 9., Vector3.ZERO, Vector3(.41,.22,.30), 0,0],
	"Spine": ["Hips", 16., Vector3(0,.236,.024), Vector3(.46,.44,.416), 36,30],
	"Head": ["Spine", 6., Vector3(0,.337,0), Vector3(.635,.619,.64), 46,54],
	"ThighL": ["Hips", 6., Vector3(0,-.138,0), Vector3(.20,.30,.21), 67,35],
	"ShinL": ["ThighL", 4., Vector3(0,-.152,0), Vector3(.18,.35,.195), 0,0],
	"ThighR": ["Hips", 6., Vector3(0,-.138,0), Vector3(.20,.30,.21), 67,35],
	"ShinR": ["ThighR", 4., Vector3(0,-.152,0), Vector3(.18,.35,.195), 0,0],
	"UpperArmL": ["Spine", 3., Vector3(0,-.142,0), Vector3(.19,.365,.19), 90,54],
	"ForearmL": ["UpperArmL", 2., Vector3(0,-.174,0), Vector3(.16,.39,.16), 68,24],
	"UpperArmR": ["Spine", 3., Vector3(0,-.142,0), Vector3(.19,.365,.19), 90,54],
	"ForearmR": ["UpperArmR", 2., Vector3(0,-.174,0), Vector3(.16,.39,.16), 68,24],
}
const DEBRIS = 1 << 18
var rig: Skeleton3D
var bodies := {}
var links := {}
var offsets := {}
var struck_part := ""
var dropped_gun: RigidBody3D

static func volume(size: Vector3) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	return node

static func _part_spec(skeleton: Skeleton3D, part: String) -> Array:
	var boxes: Dictionary = skeleton.get_meta("hit_boxes", {})
	if not boxes.has(part):
		return PARTS[part]
	var spec: Array = PARTS[part].duplicate()
	spec[2] = boxes[part][0]
	spec[3] = boxes[part][1]
	return spec

static func add_hit_zones(area: Area3D, skeleton: Skeleton3D):
	for part in PARTS:
		var spec := _part_spec(skeleton,part)
		var zone := volume(spec[3])
		zone.set_meta("center",spec[2])
		zone.name = part
		zone.set_meta("bone",skeleton.find_bone(part))
		area.add_child(zone)

static func pose_zones(area: Area3D, skeleton: Skeleton3D):
	for zone in area.get_children():
		zone.transform = skeleton.get_bone_global_pose(zone.get_meta("bone")).translated_local(zone.get_meta("center"))

func _body(label: String, frame: Transform3D, size: Vector3, weight: float, motion: Vector3) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = label
	body.mass = weight
	body.linear_damp = .45
	body.angular_damp = 2.5
	body.collision_layer = DEBRIS
	body.collision_mask = 1 | DEBRIS
	body.continuous_cd = true
	body.add_child(volume(size))
	body.transform = global_transform.affine_inverse()*frame
	add_child(body)
	body.linear_velocity = motion
	body.sleeping_state_changed.connect(_wake)
	return body

func _wake():
	set_physics_process(true)

func start(skeleton: Skeleton3D, gun: Node3D, motion: Vector3):
	rig = skeleton
	# Create all bodies in the current animated pose before moving any bones.
	for part in PARTS:
		var spec := _part_spec(rig,part)
		var id := rig.find_bone(part)
		var pivot := rig.global_transform * rig.get_bone_global_pose(id)
		var body := _body(part,pivot.translated_local(spec[2]),spec[3],spec[1],motion)
		for sibling in bodies.values():
			body.add_collision_exception_with(sibling)
		bodies[part] = body
		links[id] = body
		offsets[id] = Transform3D(Basis.IDENTITY,-spec[2])
		if spec[0] != "":
			_join(bodies[spec[0]],body,pivot,spec)
	# Hands normally follow WeaponSocket. Preserve their wrist offsets on release.
	for suffix in ["L","R"]:
		var wrist: RigidBody3D = bodies["Forearm"+suffix]
		var hand := rig.find_bone("Hand"+suffix)
		links[hand] = wrist
		offsets[hand] = wrist.global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_pose(hand)
		var boot := volume(Vector3(.18,.14,.26))
		var ankle := rig.get_bone_rest(rig.find_bone("Foot"+suffix)).origin.y
		var shin_center: Vector3 = _part_spec(rig,"Shin"+suffix)[2]
		boot.position = Vector3(0,ankle-shin_center.y-.024,-.047)
		bodies["Shin"+suffix].add_child(boot)
	var gun_frame := rig.global_transform * rig.get_bone_global_pose(rig.find_bone("WeaponSocket")) * gun.transform
	var center: Vector3 = gun.get_meta("drop_center",Vector3(0,.046,-.34))
	var size: Vector3 = gun.get_meta("drop_size",Vector3(.127,.265,1.32))
	dropped_gun = _body("DroppedRifle",gun_frame.translated_local(center),size,3.,motion)
	for body in bodies.values():
		dropped_gun.add_collision_exception_with(body)
	gun.reparent(dropped_gun,false)
	gun.transform = dropped_gun.global_transform.affine_inverse()*gun_frame
	dropped_gun.angular_velocity = gun_frame.basis.z*3.
	add_to_group("ragdolls")

func _join(parent: RigidBody3D, child: RigidBody3D, pivot: Transform3D, spec: Array):
	var joint: Joint3D
	if String(child.name).begins_with("Shin"):
		var knee := HingeJoint3D.new()
		knee.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
		var bend := rig.get_bone_pose_rotation(rig.find_bone(child.name)).get_euler().x
		knee.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,-2.35-bend)
		knee.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,.06-bend)
		pivot.basis = pivot.basis * Basis(Vector3.UP,PI/2)
		joint = knee
	else:
		var cone := ConeTwistJoint3D.new()
		cone.swing_span = deg_to_rad(spec[4])
		cone.twist_span = deg_to_rad(spec[5])
		pivot.basis = pivot.basis * Basis(Vector3.BACK,PI/2)
		joint = cone
	joint.transform = global_transform.affine_inverse()*pivot
	add_child(joint)
	joint.node_a = joint.get_path_to(parent)
	joint.node_b = joint.get_path_to(child)

func impact(part: String, point: Vector3, impulse: Vector3):
	struck_part = part if bodies.has(part) else "Spine"
	var body: RigidBody3D = bodies[struck_part]
	var offset := point-body.global_position if point.is_finite() else Vector3.ZERO
	body.apply_impulse(impulse,offset)
	_wake()

## The impulse is shared by mass so small limbs do not tear away at high speeds.
func blast(center: Vector3, radius: float, impulse: float):
	var delta: Vector3 = bodies.Spine.global_position-center
	if radius<=0 or delta.length()>=radius: return
	var push := (delta.normalized()+Vector3.UP*.65).normalized()*impulse*(1.-delta.length()/radius)
	var total := 0.
	for body in bodies.values(): total += body.mass
	for body in bodies.values():
		body.apply_central_impulse(push*body.mass/total)
	dropped_gun.apply_central_impulse(push*dropped_gun.mass/total)
	_wake()

func _physics_process(_dt):
	var inv := rig.global_transform.affine_inverse()
	var resting := true
	for id in links:
		var body: RigidBody3D = links[id]
		rig.set_bone_global_pose(id,inv*body.global_transform*offsets[id])
		resting = resting and body.sleeping
	if resting:
		set_physics_process(false)

