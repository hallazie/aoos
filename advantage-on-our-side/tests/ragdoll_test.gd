extends SceneTree
## 验证分部位命中、倒地刚体释放与休眠，以及爆炸冲量和致命伤害的处理。

var unit_scene = preload("res://prefabs/characters/infantry/rifleman/rifleman.tscn")
const Tracer = preload("res://scripts/combat/tracer.gd")

func _initialize():
	call_deferred("check")

func check():
	if "--swat" in OS.get_cmdline_user_args():
		unit_scene = preload("res://prefabs/characters/infantry/swat/swat.tscn")
	var ground=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=WorldBoundaryShape3D.new()
	ground.add_child(shape)
	root.add_child(ground)
	var victims=[]
	for i in 2:
		var unit=unit_scene.instantiate()
		unit.position.x=i*5.
		root.add_child(unit)
		victims.append(unit)
	for i in 3: await physics_frame
	var names=["Head","ShinL"]
	for i in 2:
		var target=victims[i].hurtbox.get_node(names[i]).global_position
		var projectile=Tracer.new()
		root.add_child(projectile)
		projectile.launch(Transform3D(Basis.IDENTITY,target+Vector3.BACK*2.),1,80.,110)
	for i in 8: await physics_frame
	for i in 2:
		var unit=victims[i]
		assert(unit.dead and unit.ragdoll.struck_part==names[i])
		assert(unit.ragdoll.dropped_gun.has_node("Rifle"))
		print(names[i]," impulse, head velocity ",unit.ragdoll.bodies.Head.linear_velocity)
	for i in 420: await physics_frame
	var doll=victims[0].ragdoll
	var before=doll.bodies.Spine.global_position
	print("Resting at ",before,", sleeping ",not doll.is_physics_processing())
	assert(before.y<.6 and not doll.is_physics_processing())
	victims[0].apply_explosion(before-Vector3.UP*.4,5.,460.)
	for i in 24: await physics_frame
	var height=doll.bodies.Spine.global_position.y
	print("Height after blast ",height)
	assert(height>before.y+1.)
	assert(doll.is_physics_processing())
	var spine=doll.rig.get_bone_global_pose(doll.rig.find_bone("Spine"))
	assert((doll.rig.global_transform*spine).origin.y>1.)
	var fresh=unit_scene.instantiate()
	fresh.position.x=-4.
	root.add_child(fresh)
	fresh.apply_explosion(fresh.global_position,5.,480.,120)
	assert(fresh.dead)
	for i in 24: await physics_frame
	assert(fresh.ragdoll.bodies.Spine.global_position.y>1.5)
	print("PASS hit zones, release, sleep, blast and lethal explosion")
	quit()
