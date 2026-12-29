extends RefCounted
## One per actor. A missing ground service selects unobstructed movement.
var path: Array = []
var blocked := false
var revision := -1
var _blocked_goal := Vector3.INF

func reset():
    path.clear()
    blocked = false

func advance(actor: Node3D, goal: Vector3, distance: float, terrain, neighbors: Array) -> Vector3:
    var position := actor.position
    if not terrain: return position.move_toward(goal, distance)
    if revision != terrain.revision:
        revision = terrain.revision
        path.clear()
        blocked = false
    if blocked and _blocked_goal.is_equal_approx(goal): return position
    if path.is_empty() or path.back().distance_to(goal)>.3:
        path=terrain.route(position,goal)
        blocked = path.is_empty()
        _blocked_goal = goal
    while not path.is_empty() and position.distance_to(path[0])<.03:
        path.pop_front()
    if path.is_empty(): return position
    if not terrain.walkable(position,path[0]):
        path.clear()
        return position
    var step:=position.move_toward(path[0],distance)
    var offset:=Vector3.ZERO
    for ally in neighbors:
        if ally==actor or ally.team!=actor.team or ally.elevation!=actor.elevation: continue
        var diff: Vector3=position-ally.position
        if diff.length()<.84: offset+=diff.normalized()*(.84-diff.length())
    var candidate:=step+offset.limit_length(.45)*distance
    if terrain.clear(candidate) and terrain.walkable(position,candidate) and terrain.walkable(candidate,path[0]): return candidate
    return step
