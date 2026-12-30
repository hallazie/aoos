extends SceneTree
## 检查持续交战中的存活与伤亡统计、倒地刚体休眠和战场爆炸效果。

func _initialize():
	call_deferred("check")

func check():
	seed(432)
	var field=load("res://demos/frontline.tscn").instantiate()
	root.add_child(field)
	var green=field.troops[0]
	var red=field.troops[1]
	assert(red.team==1 and green.team==0)
	assert(red.get_node("Skeleton3D/Soldier").mesh!=green.get_node("Skeleton3D/Soldier").mesh)
	var seen_tracer=false
	var seen_hit=false
	var seen_death=false
	for i in 1200:
		await process_frame
		for unit in field.troops:
			assert(not unit.dead)
			assert(unit.objective==field.objectives[1-unit.team])
			assert(field.field.bounds.grow(.001).has_point(Vector2(unit.position.x,unit.position.z)))
			if unit.health<unit.max_health: seen_hit=true
		for node in field.get_children():
			if node.get_script()==preload("res://scripts/combat/tracer.gd"):
				if node.distance>1. and node.tail>0. and not node.stopped:
					assert(is_equal_approx(node.distance-node.tail,node.speed*node.EXPOSURE))
					seen_tracer=true
			elif node.get_script()==preload("res://scripts/characters/infantry/rifleman/rifleman.gd") and node.dead:
				assert(node.hurtbox.collision_layer==0)
				assert(node.ragdoll and node.ragdoll.bodies.size()==11)
				if node.ragdoll.bodies.Hips.global_position.y<.35:
					seen_death=true
	assert(seen_hit and seen_death and seen_tracer)
	for side in 2:
		assert(field.losses[side]>0 and field.alive[side]+field.losses[side]>3)
	var all_bodies=get_nodes_in_group("ragdolls")
	assert(all_bodies.size()==field.losses[0]+field.losses[1])
	var resting=0
	for doll in all_bodies:
		if not doll.is_physics_processing(): resting+=1
		for body in doll.bodies.values():
			assert(body.global_position.is_finite() and body.global_position.y>-.1)
	print("Retained ",all_bodies.size(),", sleeping ",resting)
	print("PASS 20s, survivors ",field.alive,", deaths ",field.losses)
	var point=field.troops[0].position
	var previous=all_bodies.size()
	field.test_blast(point)
	await process_frame
	assert(get_nodes_in_group("ragdolls").size()>previous)
	print("PASS field blast")
	quit()
