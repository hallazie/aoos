extends SceneTree
## 验证车辆受击时的车身与车轮表现、掩体遮挡高度、探身射击循环和阵营人数上限。

const Intent=preload("res://strategy/squads/member_intent.gd")
const CAR=preload("res://prefabs/vehicles/hatchback/hatchback.tscn")
const TRACER=preload("res://scripts/combat/tracer.gd")
var hits=[]
var fired=[0,0]
var hidden=[false,false]
var paths=[]

func _initialize():
	call_deferred("check")

func check():
	seed(432)
	var car=CAR.instantiate()
	root.add_child(car)
	var wheel=car.get_node("FrontLeft")
	var parked=wheel.global_transform
	car.struck.connect(func(section): hits.append(section))
	await physics_frame
	for z in [1.4,-.65]:
		var shot=TRACER.new()
		root.add_child(shot)
		var pose=Transform3D(Basis(Vector3.UP,-PI/2),Vector3(-2.,.74,z))
		shot.launch(pose,0,38.,34)
		for i in 6: await physics_frame
		assert(car.get_node("Body").rotation.length()>.001)
		assert(wheel.global_transform==parked)
		for i in 100: await physics_frame
		assert(car.get_node("Body").transform.is_equal_approx(Transform3D.IDENTITY))
	assert(hits==[&"Engine",&"Cabin"])
	for z in [1.4,-.65]:
		var query=PhysicsRayQueryParameters3D.create(Vector3(-2,1.1,z),Vector3(2,1.1,z),TRACER.COVER)
		assert(root.world_3d.direct_space_state.intersect_ray(query).is_empty()==(z>0))
	car.queue_free()
	await process_frame
	var shooter=load("res://prefabs/characters/infantry/rifleman/rifleman.tscn").instantiate()
	root.add_child(shooter)
	shooter.set_motion(Vector3.ZERO,Vector3.FORWARD)
	var samples=[]
	for j in 8:
		shooter.shoot()
		for i in 14: await process_frame
		var sample=root.get_child(-1)
		assert(sample.get_script()==TRACER)
		var angle=Vector3.BACK.angle_to(sample.global_basis.z)
		assert(angle<=deg_to_rad(shooter.spread_degrees)+.0001)
		samples.append(angle)
		sample.queue_free()
	assert(samples.max()-samples.min()>.001)
	shooter.queue_free()
	await process_frame
	seed(432)
	var field=load("res://demos/frontline.tscn").instantiate()
	# Controlled encounter independent of the hand-edited demo's size and props.
	field.team_limit=2
	for obj in field.get_node("Cover").get_children(): obj.free()
	var obstacle=CAR.instantiate()
	obstacle.position.x=-2.48
	field.get_node("Cover").add_child(obstacle)
	root.add_child(field)
	for i in 2:
		var u=field.troops[2*i]
		var enemy=field.troops[2*i+1]
		u.position=Vector3(-4.6,0,1.48 if i else -1.47)
		u.damage=1
		enemy.position=Vector3(3,0,1.48 if i else -2.59)
		enemy.attack_target(null)
		u.fired.connect(_record.bind(u))
		# 保持在观察距离内、射程外，两名队员都应探身举枪且不消耗射击机会。
		u.attack_range=6.
		for slot in field.cover.slots:
			if slot.origin.distance_to(u.position)<.2:
				u.occupy_cover(slot)
				break
		var order=Intent.new(Intent.Role.COVER,enemy,true)
		order.preaim=true
		u.apply_intent(order)
	for i in 110: await process_frame
	for i in 2:
		var u=field.troops[2*i]
		assert(u.cover_state=="expose" and u.aiming and u.arms.current_animation=="Aim")
		assert(u.cover_ready() and not u.action.is_playing())
		if i:
			assert(u.muzzle_pose().origin.y<1.1 and u.crouch<.01)
		else:
			assert(absf(u.lean)>.99)
		u.apply_intent(Intent.new(Intent.Role.HOLD,null,true))
		u.attack_range=10.
	assert(fired==[0,0])
	print("PASS high and low cover pre-aim outside weapon range")
	for i in 600:
		await process_frame
		assert(field.alive.max()<=5)
		for slot in field.cover.slots:
			var u=slot.user
			if u==null: continue
			var k=int(slot.low)
			if slot.phase=="hide" and (not k or u.crouch>.99):
				hidden[k]=true
				if k:
					var sk=u.skeleton
					assert(sk.get_bone_global_pose(sk.find_bone("ShinR")).origin.y<.12)
					assert(sk.get_bone_global_pose(sk.find_bone("ShinL")).origin.y>.34)
					assert(sk.get_bone_global_pose(sk.find_bone("Spine")).basis.y.y<.25)
					var head=u.hurtbox.get_node("Head")
					var half=head.shape.size*.5
					var up=head.basis.transposed()*Vector3.UP
					assert(head.position.y+up.abs().dot(half)<.84)
		for n in field.get_children():
			if n.get_script()==TRACER and not n.has_meta("observed"):
				n.set_meta("observed",true)
				paths.append(n.global_basis.z)
	print("Concealment ",hidden,", cover shots ",fired,", tracers ",paths.size())
	assert(0 not in fired and false not in hidden and paths.size()>10)
	print("PASS body recoil, fixed wheels, cover heights, firing cycles and team cap")
	quit()

func _record(_pose,u):
	if u.cover_state in ["approach","open"]: return
	assert(u.cover_state=="fire" and u.crouch<.01)
	var k=int(absf(u.lean)<.1)
	if not k:
		assert(absf(u.lean)>.9)
		assert(u.get_aim_point().z<u.global_position.z)
	else:
		var sk=u.skeleton
		assert(sk.get_bone_global_pose(sk.find_bone("ShinR")).origin.y<.12)
		assert(sk.get_bone_global_pose(sk.find_bone("ShinL")).origin.y>.34)
		assert(_pose.origin.y>.93 and _pose.origin.y<1.20)
	fired[k]+=1
