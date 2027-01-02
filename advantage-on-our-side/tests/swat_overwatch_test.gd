extends SceneTree
## 检查 SWAT 射程外警戒、掩体预订、到位与超时换组、跟随与队长顺位接替。

const Scene = preload("res://demos/sweep.tscn")
const Role = preload("res://strategy/squads/member_intent.gd").Role
var shots := 0

func _initialize():
    call_deferred("check")

func frames(n):
    for i in n: await physics_frame

# 空场中把六人放在一米内，检查真实移动后的横向宽度、间距和换队长后的重新规划。
func check_spread():
    var terrain = preload("res://scripts/combat/cover_tactics.gd").new()
    var field = preload("res://scripts/environment/battlefield.gd").new()
    field.bounds = Rect2(-25,-15,50,30)
    root.add_child(field)
    terrain.setup(field,[])
    var tactics = preload("res://strategy/squads/overwatch.gd").new()
    var memory = preload("res://strategy/squads/squad_blackboard.gd").new()
    var units := []
    for i in 7:
        var u = preload("res://prefabs/characters/infantry/swat/swat.tscn").instantiate()
        root.add_child(u)
        units.append(u)
        u.spawn_projectiles = false
        u.position = Vector3(0,0,(i-2.5)*.15)
    var enemy = units.back()
    enemy.team = 1
    enemy.position = Vector3(17,0,0)
    var alive := units.slice(0,6)
    memory.observe(alive)
    assert(tactics.choose(memory,alive[0])==null)
    alive[1].sensor.visible.append(enemy)
    memory.observe(alive)
    assert(tactics.choose(memory,alive[0])==null)
    enemy.position.x = 8.
    assert(tactics.choose(memory,alive[0])==enemy)
    for u in alive:
        u.configure_battle(units,terrain,2.15,.5)
        u.move_to(Vector3(12,0,0))
    for i in 24:
        tactics.deploy(alive,enemy,terrain)
        for u in alive: tactics.combat_intent(u,Role.COVER,enemy,terrain)
        await frames(6)
    var left := INF
    var right := -INF
    var gap := INF
    for u in alive:
        left = minf(left,u.position.z)
        right = maxf(right,u.position.z)
        assert(u.position.distance_to(alive.front().position)<=tactics.captain.RADIUS)
        for other in alive:
            if other!=u: gap = minf(gap,u.position.distance_to(other.position))
    print("Open field width ",right-left,", minimum gap ",gap)
    assert(right-left>5. and gap>1.2)
    var squad = preload("res://strategy/deployment/squad.gd").new(0,preload("res://scripts/resources/squad_profile.gd").new(),0)
    squad.members = alive.duplicate()
    var wounded = alive[0]
    wounded.take_damage(60)
    alive[1].take_damage(20)
    var ranked = squad.survivors()
    assert(squad.leader==alive[2] and ranked.back()==wounded)
    for i in 20:
        tactics.deploy(ranked,enemy,terrain)
        for u in ranked: tactics.combat_intent(u,Role.ADVANCE,enemy,terrain)
        await frames(6)
    var axis: Vector3 = squad.leader.position.direction_to(enemy.position)
    assert(axis.dot(wounded.position-squad.leader.position)<-1.)
    assert(wounded.intent.role==Role.COVER)
    tactics.engage(ranked,enemy,terrain,0.,{})
    assert(wounded in tactics.support and alive[1] in tactics.support)
    wounded.heal(100)
    alive[1].heal(100)
    assert(squad.survivors()==alive)
    print("PASS wounded fighters move behind healthy point and cover the advance")
    alive.pop_front()
    tactics.deploy(alive,enemy,terrain)
    assert(tactics.captain.leader==alive.front() and not tactics.captain.goals.has(units.front()))
    for u in units: u.free()
    field.free()
    print("PASS shared sight, captain radius, separation and replanning")

func check():
    await check_spread()
    await check_handoff(true)
    await check_handoff(false)
    quit()

func check_handoff(timeout: bool):
    shots = 0
    seed(451)
    var op = Scene.instantiate()
    root.add_child(op)
    await process_frame
    var team = op.force.squads[0]
    var lead = team.leader
    var enemy = op.force.squads[1].leader
    var tactics = team.brain.overwatch
    assert(lead==team.members[0] and lead.sight_range>lead.attack_range)
    for u in op.force.units:
        u.spawn_projectiles = false
        if u.team==0: u.fired.connect(func(_pose): shots+=1)
    # 隔离首个接触目标，侧移或包抄时不让远处巡逻队提前进入脱战测试。
    for u in team.members:
        u.configure_battle(team.members+[enemy],op.terrain,u._speed,u._interval)
    op.primary()
    await frames(16)
    assert(tactics.contact==enemy and shots==0)
    assert(lead.position.distance_to(enemy.position)>lead.attack_range)
    var first = tactics.moving.keys()
    var rear = tactics.support.duplicate()
    assert(first.size()>=2 and rear.size()>=2)
    var advancing = first.filter(func(u): return op.terrain.assignments.has(u))
    assert(not advancing.is_empty())
    var scout = advancing[0]
    var slot = op.terrain.assignments[scout]
    assert(slot.origin.distance_to(enemy.position)<scout.position.distance_to(enemy.position))
    assert(slot.user==scout and slot.phase=="approach")
    # 冻结一名推进队员，验证超时前保留掩位，超时后原地掩护。
    if timeout: scout.set_physics_process(false)
    assert(tactics._remaining[scout]>=2. and tactics._remaining[scout]<=3.)
    await frames(110 if timeout else 45)
    assert(tactics.handoffs==0 and scout in tactics.moving)
    assert(rear.all(func(u): return u.aiming or u.cover_state=="approach"))
    var sources := {}
    for u in team.survivors():
        var assigned = op.terrain.assignments.get(u)
        if assigned==null: continue
        assert(not sources.has(assigned.source))
        sources[assigned.source] = true
    for i in 150:
        await physics_frame
        if tactics.handoffs>0: break
    assert(tactics.handoffs==1)
    if timeout:
        assert(slot.user!=scout and not op.terrain.assignments.has(scout))
        assert(scout not in tactics.moving and not scout.intent.waypoint.is_finite())
        assert(tactics.captain.goals[scout]==scout.position)
        print("PASS timeout cancels movement and releases cover before handoff")
        op.free()
        return
    assert(slot.phase!="approach" and scout.intent.preaim)
    assert(first.all(func(u): return u.intent.role==Role.COVER))
    assert(rear.any(func(u): return u.intent.role==Role.ADVANCE))
    await frames(160)
    assert(shots>0)
    print("PASS pre-range contact, reserved cover, arrival-based handoff and fire")
    enemy.take_damage(1000)
    await frames(36)
    assert(tactics.contact==null and op.terrain.assignments.is_empty())
    assert(team.survivors().any(func(u): return u.intent.role==Role.FOLLOW))
    var order = team.order
    lead.take_damage(40)
    await frames(18)
    assert(team.leader==team.members[1] and team.order==order)
    assert(lead.intent.role==Role.FOLLOW and team.leader.intent.role!=Role.FOLLOW)
    lead.heal(40)
    assert(team.leader==lead)
    team.members[1].take_damage(1000)
    lead.take_damage(1000)
    assert(team.leader==team.members[2])
    await frames(30)
    assert(team.order==order and team.leader.intent.role!=Role.FOLLOW)
    assert(team.survivors().any(func(u): return u.intent.role==Role.FOLLOW))
    for u in team.survivors(): u.take_damage(1000)
    assert(team.leader==null)
    print("PASS leader follow, casualty succession and order continuity")
    op.free()
