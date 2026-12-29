extends RefCounted
## Planar field coordinates. Shared clearance tests for formations, steering,
## cover and paths. Boxes use local half extents including the foot radius.
var field
var boxes := []
var revision := 0
var _region: NavigationRegion3D
var _iteration := 0
var _corners := []
var _graph: AStar3D

func reset(board):
    field = board
    revision += 1
    boxes.clear()
    _corners.clear()
    _graph = null

func add_box(frame: Transform3D, half: Vector2):
    var box := AABB(Vector3(-half.x,-1,-half.y),Vector3(2*half.x,2,2*half.y))
    boxes.append({"frame":frame, "inverse":frame.affine_inverse(), "bounds":box, "half":half})

func clear(p: Vector3) -> bool:
    if not field.inside(p): return false
    for obstacle in boxes:
        var q: Vector3 = obstacle.inverse * p
        if absf(q.x)<obstacle.half.x and absf(q.z)<obstacle.half.y: return false
    return true

func walkable(a: Vector3, b: Vector3) -> bool:
    for obstacle in boxes:
        if obstacle.bounds.intersects_segment(obstacle.inverse*a,obstacle.inverse*b) != null: return false
    return true

# A conforming rectangular partition for single-level axis-aligned facilities.
# Pad edges beyond clearance so funnel corners remain walkable.
func rebuild_mesh(region: NavigationRegion3D):
    _region = region
    if not region: return
    var bounds: Rect2 = field.bounds
    var xs := [bounds.position.x,bounds.end.x]
    var zs := [bounds.position.y,bounds.end.y]
    var cuts := []
    for obstacle in boxes:
        var frame: Transform3D = obstacle.frame
        if not frame.basis.is_equal_approx(Basis.IDENTITY):
            region.navigation_mesh = null
            _region = null
            return
        var half: Vector2 = obstacle.half + Vector2.ONE*.08
        var cut := bounds.intersection(Rect2(Vector2(frame.origin.x,frame.origin.z)-half,2*half))
        if not cut.has_area(): continue
        var edge := cut.end.snapped(Vector2.ONE*.05)
        cut.position = cut.position.snapped(Vector2.ONE*.05)
        cut.end = edge
        cuts.append(cut)
        for x in [cut.position.x,cut.end.x]:
            if x not in xs: xs.append(x)
        for z in [cut.position.y,cut.end.y]:
            if z not in zs: zs.append(z)
    xs.sort()
    zs.sort()
    var mesh := NavigationMesh.new()
    mesh.cell_size = .01
    var vertices := PackedVector3Array()
    for z in zs:
        for x in xs: vertices.append(Vector3(x,0,z))
    mesh.vertices = vertices
    var w := xs.size()
    for row in zs.size()-1:
        for col in w-1:
            var center := Vector2(xs[col]+xs[col+1],zs[row]+zs[row+1])*.5
            if cuts.any(func(rect): return rect.has_point(center)): continue
            var i := row*w+col
            mesh.add_polygon(PackedInt32Array([i,i+1,i+w+1,i+w]))
    _iteration = NavigationServer3D.map_get_iteration_id(region.get_navigation_map())
    region.use_edge_connections = false
    region.navigation_mesh = mesh

func mesh_route(start: Vector3, goal: Vector3) -> Array:
    if not _region: return []
    var map := _region.get_navigation_map()
    var iteration := NavigationServer3D.map_get_iteration_id(map)
    if iteration == 0 or iteration == _iteration: return []
    var points := NavigationServer3D.map_get_path(map,_region.to_global(start),_region.to_global(goal),true)
    var result := []
    var previous := start
    for point in points:
        var p := _region.to_local(point).slide(Vector3.UP)
        if previous.distance_to(p) < .001: continue
        if not walkable(previous,p): return []
        # Keep turns but skip intermediate partition crossings on a straight run.
        var anchor: Vector3 = start if result.size() < 2 else result[-2]
        if not result.is_empty() and walkable(anchor,p):
            result[-1] = p
        else:
            result.append(p)
        previous = p
    # NavigationServer may return a partial path to the closest island.
    if previous.distance_to(goal) > .02 or not walkable(previous,goal): return []
    if not result.is_empty(): result[-1] = goal
    return result

func route(start: Vector3, goal: Vector3) -> Array:
    if walkable(start,goal): return [goal]
    var path := mesh_route(start,goal)
    if not path.is_empty(): return path
    # Commands also run while paused, before the server has synchronized
    # a new door state. The same graph supports rotated demo vehicles.
    if not _graph: _build_graph()
    var first := _corners.size()
    _attach(first,start)
    _attach(first+1,goal)
    var points := _graph.get_point_path(first,first+1)
    _graph.remove_point(first)
    _graph.remove_point(first+1)
    var result := Array(points)
    if not result.is_empty(): result.pop_front()
    return result

func _attach(id: int, p: Vector3):
    _graph.add_point(id,p)
    for i in _corners.size():
        if walkable(p,_corners[i]): _graph.connect_points(i,id)

func _build_graph():
    _graph = AStar3D.new()
    for obstacle in boxes:
        var half: Vector2 = obstacle.half + Vector2.ONE*.11
        for x in [-half.x,half.x]:
            for z in [-half.y,half.y]:
                var p: Vector3 = (obstacle.frame * Vector3(x,0,z)).slide(Vector3.UP)
                if not clear(p): continue
                _attach(_corners.size(),p)
                _corners.append(p)
