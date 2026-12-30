extends SceneTree
## 验证行动中的实时改令、战术暂停、任务判定和不同倍率下的模拟时间。

const Scene = preload("res://battle/operation.tscn")
const Phase = preload("res://core/time/game_clock.gd").Phase
const Order = preload("res://strategy/orders/squad_order.gd")
const Task = Order.Task
const Status = Order.Status
const Mission = preload("res://strategy/mission_manager.gd")
const Tracer = preload("res://scripts/combat/tracer.gd")

func _initialize():
    call_deferred("check")

func key(code):
    var event := InputEventKey.new()
    event.pressed = true
    event.keycode = code
    root.push_input(event)

func check():
    root.size = Vector2i(1280,720)
    seed(312)
    var original := [Engine.time_scale,Engine.physics_ticks_per_second,Engine.max_physics_steps_per_frame]
    var op = Scene.instantiate()
    op.seconds_per_hour = 12
    root.add_child(op)
    await process_frame
    await process_frame
    var squads = op.force.squads
    assert(paused and op.clock.phase == Phase.DEPLOYMENT and op.force.alive == [25,25])
    assert(squads.size() == 20 and op.hud.cards.size() == 10)
    assert(op.board.owners == [0,1,-1,1,1])
    for squad in squads:
        var zone = op.board.at(squad.members[0].position)
        if squad.team == 0: assert(zone == op.board.map.HOME)
        for u in squad.members:
            assert(op.board.at(u.position) == zone and op.terrain.clear(u.position))
    for i in 5:
        assert(op.board.at(op.board.center(i)) == i)
        assert(op.hud.tags[i].visible)
    assert(op.board.at(Vector3(31,0,0)) == -1)
    assert(not op.issue(10,Task.GUARD,0) and not op.cancel(10))
    assert(not op.issue(0,99,0) and not op.issue(0,Task.GATHER,-1))
    assert(not op.issue(8,Task.GATHER,0))
    op.hud.cards[7].pressed.emit()
    op.hud.tags[0].pressed.emit()
    assert(squads[7].order.region == 0)
    assert(op.issue(6,Task.SUPPORT,0))
    assert(op.issue(0,Task.GUARD,0))
    var member = op.force.units[0]
    var start = member.position
    member.take_damage(40)
    await process_frame
    assert(member.position == start)
    op.hud.action.pressed.emit()
    assert(not paused and op.clock.phase == Phase.RUNNING)
    assert(squads.all(func(s): return s.order.status == Status.EXECUTING))
    # 北岭已有敌军驻守。将一名侦察员放在目标区内，验证报告生成及离区后的保留。
    var scout = squads[5].members[0]
    assert(squads[5].order.task == Task.RECON and squads[5].order.region == 1)
    scout.position = op.board.center(1)
    var old = squads[0].order
    var untouched = squads[1].order
    var teammate = squads[1].members[0]
    var destination = teammate.destination
    assert(not op.issue(0,Task.GUARD,999) and old == squads[0].order)
    assert(op.issue(0,Task.GUARD,0) and old == squads[0].order)
    assert(op.issue(0,Task.MOVE,0) and old.status == Status.CANCELLED)
    assert(squads[0].order.status == Status.EXECUTING)
    for n in 420: await process_frame
    assert(member.health > 60 and squads[6].kits < 3)
    assert(op.force.supplies[0] == 2 and op.board.stock[0] == 2)
    assert(untouched == squads[1].order and destination == teammate.destination)
    assert(squads[0].order.status == Status.COMPLETED)
    assert(member.position != start and not member.destination.is_finite())
    assert(op.issue(0,Task.ASSAULT,2))
    var bullet
    for n in 400:
        await process_frame
        for node in op.arena.get_children():
            if node.get_script() == Tracer and not node.stopped:
                bullet = node
                break
        if bullet: break
    assert(bullet)
    key(KEY_SPACE)
    assert(paused and op.clock.phase == Phase.PAUSED)
    var paused_pose = member.arms.current_animation_position
    var snapshot = [op.clock.elapsed,bullet.distance,member.position,teammate.position,
        squads[6].cooldown,op.force.alive.duplicate(),op.board.stock.duplicate(),op.board.intel.duplicate(true)]
    var original_point = member.destination
    op.hud.cards[0].pressed.emit()
    op.hud.task.select(Task.WITHDRAW)
    op.hud.task.item_selected.emit(Task.WITHDRAW)
    op.hud.tags[0].pressed.emit()
    var pending = squads[0].order
    assert(pending.status == Status.PENDING and pending.task == Task.WITHDRAW)
    assert(member.destination == original_point)
    for n in 12: await process_frame
    assert(member.arms.current_animation_position == paused_pose)
    assert(snapshot == [op.clock.elapsed,bullet.distance,member.position,teammate.position,
        squads[6].cooldown,op.force.alive,op.board.stock,op.board.intel])
    key(KEY_SPACE)
    assert(not paused and pending.status == Status.EXECUTING and member.disengaging)
    assert(member.destination != original_point and untouched == squads[1].order)
    assert(destination == teammate.destination)
    op.hud.cancel.pressed.emit()
    assert(pending.status == Status.CANCELLED and not member.destination.is_finite())
    assert(not op.cancel(0) and not member.disengaging)
    assert(op.issue(7,Task.GUARD,0) and op.issue(7,Task.GATHER,0))
    for n in 30: await process_frame
    assert(op.force.supplies[0] == 2 and op.board.stock[0] == 2)
    assert(op.issue(0,Task.GUARD,0))
    for n in 740:
        await process_frame
        if op.clock.hours > 0: break
    print("Hour ",op.clock.hours," ",op.force.alive," ",op.board.owners," ",op.board.intel)
    assert(op.clock.hours == 1 and not paused and op.clock.display() == "01:00")
    assert(op.board.intel[0].has(1))
    assert(op.force.alive[0]+op.force.alive[1] < 50)
    var last = squads[0].order
    for u in op.force.units.duplicate():
        if u.team == 0: u.take_damage(1000)
    for n in 3: await process_frame
    assert(op.clock.phase == Phase.FINISHED and op.mission.result == Mission.Result.LOST)
    assert(last.status == Status.FAILED and not op.issue(0,Task.GUARD,0))
    assert(paused and op.hud.send.disabled and op.hud.speeds.disabled)
    op.free()
    assert(not paused)
    var m := Mission.new()
    assert(not m.check([5,5],[0,0,-2],1,true))
    assert(m.check([5,5],[0,0,0],2,true) and m.result == Mission.Result.WON)
    m = Mission.new()
    m.select(Mission.Goal.HOLD)
    assert(not m.check([1,2],[0],1,true))
    assert(m.check([1,2],[0],3,true) and m.result == Mission.Result.WON)
    m = Mission.new()
    m.select(Mission.Goal.ELIMINATE)
    assert(m.check([1,0],[],1,false) and m.result == Mission.Result.WON)
    op = Scene.instantiate()
    root.add_child(op)
    assert(op.clock.seconds_per_hour == 60.0)
    op.primary()
    for speed in [1,2,4]:
        op.set_speed(speed)
        assert(op.clock.speed == speed and Engine.physics_ticks_per_second == original[1]*speed)
        var elapsed = op.clock.elapsed
        for n in 30: await process_frame
        print(speed,"x elapsed ",op.clock.elapsed-elapsed)
        assert(absf(op.clock.elapsed-elapsed-.5*speed) < .08)
    op.primary()
    assert(paused)
    op.set_speed(8)
    assert(op.clock.speed == 4)
    var prior = op.force.squads[0].order
    assert(op.cancel(0))
    assert(op.issue(0,Task.MOVE,0))
    assert(op.issue(0,Task.GUARD,1))
    var latest = op.force.squads[0].order
    assert(prior.status == Status.CANCELLED and latest.status == Status.PENDING)
    op.primary()
    assert(latest.status == Status.EXECUTING)
    assert(op.board.at(op.force.squads[0].members[0].destination) == 1)
    op.primary()
    op.free()
    assert(not paused and original == [Engine.time_scale,Engine.physics_ticks_per_second,Engine.max_physics_steps_per_frame])
    # A short timed mission ends without user input and reloads via the HUD.
    op = Scene.instantiate()
    op.seconds_per_hour = 1.0
    root.add_child(op)
    current_scene = op
    op.set_speed(4)
    op.primary()
    for n in 65: await process_frame
    assert(paused and op.clock.hours == 3 and op.mission.result == Mission.Result.LOST)
    assert(original == [Engine.time_scale,Engine.physics_ticks_per_second,Engine.max_physics_steps_per_frame])
    assert(not op.issue(0,Task.GUARD,0) and not op.cancel(0))
    op.hud.action.pressed.emit()
    await scene_changed
    assert(current_scene.clock.phase == Phase.DEPLOYMENT and paused)
    assert(current_scene.clock.elapsed == 0.0 and current_scene.force.alive == [25,25])
    assert(current_scene.force.supplies == [0,0] and current_scene.clock.speed == 1)
    current_scene.free()
    assert(not paused)
    print("PASS real-time orders, pause, mission and simulation speed")
    quit()
