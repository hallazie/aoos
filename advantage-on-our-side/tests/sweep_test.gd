extends SceneTree
## 验证清剿场景的搜索记忆、巡逻编制、暂停、胜后搜索和失败结算。

const Scene = preload("res://demos/sweep.tscn")

func _initialize():
    call_deferred("check")

func check_search_memory(side: float):
    var brain = preload("res://maps/sweep/sweep_brain.gd").new()
    var terrain = preload("res://scripts/environment/ground_navigation.gd").new()
    var field = preload("res://scripts/environment/battlefield.gd").new()
    field.bounds = Rect2(-19,-10,38,20)
    terrain.reset(field)
    brain.search(terrain)
    var start := Vector3.ZERO
    var near := Vector3(12,0,0)*side
    var far := Vector3(-15,0,0)*side
    # 两端均未到访，优先选择稍远但与队员足迹重叠更少的一路。
    brain._record([{"position":start},{"position":Vector3(3,0,0)*side}],terrain,.25)
    assert(brain._recent(Vector3(9,0,0)*side)==1. and brain._recent(near)==0.)
    brain.pending.clear()
    brain.pending[near] = true
    brain.pending[far] = true
    brain._next(start,terrain)
    assert(brain.waypoint==far)
    brain.pending.erase(far)
    brain._next(start,terrain)
    assert(brain.waypoint==near)
    brain.pending[far] = true
    brain._record([],terrain,brain.MEMORY_SECONDS)
    brain._next(start,terrain)
    assert(brain.waypoint==near)
    terrain.add_box(Transform3D(Basis.IDENTITY,Vector3(1.5,0,0)),Vector2(.3,3))
    brain._record([{"position":start}],terrain,.25)
    assert(brain._recent(Vector3(3,0,0))==0.)
    brain.pending.clear()
    brain._next(start,terrain)
    assert(brain._recent(start)==1. and not brain.pending.has(start))
    brain.reset()
    assert(brain._recent(start)==0.)
    field.free()
    print("PASS sweep route preference, forced return, expiry, walls, new pass and reset")

func check():
    check_search_memory(1.)
    check_search_memory(-1.)
    var args := OS.get_cmdline_user_args()
    seed(451 if args.is_empty() else int(args[0]))
    var game = Scene.instantiate()
    root.add_child(game)
    await process_frame
    assert(game.force.alive==[6,24])
    var patrols = game.force.squads.slice(2)
    assert(patrols.map(func(s): return s.members.size())==[1,1,2,2,1,1,2,2])
    var starts := {}
    for squad in patrols:
        for point in squad.brain.route: assert(game.terrain.clear(point),str(point))
        for u in squad.members: starts[u] = u.position
    for u in game.force.units:
        assert(u.health==u.max_health and u.health==(200 if u.team==0 else 50))
        assert(game.terrain.clear(u.position))
    var team = game.force.squads[0]
    assert(team.order.task==game.Orders.Order.Task.SWEEP)
    game.primary()
    var start = team.members.map(func(u): return u.position)
    for i in 60: await physics_frame
    # 队长可能留在后方提供掩护，检查推进组是否已出发。
    assert(range(team.members.size()).any(func(i): return team.members[i].position.distance_to(start[i])>.2))
    for u in starts: assert(u.position.distance_to(starts[u])>.2,str(u.position))
    game.primary()
    var frozen = game.force.units.map(func(u): return u.position)
    var time = game.clock.elapsed
    var search_time = team.brain._elapsed
    for i in 15: await process_frame
    assert(team.brain._elapsed==search_time)
    assert(game.force.units.map(func(u): return u.position)==frozen and game.clock.elapsed==time)
    game.primary()
    for i in 10800:
        await physics_frame
        if game.mission.result!=game.mission.Result.RUNNING: break
    assert(team.brain.scanned>0)
    if game.mission.result==game.mission.Result.LOST:
        assert(game.force.alive[0]==0 and paused)
        print("PASS SWAT sweep defeat ",game.clock.elapsed," s, survivors ",game.force.alive)
        game.free()
        # 增兵后实战可能失败，另开一局清空守军以验证胜后搜索。
        game = Scene.instantiate()
        root.add_child(game)
        await process_frame
        team = game.force.squads[0]
        game.primary()
        for i in 60: await physics_frame
        for u in game.force.units.duplicate():
            if u.team==1: u.take_damage(u.health)
        for i in 3: await physics_frame
    assert(team.order.status==game.Orders.Order.Status.COMPLETED)
    assert(game.mission.result==game.mission.Result.WON)
    assert(game.force.alive[1]==0 and team.brain.scanned>0)
    print("PASS sweep victory handling ",game.clock.elapsed," s, survivors ",game.force.alive)
    assert(game.clock.phase==game.Phase.RUNNING and not paused and game.hud.restart.visible)
    time = game.clock.elapsed
    search_time = team.brain._elapsed
    for i in 60: await physics_frame
    assert(game.clock.elapsed>time and team.brain._elapsed>search_time)
    game.primary()
    assert(paused)
    game.primary()
    assert(not paused and game.mission.result==game.mission.Result.WON)
    print("PASS patrols, continued search and pause after victory")
    game.free()
    assert(not paused)
    var retry = Scene.instantiate()
    root.add_child(retry)
    await process_frame
    assert(retry.force.alive==[6,24] and retry.clock.phase==retry.Phase.DEPLOYMENT)
    retry.primary()
    for member in retry.force.squads[0].members:
        member.take_damage(member.health)
    for i in 3: await physics_frame
    assert(retry.mission.result==retry.mission.Result.LOST and paused)
    retry.free()
    var regular = preload("res://prefabs/characters/infantry/swat/swat.tscn").instantiate()
    assert(regular.max_health==100)
    regular.free()
    print("PASS fresh deployment, defeat and isolated SWAT health")
    quit()
