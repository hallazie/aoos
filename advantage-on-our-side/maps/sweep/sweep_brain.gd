extends "res://strategy/squads/squad_brain.gd"
## 逐片搜索可通行地面，按全队近期足迹减少折返，接敌和追击时优先处理敌情。

const GRID := 3
const MEMORY_SECONDS := 30.0
var _origin := Vector3.ZERO
var _points: Array[Vector3] = []
var _visited: Dictionary[Vector3,float] = {}
var _elapsed := 0.0
var pending: Dictionary[Vector3,bool] = {}
var waypoint := Vector3.INF
var last_seen := Vector3.INF
var scanned := 0
var medic
var kits: Array[Node3D] = []

func _collect(alive: Array, terrain):
    if medic.dead: return
    for i in range(kits.size()-1,-1,-1):
        var kit := kits[i]
        if not kit.visible and _near(alive,kit.position,terrain,8.): kit.show()
        if kit.visible and _near(alive,kit.position,terrain,2.5):
            medic.kits += 1
            kits.remove_at(i)
            kit.queue_free()

func reset():
    super.reset()
    if medic: medic.cancel()
    waypoint = Vector3.INF
    last_seen = Vector3.INF
    pending.clear()
    _points.clear()
    _visited.clear()
    _elapsed = 0.
    scanned = 0

func search(terrain):
    var rect: Rect2 = terrain.field.bounds
    _origin = Vector3(int(rect.position.x)+1,0,int(rect.position.y)+1)
    _points.clear()
    for x in range(int(_origin.x),int(rect.end.x),GRID):
        for z in range(int(_origin.z),int(rect.end.y),GRID):
            var point := Vector3(x,0,z)
            if terrain.clear(point): _points.append(point)
    _new_pass()

func _new_pass():
    pending.clear()
    for p in _points:
        if _elapsed - _visited.get(p,-INF) >= 1.: pending[p] = true

func _cell(p: Vector3) -> Vector3:
    return _origin + (p-_origin).snapped(Vector3.ONE*GRID)

func _record(alive: Array, terrain, delta: float):
    _elapsed += delta
    for p in _points:
        # 同一格每秒最多刷新一次，隔墙的点仍需另行搜索。
        if _elapsed - _visited.get(p,-INF) < 1.: continue
        if _near(alive,p,terrain,8.):
            _visited[p] = _elapsed
            if pending.erase(p): scanned += 1

func _recent(p: Vector3) -> float:
    var age: float = _elapsed - _visited.get(_cell(p),-INF)
    return maxf(0.,1.-age/MEMORY_SECONDS)

func _decide(squad, alive: Array, board, terrain, delta: float):
    if squad.order.task != Task.SWEEP:
        super._decide(squad,alive,board,terrain,delta)
        return
    _record(alive,terrain,delta)
    memory.observe(alive)
    var enemy = overwatch.choose(memory,squad.leader)
    if enemy!=null: last_seen = enemy.position
    if medic:
        _collect(alive,terrain)
        if medic.rescue(alive,terrain,not memory.contacts.is_empty(),delta):
            overwatch.reset()
            state = State.WORKING
            return
    if enemy!=null:
        state = State.ENGAGING
        overwatch.engage(alive,enemy,terrain,delta,memory.assign_targets(alive),memory.contacts.keys())
        return
    overwatch.reset()
    var leader = squad.leader
    if _near(alive,last_seen,terrain,1.5):
        last_seen = Vector3.INF
        waypoint = Vector3.INF
    state = State.MOVING
    if not last_seen.is_finite() and (not waypoint.is_finite() or _near(alive,waypoint,terrain,2.)):
        _next(leader.position,terrain)
    overwatch.follow(leader,alive,last_seen if last_seen.is_finite() else waypoint,terrain)

func _near(alive, p: Vector3, terrain, radius: float) -> bool:
    if not p.is_finite(): return false
    for u in alive:
        if u.position.distance_squared_to(p)<=radius*radius and terrain.walkable(u.position,p):
            return true
    return false

func _next(start: Vector3,terrain):
    if pending.is_empty(): _new_pass()
    waypoint = start
    var best := INF
    # 先查附近点，用直线距离下界跳过不可能更优的寻路请求。
    var candidates := pending.keys()
    candidates.sort_custom(func(a,b): return start.distance_squared_to(a)<start.distance_squared_to(b))
    for p in candidates:
        if start.distance_to(p)>=best: break
        var cost := 18.*_recent(p)
        if cost+start.distance_to(p)>=best: continue
        var path: Array = terrain.route(start,p)
        if path.is_empty():
            pending.erase(p)
            continue
        # 按实际路径长度累计重复路段的代价，保留穿过唯一出口的可能。
        var previous := start
        for corner in path:
            var length := previous.distance_to(corner)
            # 每格采两次，避免正反向的采样点恰好都落在格子边界。
            var steps := maxi(1,ceili(length*2./GRID))
            for i in steps:
                var sample := previous.lerp(corner,(i+.5)/steps)
                cost += length/steps * (1.+1.5*_recent(sample))
            previous = corner
        if cost < best:
            best = cost
            waypoint = p
