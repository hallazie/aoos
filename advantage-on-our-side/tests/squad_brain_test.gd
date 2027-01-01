extends SceneTree
## 验证小队共享敌情、轮换掩护、暂停与改令、减员后集结和医疗求援的持续性。

const Scene = preload("res://battle/operation.tscn")
const Order = preload("res://strategy/orders/squad_order.gd")
const Task = Order.Task
const Stance = Order.Stance
const State = preload("res://strategy/squads/squad_brain.gd").State
const Role = preload("res://strategy/squads/member_intent.gd").Role

func _initialize():
    call_deferred("check")

func frames(count: int):
    for n in count: await process_frame

func check():
    root.size = Vector2i(1280,720)
    seed(22)
    var op = Scene.instantiate()
    root.add_child(op)
    var squads = op.force.squads
    var a = squads[0]
    var brain = a.brain
    var red = squads[10]
    # Leave both sensors and both brains running, suppress random lethal hits.
    for u in op.force.units: u.spawn_projectiles = false
    for index in squads.size():
        if index in [0,10]: continue
        op.orders.cancel(squads[index].team,index)
        for u in squads[index].members:
            u.position = Vector3(24 if u.team else -24,0,11)
    for i in 3:
        a.members[i].position = Vector3(-18,0,i-8)
        red.members[i].position = Vector3(-10,0,i-8)
    op.hud.stance.select(Stance.CAUTIOUS)
    op.hud.stance.item_selected.emit(Stance.CAUTIOUS)
    op.hud.send.pressed.emit()
    var original = a.order
    assert(original.stance == Stance.CAUTIOUS)
    assert(not op.issue(0,Task.ASSAULT,2,99) and a.order == original)
    op.primary()
    # 开局时敌方规划器会重新下令。隔离非测试小队，避免其走入扩大后的观察范围。
    for index in range(11,squads.size()): op.orders.cancel(1,index)
    op.orders.commit()
    var slot = a.members[0].destination
    await frames(35)
    assert(brain.state == State.WAITING and brain.memory.contacts.size() == 3)
    assert(brain.memory.request_region == 0 and not brain.memory.request.is_empty())
    assert(op.hud.report.text.contains("请求") and op.hud.cards[0].text.contains("！"))
    assert(a.members.all(func(u): return u.intent.role == Role.COVER))
    assert(red.brain.state == State.ENGAGING)
    assert(red.members.any(func(u): return u.intent.role == Role.COVER))
    assert(red.members.any(func(u): return u.intent.role == Role.ADVANCE))
    assert(a.order == original and slot == a.members[0].destination)
    # Nearby support removes the hold condition without replacing the order.
    for i in 2: squads[6].members[i].position = Vector3(-20,0,i-8)
    assert(op.issue(6, Task.SUPPORT, 0))
    assert(squads[6].members[0].destination.distance_to(brain.memory.request_point) < 6)
    await frames(20)
    assert(brain.memory.supported and brain.memory.request.is_empty())
    assert(brain.state == State.ENGAGING and a.order == original)
    var cover = a.members.filter(func(u): return u.intent.role == Role.COVER)
    assert(cover.size() == 1)
    await frames(104)
    assert(cover[0].intent.role != Role.COVER)
    assert(a.members[0].destination == slot)
    op.primary()
    var center = brain.memory.center
    assert(op.issue(0, Task.WITHDRAW, 0))
    await frames(20)
    assert(brain.memory.center == center and brain.state == State.ENGAGING)
    op.primary()
    assert(brain.state == State.WITHDRAWING and brain.memory.contacts.is_empty())
    for u in a.members:
        assert(u.disengaging and not u.opponent and not u._slot and not u._pending)
        assert(u.intent.role == Role.WITHDRAW and not op.terrain.assignments.has(u))
    await frames(15)
    assert(a.members.all(func(u): return not u.opponent))
    assert(op.issue(0, Task.ASSAULT,2,Stance.AGGRESSIVE))
    await frames(20)
    assert(a.members.all(func(u): return u.intent.role == Role.ADVANCE))
    print("PASS shared contacts, support, rotation, pause and preemption")

    # Break contact. A scattered formation must reassemble, then continue
    # toward exactly the same slots, even if one member dies.
    op.orders.cancel(1,10)
    op.orders.commit()
    for u in red.members: u.position = Vector3(22,0,8)
    for i in 3: a.members[i].position = Vector3(-18,0,(i-1)*7)
    await frames(32)
    assert(brain.memory.contacts.is_empty() and brain.state == State.REGROUPING)
    assert(a.members[0].intent.role == Role.RALLY)
    var goal = a.members[0].destination
    var active = a.order
    a.members[2].take_damage(1000)
    await frames(200)
    assert(brain.state == State.MOVING and a.order == active)
    assert(a.members[0].destination == goal and not a.members[0].intent.waypoint.is_finite())
    assert(a.survivors().size() == 2 and brain.memory.spread < 5)
    assert(op.issue(0,Task.REGROUP,0))
    assert(a.members[0].destination.distance_to(a.members[1].destination) < 1.2)
    await frames(420)
    assert(a.order.status == Order.Status.COMPLETED and brain.state == State.IDLE)
    assert(a.survivors().all(func(u): return u.intent == null and u.velocity.is_zero_approx()))
    print("PASS automatic regroup, casualty, preserved slots and explicit rally")

    assert(op.issue(0,Task.GUARD,0))
    assert(op.cancel(6))
    var patient = a.members[0]
    var front = patient.destination
    var rear = a.members[1].destination
    var guard = a.order
    patient.take_damage(65)
    for u in squads[1].members: u.position = patient.position + Vector3(0,0,2)
    assert(op.issue(1,Task.SUPPORT,0))
    await frames(20)
    assert(a.order == guard and a.leader == a.members[1])
    assert(patient.destination == rear and a.leader.destination == front)
    assert(brain.memory.supported and brain.memory.needs_medic)
    assert(brain.memory.request.contains("医疗"))
    for u in squads[6].members: u.position = patient.position + Vector3(0,0,-2)
    assert(op.issue(6,Task.SUPPORT,0))
    assert(squads[6].members[0].destination.distance_to(patient.position) < 6)
    await frames(20)
    assert(patient.health == 70 and not brain.memory.needs_medic)
    assert(brain.memory.request.is_empty())
    print("PASS medical request persists through fire support until treated")
    patient.heal(100)
    await frames(20)
    assert(a.leader == patient and patient.destination == front and a.order == guard)
    print("PASS wounded member exchanges slots and recovers without replacing order")
    op.free()
    quit()
