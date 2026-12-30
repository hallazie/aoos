extends SceneTree
## 检查步枪兵在移动和静止射击时的枪口位置与朝向。

var shots: Array[Transform3D] = []

func _initialize():
	call_deferred("check")

func check():
	var unit=load("res://prefabs/characters/infantry/rifleman/rifleman.tscn").instantiate()
	root.add_child(unit)
	unit.set_process(false)
	unit.rotation.y=.72
	unit.fired.connect(func(p): shots.append(p))
	assert(unit.arms.current_animation=="Idle")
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
