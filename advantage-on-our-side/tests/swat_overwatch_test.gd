extends SceneTree
## 检查 SWAT 射程外警戒、掩体预订、按到位换组、跟随与队长顺位接替。

const Scene = preload("res://demos/sweep.tscn")
const Role = preload("res://strategy/squads/member_intent.gd").Role
var shots := 0

func _initialize():
    call_deferred("check")

func frames(n):
    for i in n: await physics_frame

func check():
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
    # 暂停前组一名成员的移动，验证交接不由固定计时器触发。
    scout.set_physics_process(false)
    await frames(180)
    assert(tactics.handoffs==0 and scout in tactics.moving)
    scout.set_physics_process(true)
    for i in 240:
        await physics_frame
        if tactics.handoffs>0: break
    assert(tactics.handoffs==1 and slot.phase!="approach")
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
    quit()
