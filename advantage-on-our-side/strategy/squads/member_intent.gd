extends RefCounted
## 描述成员当前的战术分工、关注目标和临时路点，保留单位原有的命令落点。

# Short-lived coordination hints. The order's final slot stays on the unit.
enum Role { ADVANCE, COVER, HOLD, RALLY, WITHDRAW, FOLLOW }
const LABELS = ["推进", "掩护", "警戒", "集结", "撤退", "跟随"]
enum Aid { NONE, WAIT, TREAT, RECEIVE, SELF }
var aid := Aid.NONE
var role: Role
var focus: Node3D
var scan_direction := Vector3.ZERO
var watch_point := Vector3.INF
var waypoint: Vector3
var seek_cover: bool
var preaim := false
var patrol := false
var pace := false
var flanking := false
var hold_fire_position := false

func _init(action: Role, target: Node3D = null, cover := false, point := Vector3.INF):
    role = action
    focus = target
    if target: watch_point = target.position
    seek_cover = cover
    waypoint = point

func holds() -> bool:
    return role==Role.HOLD or (role==Role.COVER and not waypoint.is_finite())
