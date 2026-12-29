extends RefCounted

const NEUTRAL = -1
const CONTESTED = -2
var map
var owners := []
var stock := []
var intel := [{}, {}]

func _init(layout):
    map = layout
    for i in map.polygons.size():
        owners.append(NEUTRAL)
        stock.append(4)

func at(p: Vector3) -> int:
    for i in map.polygons.size():
        if Geometry2D.is_point_in_polygon(Vector2(p.x,p.z), map.polygons[i]):
            return i
    return -1

func center(i: int) -> Vector3:
    var p = map.CENTERS[i]
    return Vector3(p.x,0,p.y)

func update(units):
    var presence := []
    presence.resize(owners.size())
    presence.fill(0)
    for u in units:
        if u.dead or u.elevation > 0: continue
        var i := at(u.position)
        if i >= 0: presence[i] |= 1 << u.team
    for i in owners.size():
        owners[i] = [NEUTRAL,0,1,CONTESTED][presence[i]]

# Find a clear formation point within the polygon, avoiding parked cars.
func rally(i: int, offset: Vector3, terrain) -> Vector3:
    var origin := center(i)
    for n in 64:
        var p := origin + offset + Vector3.RIGHT.rotated(Vector3.UP,n*2.4)*sqrt(n)*.7
        if at(p) == i and terrain.clear(p): return p
    return origin
