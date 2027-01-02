extends RefCounted
## 按行军纵深确定前哨和后卫，中段按所在侧分配从前到后的警戒方向。

var _forward := Vector3.ZERO
var _offsets := {}
var _remaining := {}
var _rng := RandomNumberGenerator.new()

func reset():
    _forward = Vector3.ZERO
    _offsets.clear()
    _remaining.clear()

func _heading(leader) -> Vector3:
    var goal: Vector3 = leader.intent.waypoint if leader.intent.waypoint.is_finite() else leader.destination
    for corner in leader.movement.path:
        if leader.position.distance_to(corner)>.1:
            goal = corner
            break
    if goal.is_finite():
        var toward: Vector3 = (goal-leader.position).slide(Vector3.UP)
        if toward.length()>.1: return toward.normalized()
    return _forward if not _forward.is_zero_approx() else Vector3.FORWARD

func update(alive: Array, center: Vector3, delta: float, patrol := false):
    if alive.is_empty() or not alive.front().bounding_overwatch: return
    _forward = _heading(alive.front())
    if patrol:
        for u in alive:
            u.intent.patrol = true
            u.intent.scan_direction = _forward
        return
    var line := alive.duplicate()
    line.sort_custom(func(a,b): return _forward.dot(a.position-center)>_forward.dot(b.position-center))
    var front = line.pop_front()
    front.intent.scan_direction = _forward
    if not line.is_empty():
        var rear = line.pop_back()
        rear.intent.scan_direction = -_forward
    if line.size()!=_remaining.size():
        _remaining.clear()
        _offsets.clear()
    for u in _remaining.keys():
        if u not in line:
            _remaining.erase(u)
            _offsets.erase(u)
    if line.is_empty(): return

    # 两侧各自沿纵深从斜前方过渡到斜后方。分侧时优先照顾实际横向位置。
    var right := _forward.cross(Vector3.UP)
    var lateral := line.duplicate()
    lateral.sort_custom(func(a,b): return right.dot(a.position-center)>right.dot(b.position-center))
    var split := ceili(line.size()*.5)
    if line.size()>1 and line.size()%2 and right.dot(lateral[split-1].position-center)<0.: split -= 1
    var ranks := [0,0]
    var changed := false
    for i in line.size():
        var u = line[i]
        var side := 0 if lateral.find(u)<split else 1
        var count := split if side==0 else line.size()-split
        ranks[side] += 1
        var angle: float = PI*ranks[side]/(count+1)
        if not _remaining.has(u):
            _remaining[u] = 2.2+.35*i
            _offsets[u] = 0.
        _remaining[u] -= delta
        if not changed and _remaining[u]<=0.:
            # 只有一名侧卫时轮看两侧，其余情况在本扇区内小幅扫视。
            if line.size()==1:
                _offsets[u] = PI-_offsets[u]
            else:
                _offsets[u] = deg_to_rad(_rng.randf_range(8.,15.))*(-1. if _offsets[u]>0. else 1.)
            _remaining[u] = _rng.randf_range(2.2,3.8)
            changed = true
        u.intent.scan_direction = _forward.rotated(Vector3.UP,angle*(1. if side else -1.)+_offsets[u])
