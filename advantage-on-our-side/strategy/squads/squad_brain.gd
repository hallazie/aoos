extends RefCounted
## 根据命令和小队共享信息协调成员推进、掩护与集结，在改令时重置协作状态。

const Order = preload("res://strategy/orders/squad_order.gd")
const Task = Order.Task
const Stance = Order.Stance
const Intent = preload("res://strategy/squads/member_intent.gd")
const Role = Intent.Role
const Blackboard = preload("res://strategy/squads/squad_blackboard.gd")
enum State { IDLE, MOVING, ENGAGING, WAITING, REGROUPING, SECURING, DEFENDING, WORKING, WITHDRAWING, PATROLLING, SEARCHING }
const STATES = ["待命", "推进", "交战", "等待支援", "重新集结", "争夺", "守备", "执行任务", "撤退", "列队巡逻", "警戒搜索"]

const SEARCH_SECONDS := 10.
var _search_time := 0.
var _search_point := Vector3.INF
var _scan := preload("res://strategy/squads/march_scan.gd").new()
var overwatch := preload("res://strategy/squads/overwatch.gd").new()
var memory := Blackboard.new()
var state := State.IDLE
var reason := ""
var _rotation := 0.0
var _pressure := 0.0
var _rally := Vector3.INF
var _rally_time := 0.0
var _rally_cooldown := 0.0
var _slot_order := []

func reset():
    _search_time = 0.
    _search_point = Vector3.INF
    _scan.reset()
    overwatch.reset()
    _slot_order.clear()
    memory = Blackboard.new()
    state = State.IDLE
    reason = ""
    _rotation = 0.0
    _pressure = 0.0
    _rally = Vector3.INF
    _rally_time = 0.0
    _rally_cooldown = 0.0

func begin(squad):
    reset()
    var withdrawing = squad.order.task == Task.WITHDRAW
    state = State.WITHDRAWING if withdrawing else State.MOVING
    if squad.order.task == Task.REGROUP: state = State.REGROUPING
    _slot_order = squad.survivors()
    for u in _slot_order:
        u.apply_intent(Intent.new(Role.WITHDRAW if withdrawing else Role.ADVANCE))

# 只交换仍在使用的落点，不重发命令或清空交战状态。
func _update_slots(alive: Array, terrain, air: bool):
    if alive == _slot_order: return
    var previous := _slot_order.filter(func(u): return u in alive)
    if previous.size() != alive.size(): return
    var points := previous.map(func(u): return u.destination)
    for i in alive.size():
        if alive[i] == previous[i] or air: continue
        if terrain.route(alive[i].position,points[i]).is_empty(): return
    for i in alive.size():
        if alive[i] == previous[i]: continue
        alive[i].destination = points[i]
        alive[i].movement.reset()
    _slot_order = alive.duplicate()

func tick(squad, alive: Array, board, terrain, delta: float):
    var guarding: bool = squad.order.task==Task.GUARD and not alive.is_empty() and alive.front().bounding_overwatch
    if guarding:
        _search_time = maxf(0.,_search_time-delta)
        var priority := 0
        for u in alive:
            if u.alert_priority>priority and u.alert_point.is_finite():
                priority = u.alert_priority
                _search_point = u.alert_point
                _search_time = SEARCH_SECONDS
    _decide(squad,alive,board,terrain,delta)
    if guarding:
        if not memory.contacts.is_empty():
            _search_time = SEARCH_SECONDS
        elif state==State.MOVING and _search_time<=0.:
            state = State.PATROLLING
    if state in [State.MOVING,State.REGROUPING,State.WITHDRAWING,State.PATROLLING,State.SEARCHING]:
        _scan.update(alive,memory.center,delta,state==State.PATROLLING)

func _decide(squad, alive: Array, board, terrain, delta: float):
    var order = squad.order
    memory.observe(alive)
    reason = ""
    if alive.is_empty() or order.task == Task.WITHDRAW: return
    _update_slots(alive,terrain,squad.profile.air)
    var arrived = alive.all(func(u): return u.position.distance_to(u.destination) < .6)
    var under_fire := memory.nearby_threats > 0
    var targets := memory.assign_targets(alive)
    var transit = order.task in [Task.MOVE, Task.REGROUP]
    var overwhelmed := memory.nearby_threats > alive.size()
    var injured := memory.wounded.any(func(u): return u.health * 2 <= u.max_health)
    var patients := memory.wounded.filter(func(u): return u.organic and u.health * 2 <= u.max_health)
    if not patients.is_empty():
        var patient = patients.back()
        memory.request_help("重伤，请求医疗", patient.position, board, true)
    elif not memory.supported and overwhelmed:
        memory.request_help("敌众我寡，请求火力", memory.center, board)

    # A short stop buys time for support. Sustained resistance cannot
    # permanently veto the command. Aggressive squads keep moving.
    var pressured: bool = under_fire and (overwhelmed or injured or order.stance == Stance.CAUTIOUS)
    _pressure = _pressure + delta if pressured else 0.0
    var delay: float = [4.0, 2.0, 0.0][order.stance]
    var waiting := pressured and not memory.supported and _pressure <= delay
    var leader = alive.front()
    var threat = overwatch.choose(memory,leader) if leader.bounding_overwatch else null
    var spread: bool = threat!=null and under_fire and not transit
    if not transit and not arrived and waiting:
        state = State.WAITING
        reason = "遭遇优势敌军" if overwhelmed else ("成员重伤" if injured else "近距离接敌")
        if memory.request.is_empty():
            memory.request_help("推进受阻，请求火力", memory.center, board)
        if spread:
            if overwatch.fight(alive,memory.contacts.keys(),terrain,targets): return
            overwatch.deploy(alive,threat,terrain)
        else: overwatch.reset()
        for u in alive:
            if spread: overwatch.combat_intent(u,Role.COVER,targets.get(u),terrain)
            else: u.apply_intent(Intent.new(Role.COVER, targets.get(u), true))
        return

    var marching: bool = leader.bounding_overwatch and order.task in [Task.ASSAULT,Task.RECON,Task.MOVE]
    if marching and not arrived and threat!=null:
        var closing: bool = not under_fire or overwatch.contact!=null
        if order.task == Task.MOVE:
            # 明确的前往命令只对途中的威胁交替接近，进入射程后继续赶往原落点。
            var path: Vector3 = leader.destination-leader.position
            var toward: Vector3 = threat.position-leader.position
            closing = not under_fire and toward.length()<=path.length() and path.normalized().dot(toward.normalized())>.7
            if closing and board.region_path(board.at(leader.position),order.region).is_empty():
                closing = false
        if closing:
            state = State.ENGAGING
            overwatch.engage(alive,threat,terrain,delta,targets,memory.contacts.keys())
            return
    if not spread: overwatch.reset()
    if not transit and not squad.profile.air and not under_fire and _regroup(alive, terrain, delta):
        return
    _rally = Vector3.INF
    if marching and (transit or memory.contacts.is_empty()) and leader.position.distance_to(leader.destination)>3.5:
        state = State.MOVING
        overwatch.follow(leader,alive,leader.destination,terrain)
        return
    if order.task == Task.REGROUP:
        state = State.REGROUPING
    elif under_fire:
        state = State.ENGAGING
    elif not arrived:
        state = State.MOVING
    elif order.task in [Task.ASSAULT, Task.GUARD]:
        state = State.DEFENDING if board.owners[order.region] == squad.team else State.SECURING
    else:
        state = State.WORKING

    if order.task == Task.GATHER and arrived and board.owners[order.region] != squad.team:
        reason = "尚未独占地区"
    _rotation = _rotation + delta if under_fire else 0.0
    var shooters := alive.filter(func(u): return targets.has(u))
    var cover_unit = null
    if not transit and not arrived and not shooters.is_empty() and alive.size() > 1:
        if order.stance != Stance.AGGRESSIVE and not squad.profile.air:
            # Rotate even if only one member can shoot, so that member
            # also gets an advance window.
            var cycle := maxi(2, shooters.size())
            var turn := floori(_rotation / 1.75) % cycle
            if turn < shooters.size(): cover_unit = shooters[turn]
    if spread:
        if overwatch.fight(alive,memory.contacts.keys(),terrain,targets,false,cover_unit): return
        overwatch.deploy(alive,threat,terrain)
    for u in alive:
        var role := Role.ADVANCE
        if u == cover_unit:
            role = Role.COVER
        elif not transit and u.position.distance_to(u.destination) < .45:
            role = Role.HOLD
        if spread:
            overwatch.combat_intent(u,role,targets.get(u),terrain)
            continue
        var use_cover := role != Role.ADVANCE and under_fire
        u.apply_intent(Intent.new(role, targets.get(u), use_cover))

func _regroup(alive: Array, terrain, delta: float) -> bool:
    _rally_cooldown = maxf(0, _rally_cooldown - delta)
    if _rally.is_finite():
        _rally_time += delta
        if memory.spread < 2.5 or _rally_time >= 6.0:
            _rally_cooldown = 5.0
            return false
    elif memory.spread > 5.0 and _rally_cooldown <= 0:
        _rally_time = 0
        _rally = memory.center
        if not terrain.clear(_rally):
            _rally = alive[0].position
        for u in alive:
            if terrain.route(u.position, _rally).is_empty():
                _rally = Vector3.INF
                _rally_cooldown = 5.0
                return false
    else:
        return false
    state = State.REGROUPING
    reason = "队形拉散"
    for u in alive:
        if u.position.distance_to(_rally) < 1.6:
            u.apply_intent(Intent.new(Role.HOLD))
        else:
            u.apply_intent(Intent.new(Role.RALLY, null, false, _rally))
    return true
