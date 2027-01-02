extends SceneTree
## 在清剿场景隔离双方目视，验证巡逻动作、队形、速度、警觉搜索和恢复巡逻。

const Scene = preload("res://demos/sweep.tscn")
const State = preload("res://strategy/squads/squad_brain.gd").State

func _initialize():
    call_deferred("check")

func frames(count: int):
    for i in count: await physics_frame

func check():
    seed(451)
    var game = Scene.instantiate()
    root.add_child(game)
    await process_frame
    for u in game.force.units:
        u.configure_battle([],game.terrain,u._speed,u._interval)
    var attackers = game.force.squads[0]
    var patrol = game.force.squads[4]
    var lead = patrol.leader
    var rear = patrol.members.back()
    game.primary()
    await frames(100)
    assert(attackers.members.all(func(u): return not u.patrolling))
    assert(game.force.squads[1].brain.state==State.DEFENDING)
    assert(patrol.brain.state==State.PATROLLING)
    assert(lead.facing.dot(rear.facing)>.99)
    for u in patrol.members:
        assert(u.patrolling and u.legs.current_animation=="PatrolWalk")
        assert(u.arms.current_animation=="Idle")
        assert(absf(u.velocity.length()-patrol.profile.speed*.8)<.02)
    print("PASS patrol column, facing, walk cycle, Idle and speed")
    var source: Vector3 = patrol.brain.route[3]
    rear.hear_gunshot(rear.get_parent_node_3d().global_transform*source,0)
    await frames(30)
    assert(patrol.brain.state==State.SEARCHING and lead.intent.waypoint==source)
    assert(not lead.patrolling and not rear.patrolling)
    assert(lead.arms.current_animation=="Aim" and lead.legs.current_animation=="Run")
    assert(absf(lead.velocity.length()-patrol.profile.speed)<.02)
    assert(lead.intent.scan_direction.dot(rear.intent.scan_direction)<-.99)
    assert(patrol.brain.memory.contacts.is_empty())
    game.primary()
    var remaining = patrol.brain._search_time
    for i in 15: await process_frame
    assert(patrol.brain._search_time==remaining)
    game.primary()
    await frames(740)
    assert(patrol.brain.state==State.PATROLLING and lead.patrolling)
    assert(lead.legs.current_animation=="PatrolWalk" and lead.arms.current_animation=="Idle")
    print("PASS alert, tactical search, pause and patrol recovery")
    game.free()
    quit()
