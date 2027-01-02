extends RefCounted
## 小队的虚拟队长。只使用成员上报的敌情，以在任队长为中心，统一规划掩体、射击位置和跃进落点。

const RADIUS := 8.0
const SPACING := 2.1
var leader
var anchor := Vector3.ZERO
var lateral := Vector3.ZERO
var goals := {}
var _lanes := {}
var _cover := []
var _rear := {}

func reset():
    leader = null
    goals.clear()
    _lanes.clear()
    _cover.clear()
    _rear.clear()

# 健康比例相同的先锋仍可轮换，其他成员按顺位逐步后撤。
func _rear_ranks(alive: Array) -> Dictionary:
    var ranks := {}
    var lead = alive.front()
    for u in alive:
        if u.health*lead.max_health < lead.health*u.max_health:
            ranks[u] = minf(4.,1.4+.65*ranks.size())
    return ranks

func needs_plan(alive: Array) -> bool:
    return leader!=alive.front() or goals.size()!=alive.size() or _rear!=_rear_ranks(alive)

func in_rear(u) -> bool:
    return _rear.has(u)

func choose(memory, current, lead):
    var closest = null
    var best: float = lead.sight_range
    for enemy in memory.contacts:
        var distance: float = lead.position.distance_to(enemy.position)
        if distance>lead.sight_range: continue
        if enemy==current: return enemy
        if distance<=best:
            best = distance
            closest = enemy
    return closest

# 每次换组更新一次横向分工，按现有左右顺序展开，避免队员反复交叉换边。
func prepare(alive: Array, enemy, terrain):
    leader = alive.front()
    _rear = _rear_ranks(alive)
    anchor = leader.position
    lateral = anchor.direction_to(enemy.position).cross(Vector3.UP).normalized()
    if lateral.is_zero_approx(): lateral = Vector3.RIGHT
    _cover = terrain.slots.filter(func(slot):
        return anchor.distance_to(slot.origin)<=minf(RADIUS,leader.sight_range) and anchor.distance_to(slot.peek)<=RADIUS)
    var line := alive.duplicate()
    line.sort_custom(func(a,b): return lateral.dot(a.position)<lateral.dot(b.position))
    _lanes.clear()
    for i in line.size():
        _lanes[line[i]] = clampf((i-(line.size()-1)*.5)*SPACING,-5.,5.)
    for u in goals.keys():
        if u not in alive: goals.erase(u)
    for u in alive:
        var slot = terrain.assignments.get(u)
        if slot!=null: goals[u] = slot.origin

# 同时检查隐蔽点和探身点。前后排即使距离够远，重叠的枪线也应降权。
func _cost(u, point: Vector3, terrain) -> float:
    if point.distance_to(anchor)>RADIUS: return INF
    if in_rear(u) and lateral.cross(Vector3.UP).dot(point-anchor)<_rear[u]-.05: return INF
    var score := absf(lateral.dot(point-anchor)-_lanes[u])*.55
    for other in goals:
        if other==u: continue
        var slot = terrain.assignments.get(other)
        var offset: Vector3 = point-goals[other]
        var spacing := offset.length()
        if slot!=null: spacing = minf(spacing,point.distance_to(slot.peek))
        if spacing<1.5: return INF
        score += maxf(0.,SPACING-spacing)*4.
        score += maxf(0.,1.6-absf(lateral.dot(offset)))*1.8
    return score

# 直达掩位才能交给 step 移动；探身点要能观察到目标，推进组还要缩短敌我距离。
func _cover_slot(u,enemy,advance: bool,terrain):
    var best = null
    var score := INF
    var firing := false
    var current: float = u.position.distance_to(enemy.position)
    var limit := 7.0 if advance else 4.0
    var occupied := {}
    for other in goals:
        if other!=u and terrain.assignments.has(other): occupied[terrain.assignments[other].source] = true
    for slot in _cover:
        if slot.user!=null and slot.user!=u: continue
        if occupied.has(slot.source): continue
        var travel: float = u.position.distance_to(slot.origin)
        if travel>limit: continue
        var distance: float = slot.origin.distance_to(enemy.position)
        if advance and distance>current-1.: continue
        if not terrain.walkable(u.position,slot.origin) or not terrain.usable(u,slot,enemy): continue
        if not u.clear_shot(slot.peek+Vector3.UP*u.eye_height,enemy.get_aim_point()): continue
        var spacing := maxf(_cost(u,slot.origin,terrain),_cost(u,slot.peek,terrain))
        var cost := travel + (distance-current)*(.65 if advance else .15) + spacing
        var can_fire: bool = terrain.firing_slot(u,slot,enemy)
        if cost<INF and ((can_fire and not firing) or (can_fire==firing and cost<score)):
            firing = can_fire
            best = slot
            score = cost
    return best

func plan(u, enemy, terrain, advance: bool) -> Vector3:
    var slot = _cover_slot(u,enemy,advance,terrain)
    if slot!=null:
        u.occupy_cover(slot)
        goals[u] = slot.origin
    else:
        u.release_cover()
        goals[u] = _open_point(u,enemy,terrain,advance)
    return goals[u]

func _open_point(u, enemy, terrain, advance: bool) -> Vector3:
    var start: Vector3 = u.position
    var limit := 4. if advance else 3.5
    var route: Array = terrain.route(start,enemy.position) if advance else []
    var base := start
    if not route.is_empty(): base = start.move_toward(route.front(),limit)
    # 转角前按原导航路径通过，不能因横向间距而放弃绕行。
    if route.size()>1 and base.distance_to(route.front())<.05 and base.distance_to(anchor)<=RADIUS:
        return base
    var best := INF
    var goal := start
    # 宽路横向展开，狭窄处缩小步幅。绝不穿墙去占理论上的理想位置。
    var rows := [base,start.lerp(base,.55)] if advance else [start,start+lateral.cross(Vector3.UP)*1.8]
    if in_rear(u):
        var rear := lateral.cross(Vector3.UP)
        var target: Vector3 = anchor+rear*_rear[u]+lateral*_lanes[u]
        rows = [target,target+rear,start]
    for row in rows:
        for shift in [0.,1.1,-1.1,2.2,-2.2,3.4,-3.4]:
            var point: Vector3 = row+lateral*shift
            if not in_rear(u): point = start.move_toward(point,limit)
            if advance and (point-start).dot(base-start)<.55*start.distance_squared_to(base): continue
            if not terrain.clear(point): continue
            var score := _cost(u,point,terrain)
            if score==INF: continue
            if not terrain.walkable(start,point):
                if not in_rear(u) or terrain.route(start,point).is_empty(): continue
            if in_rear(u):
                score += point.distance_to(rows.front())
            elif advance:
                score += point.distance_to(base)*.55 + point.distance_to(enemy.position)*.7
            else:
                score += point.distance_to(start)*.2
            if not u.clear_shot(point+Vector3.UP*u.eye_height,enemy.get_aim_point()): score += 3.
            if score<best:
                best = score
                goal = point
        if not advance and best<2.: break
    if best==INF:
        # 超出队长半径时沿导航路线回收；瓶颈内优先保证队伍仍能通过。
        if start.distance_to(anchor)>RADIUS:
            var back: Array = terrain.route(start,anchor)
            if not back.is_empty(): return start.move_toward(back.front(),limit)
        if base.distance_to(anchor)<=RADIUS: return base
    return goal
