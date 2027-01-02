extends SceneTree
## 验证园区导航网格、掩体和视线遮挡，以及门控引起的改道、命令受阻与恢复和区域占领。

const Scene = preload("res://maps/industrial_park/industrial_park.tscn")
const Order = preload("res://strategy/orders/squad_order.gd")
const Task = Order.Task
const Status = Order.Status

func _initialize():
    call_deferred("check")

func frames(count: int):
    for i in count: await process_frame

func check():
    root.size = Vector2i(1280,720)
    seed(1337)
    var op = Scene.instantiate()
    root.add_child(op)
    var b = op.board
    var t = op.terrain
    assert(b.owners.size() == 11 and op.force.alive == [11,11])
    var idle = op.force.units[0]
    var initial_pose = idle.arms.current_animation_position
    var initial_position = idle.position
    for i in op.force.squads.size():
        var zone = [0,0,0,3,6,9][i]
        var members = op.force.squads[i].members
        assert(b.owners[zone] == members[0].team)
        for u in members:
            assert(b.at(u.position) == zone and t.clear(u.position))
            assert(u.position.distance_to(members[0].position) < 4.0)
            assert(u.arms.current_animation == "Idle" and u.legs.current_animation == "Stand")
            for other in op.force.units:
                if u != other: assert(u.position.distance_to(other.position) >= 1.0)
    assert(b.region_path(1,2) == [1,4,5,2])
    assert(2 not in b.neighbors(1))
    for i in b.owners.size(): assert(b.at(b.center(i)) == i and t.clear(b.center(i)))
    var a = b.center(1)
    var goal = b.center(2)
    var plaza = b.center(5)
    assert(not t.walkable(a,goal) and not t.route(a,goal).is_empty())
    await frames(3)
    assert(idle.position == initial_position and op.clock.elapsed == 0.0)
    assert(idle.arms.current_animation_position != initial_pose)
    assert(op.hud.tags.all(func(tag): return tag.visible))
    op.primary()
    await frames(10)
    var mesh = t.navigation.mesh_route(a,goal)
    assert(not mesh.is_empty())
    assert(t.slots.size() > 10)

    for squad in op.force.squads:
        assert(squad.order.status == Status.EXECUTING)
    var team = op.force.squads[0]
    for i in op.force.squads.size():
        if i != 0: op.orders.cancel(op.force.squads[i].team,i)
    op.orders.commit()
    for u in op.force.units: u.spawn_projectiles = false
    for i in team.members.size(): team.members[i].position = plaza + Vector3(i-1.5,0,0)
    var first = team.members[0]
    await frames(3)
    assert(not first.clear_shot(a+Vector3.UP,goal+Vector3.UP))
    assert(first.clear_shot(Vector3(-10,1,0),Vector3(-7,1,0)))
    # Actual cover API checks a blocked hidden pose and a clear exposed pose.
    var low = t.slots.filter(func(s): return s.low and s.origin.distance_to(Vector3(0,0,-11)) < 2)
    assert(not low.is_empty())
    var slot = low.front()
    var other = op.force.squads[3].members[0]
    var saved = other.position
    var saved_first = first.position
    first.position = slot.origin
    other.position = first.position - slot.outward*4
    assert(t.usable(first,slot,other))
    assert(first.can_attack_from(slot.peek,other))
    assert(t.find_slot(first,other) != null)
    t.release(first)
    other.position = saved
    first.position = saved_first
    assert(op.issue(0,Task.MOVE,2))
    var command = team.order
    await frames(30)
    assert(op.set_gate("G",false))
    assert(b.region_path(5,2) == [5,6,3,2])
    assert(not t.walkable(plaza,goal) and not t.route(plaza,goal).is_empty())
    await frames(20)
    assert(not first.clear_shot(plaza+Vector3.UP,goal+Vector3.UP))
    assert(command.status == Status.EXECUTING and first.movement.path.size() > 1)
    assert(op.set_gate("H",false))
    assert(b.region_path(5,2).is_empty() and t.route(plaza,goal).is_empty())
    await frames(25)
    assert(command.status == Status.BLOCKED and not command.reason.is_empty())
    assert(team.members.all(func(u): return u.velocity.is_zero_approx()))
    assert(op.set_gate("H",true))
    await frames(25)
    assert(team.order == command and team.order.status == Status.EXECUTING)
    var crossed_side := false
    var partial := false
    # 禁用弹丸后敌人持续存活，队员需要多次匍匐推进才能全员到齐。
    for i in 2280:
        await process_frame
        if first.position.x > 8 and first.position.z < -7: crossed_side = true
        if b.progress[2] > 0 and b.progress[2] < 1: partial = true
        if command.status == Status.COMPLETED and b.owners[2] == 0: break
    print("Arrival ",command.status, " ",first.position," ", b.owners)
    assert(crossed_side and partial and b.owners[2] == 0 and command.status == Status.COMPLETED)
    other.position = goal
    await frames(20)
    assert(b.owners[2] == b.CONTESTED and b.progress[2] == 0)
    other.position = Vector3(8,0,-14)
    assert(not op.set_gate("H",false))
    op.free()
    print("PASS park, mesh, cover, line of sight, replanning, blocked/resume and capture")
    quit()
