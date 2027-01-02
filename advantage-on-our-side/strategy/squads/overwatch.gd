extends RefCounted
## 组织 SWAT 行军跟随与接敌跃进。每段落点只分配一次，队员到位或超时后转为掩护。

const Intent = preload("res://strategy/squads/member_intent.gd")
const Role = Intent.Role
const Firefight = preload("res://strategy/squads/firefight.gd")
var captain := preload("res://strategy/squads/squad_captain.gd").new()
var contact
var moving := {}
var _remaining := {}
var support := []
var handoffs := 0
var _nearby
var _deploying := {}

func reset():
    captain.reset()
    _nearby = null
    _deploying.clear()
    contact = null
    moving.clear()
    _remaining.clear()
    support.clear()
    handoffs = 0

# 在路线拐角收拢队形，跟随队长所在的通道，避免横向偏移落进建筑。
func follow(leader, alive: Array, goal: Vector3, terrain, column := false):
    var forward: Vector3 = (goal-leader.position).normalized()
    if not leader.movement.path.is_empty():
        forward = leader.position.direction_to(leader.movement.path.front())
    var lateral := forward.cross(Vector3.UP)
    var wait := false
    for i in range(1,alive.size()):
        var u = alive[i]
        var row := ceili(i*.5)
        var depth := 1.1*row + (.45 if i%2==0 else 0.)
        var offset := lateral*(1. if i%2 else -1.) - forward*depth
        if column: offset = -forward*1.4*i
        var point: Vector3 = leader.position+offset
        if not terrain.clear(point) or not terrain.walkable(leader.position,point):
            point = leader.position
        if u.position.distance_to(leader.position)>6.: wait = true
        if u.position.distance_to(point)<.55:
            u.apply_intent(Intent.new(Role.HOLD))
        else:
            u.apply_intent(Intent.new(Role.FOLLOW,null,false,point))
    var next := goal if not leader.destination.is_equal_approx(goal) else Vector3.INF
    leader.apply_intent(Intent.new(Role.HOLD if wait else Role.ADVANCE,null,false,next))

func choose(memory, leader):
    return captain.choose(memory,contact if contact!=null else _nearby,leader)

# 近距离突然接敌时先横向展开一次，之后仍由原命令控制轮换、压制和推进。
func deploy(alive: Array, enemy, terrain):
    if _nearby==enemy and not captain.needs_plan(alive):
        if captain.leader.position.distance_to(captain.anchor)>2.:
            captain.prepare(alive,enemy,terrain)
            for u in alive:
                if captain.in_rear(u): _deploying[u] = captain.plan(u,enemy,terrain,false)
        return
    reset()
    _nearby = enemy
    captain.prepare(alive,enemy,terrain)
    for u in alive:
        _deploying[u] = captain.plan(u,enemy,terrain,false)

func combat_intent(u,role,focus,terrain):
    if captain.in_rear(u): role = Role.COVER
    var slot = terrain.assignments.get(u)
    var point: Vector3 = _deploying.get(u,Vector3.INF)
    if point.is_finite():
        var ready: bool = slot.phase!="approach" if slot!=null else u.position.distance_to(point)<.35
        if ready or u.path_blocked:
            _deploying.erase(u)
            point = Vector3.INF
    var keep: bool = slot!=null and (point.is_finite() or role!=Role.ADVANCE)
    if role==Role.HOLD and point.is_finite(): role = Role.COVER
    u.apply_intent(Intent.new(role,focus if focus!=null else _nearby,keep,point))

func fight(alive: Array,contacts: Array,terrain,targets: Dictionary,hold_all := true,cover_unit = null) -> bool:
    if not Firefight.plan(alive,contacts,terrain,targets,hold_all,cover_unit): return false
    moving.clear()
    _remaining.clear()
    support = alive.filter(func(u): return not u.intent.flanking)
    captain.reset()
    _nearby = null
    _deploying.clear()
    return true

func engage(alive: Array, enemy, terrain, delta: float, targets: Dictionary, contacts: Array = []):
    if contacts.is_empty(): contacts = [enemy]
    # 首轮跃进已开始时先完成交接，避免前组尚未进入掩体就被新分工撤回。
    if (moving.is_empty() or handoffs>0 or contact!=enemy) and fight(alive,contacts,terrain,targets):
        contact = enemy
        return
    if not is_instance_valid(contact) or contact!=enemy or captain.needs_plan(alive):
        reset()
        contact = enemy
        captain.prepare(alive,enemy,terrain)
        var solo: bool = alive.size()==1 or captain.in_rear(alive[1])
        for i in alive.size():
            var u = alive[i]
            if not captain.in_rear(u) and (i%2==1 or solo):
                _advance(u,terrain)
            else:
                support.append(u)
        for u in support: _plan_bound(u,terrain,false)
        delta = 0. # 刚下达的落点不扣除上一段模拟时间。
    var expired := []
    for u in _remaining.keys():
        var slot = terrain.assignments.get(u)
        var ready: bool = slot!=null and slot.phase!="approach"
        if slot==null:
            var tolerance := .03 if moving.has(u) else .35
            ready = u.position.distance_to(captain.goals[u])<=tolerance or u.path_blocked
        if not ready:
            _remaining[u] -= delta
            if _remaining[u]>0.: continue
            u.release_cover()
            expired.append(u)
        _remaining.erase(u)
        moving.erase(u)
        captain.goals[u] = u.position
    for u in alive:
        if not moving.has(u):
            var slot = terrain.assignments.get(u)
            var order := Intent.new(Role.COVER,targets.get(u,enemy),slot!=null)
            if slot==null and _remaining.has(u):
                order.waypoint = captain.goals[u]
            order.preaim = slot!=null and not moving.is_empty()
            u.apply_intent(order)
    if not _remaining.is_empty(): return
    # 等待现有掩护组落位；已能射击的成员继续压制，缺员时由幸存者补位。
    var next := []
    for u in alive:
        var slot = terrain.assignments.get(u)
        if captain.in_rear(u) or u in expired: continue
        var firing_point: Vector3 = slot.peek if slot!=null else u.position
        var separated: bool = u.position.distance_to(alive.front().position)>captain.RADIUS
        if separated or not targets.has(u) or not u.can_attack_from(firing_point,targets[u]):
            next.append(u)
    if next.is_empty(): return
    var group := next.filter(func(u): return u in support)
    if group.is_empty(): group = next
    group.resize(mini(group.size(),ceili(alive.size()*.5)))
    support = alive.filter(func(u): return u not in group)
    handoffs += 1
    captain.prepare(alive,enemy,terrain)
    for u in group: _advance(u,terrain)
    for u in support:
        if captain.in_rear(u) and u not in expired: _plan_bound(u,terrain,false)
        if terrain.assignments.has(u): u.intent.preaim = true

func _plan_bound(u,terrain,advance: bool) -> Vector3:
    _remaining[u] = randf_range(2.,3.)
    return captain.plan(u,contact,terrain,advance)

func _advance(u,terrain):
    var goal := _plan_bound(u,terrain,true)
    moving[u] = goal
    u.apply_intent(Intent.new(Role.ADVANCE,contact,terrain.assignments.has(u),goal))
