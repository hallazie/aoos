extends SceneTree
## 检查步兵的移动转向、步态和移动及静止射击时的枪口位置与朝向。

var shots: Array[Transform3D] = []

func _initialize():
	call_deferred("check")

func check():
	var scene = preload("res://prefabs/characters/infantry/rifleman/rifleman.tscn")
	if "--swat" in OS.get_cmdline_user_args():
		scene = preload("res://prefabs/characters/infantry/swat/swat.tscn")
	var unit = scene.instantiate()
	root.add_child(unit)
	unit.set_process(false)
	unit.rotation.y=.72
	unit.fired.connect(func(p): shots.append(p))
	assert(unit.arms.current_animation=="Idle")
	if unit.shoulder_on_move:
		check_jog(unit)
		check_turns()
	for i in 16:
		var dir=Vector3.FORWARD.rotated(Vector3.UP,i*TAU/16.)
		dir.y=.33*sin(i)
		dir=dir.normalized()
		for motion in [dir,-dir,dir.cross(Vector3.UP),Vector3.ZERO]:
			unit.set_motion(motion,dir)
			for j in 25: unit._update_pose(.016)
			if motion==dir: assert(unit.legs.current_animation=="Run")
			if motion==-dir: assert(unit.legs.current_animation=="Backpedal")
			if motion==Vector3.ZERO: assert(unit.legs.current_animation=="Stand")
			assert(unit.arms.current_animation=="Aim")
			var n=shots.size()
			unit.shoot()
			unit._update_pose(.016)
			assert(shots.size()==n+1)
			assert((-shots.back().basis.z).dot(dir)>.9999)
			await process_frame
			await process_frame
			assert(unit.muzzle.global_position.distance_to(shots.back().origin)<.001)
			unit._update_pose(.034)
			assert(unit.skeleton.get_bone_pose_position(unit.skeleton.find_bone("Recoil")).z>.03)
	print("Passed ",shots.size()," moving and stationary shots")
	quit()

func check_turns():
	for fps in [30,60,120]:
		var dt := 1.0 / float(fps)
		var unit = preload("res://prefabs/characters/infantry/swat/swat_red.tscn").instantiate()
		root.add_child(unit)
		unit.set_process(false)
		var fired: Array[Transform3D] = []
		unit.fired.connect(func(p): fired.append(p))
		unit.set_motion(Vector3.FORWARD*2.15,Vector3.FORWARD)
		for i in fps: unit._update_pose(dt)
		var limit := deg_to_rad(unit.turn_speed_degrees)*dt + .0001
		for degrees in [180,170,-170,-80]:
			var dir := Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(degrees))
			unit.set_motion(dir*2.15,dir)
			if degrees==180: unit.shoot()
			var before: Vector3 = -unit.muzzle_pose().basis.z
			unit._update_pose(0.)
			assert(before.is_equal_approx(-unit.muzzle_pose().basis.z))
			var travel := 0.
			for i in fps:
				var hips: float = unit._hips_angle
				unit._update_pose(dt)
				var after: Vector3 = -unit.muzzle_pose().basis.z
				var step := before.angle_to(after)
				assert(step<=limit and absf(angle_difference(hips,unit._hips_angle))<=limit)
				travel += step
				before = after
			assert(before.dot(dir)>.9999)
			if degrees==-170: assert(travel<deg_to_rad(21.))
		assert(fired.size()==1 and (-fired[0].basis.z).dot(Vector3.BACK)>.9999)
		unit.free()
	print("PASS smooth turns, shortest path and delayed fire at 30/60/120 fps")

func check_jog(unit):
	var rig: Skeleton3D = unit.skeleton
	var foot := rig.find_bone("FootL")
	for direction in [Vector3.FORWARD,Vector3.BACK]:
		unit.set_motion(direction*2.15,Vector3.FORWARD,false)
		for i in 20: unit._update_pose(1./60.)
		assert(unit.arms.current_animation=="Aim")
		assert((-unit.muzzle_pose().basis.z).dot(Vector3.FORWARD)>.9999)
		var clip: Animation = unit.legs.get_animation(unit.legs.current_animation)
		var stride: float = clip.get_meta("stride")
		assert(is_equal_approx(clip.length*2.15/unit.legs.speed_scale,stride))
		var lift := 0.
		var contact := Vector3.ZERO
		for i in 61:
			var phase := i/60.
			unit.legs.seek(clip.length*phase,true)
			var ankle := rig.get_bone_global_pose(foot).origin
			lift = maxf(lift,ankle.y-.19)
			if direction==Vector3.FORWARD and i<=15:
				var planted: Vector3 = unit.global_basis * ankle + direction*stride*phase
				if i==0: contact = planted
				assert(planted.distance_to(contact)<.003)
		assert(lift>.18 if direction==Vector3.FORWARD else lift>.11)
	unit.set_motion(Vector3.ZERO,Vector3.FORWARD,false)
	for i in 20: unit._update_pose(1./60.)
	assert(unit.arms.current_animation=="Idle" and shots.is_empty())
	print("PASS shoulder, stride, foot contact and idle recovery")
