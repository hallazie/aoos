extends RefCounted
## 描述成员当前的战术分工、关注目标和临时路点，保留单位原有的命令落点。

# Short-lived coordination hints. The order's final slot stays on the unit.
enum Role { ADVANCE, COVER, HOLD, RALLY, WITHDRAW }
const LABELS = ["推进", "掩护", "警戒", "集结", "撤退"]
var role: Role
var focus: Node3D
var waypoint: Vector3
var seek_cover: bool

func _init(action: Role, target: Node3D = null, cover := false, point := Vector3.INF):
    role = action
    focus = target
    seek_cover = cover
    waypoint = point

func holds() -> bool:
    return role in [Role.COVER, Role.HOLD]
