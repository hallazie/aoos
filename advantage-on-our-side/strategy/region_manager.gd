extends RefCounted
## 查询单位所在区域和区域间路径，更新控制权与占领进度，并计算集结位置。

const NEUTRAL = -1
const CONTESTED = -2
var map
var owners := []
var capture_seconds := 3.0
var progress := []
var claimants := []
var connections := []
var gates := {}
var stock := []
var intel := [{}, {}]

func _init(layout):
    map = layout
    for i in map.polygons.size():
        owners.append(NEUTRAL)
        stock.append(4)
        progress.append(0.0)
        claimants.append(NEUTRAL)
    for link in layout.LINKS:
        var gate = link[4] if link.size() > 4 else ""
        if gate: gates[gate] = true
        connections.append({"a":link[0],"b":link[1],"point":Vector3(link[2],0,link[3]),"gate":gate})

func neighbors(zone: int) -> Array:
    var result := []
    for link in connections:
        if link.gate and not gates[link.gate]: continue
        if link.a == zone: result.append(link.b)
        if link.b == zone: result.append(link.a)
    return result

func region_path(start: int, goal: int) -> Array:
    if start < 0 or goal < 0 or start >= owners.size() or goal >= owners.size(): return []
    var queue := [start]
    var paths := {}
    paths[start] = [start]
    while not queue.is_empty():
        var current = queue.pop_front()
        if current == goal: return paths[current]
        for zone in neighbors(current):
            if paths.has(zone): continue
            paths[zone] = paths[current] + [zone]
            queue.append(zone)
    return []

func at(p: Vector3) -> int:
    for i in map.polygons.size():
        if Geometry2D.is_point_in_polygon(Vector2(p.x,p.z), map.polygons[i]):
            return i
    return -1

func center(i: int) -> Vector3:
    var p = map.CENTERS[i]
    return Vector3(p.x,0,p.y)

func update(units, delta := 0.0, initial := false):
    var presence := []
    presence.resize(owners.size())
    presence.fill(0)
    for u in units:
        if u.dead or not u.can_capture or u.elevation > 0: continue
        var i := at(u.position)
        if i >= 0: presence[i] |= 1 << u.team
    for i in owners.size():
        var side: int = [NEUTRAL,0,1,CONTESTED][presence[i]]
        if side < 0:
            owners[i] = side
            claimants[i] = NEUTRAL
            progress[i] = 0.0
            continue
        if claimants[i] != side:
            claimants[i] = side
            progress[i] = 0.0
        progress[i] = 1.0 if initial else minf(1.0, progress[i] + delta/capture_seconds)
        owners[i] = side if progress[i] >= 1.0 else NEUTRAL

# Find a clear formation point within the polygon, avoiding parked cars.
func rally(i: int, offset: Vector3, terrain) -> Vector3:
    var origin := center(i)
    for n in 64:
        var p := origin + offset + Vector3.RIGHT.rotated(Vector3.UP,n*2.4)*sqrt(n)*.7
        if at(p) == i and terrain.clear(p): return p
    return origin
