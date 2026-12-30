extends RefCounted
## 定义工业园区的区域布局、任务目标和小队部署点，计算出生点与区域标签位置。

const OBJECTIVE = 2
const HOME = 0
# 按编制顺序设置小队集结点。守卫驻装配间、装卸区，巡逻队驻设备区。
const DEPLOYMENT = [
    [Vector2(-29,-6),Vector2(-32,1),Vector2(-28,8)],
    [Vector2(16,-14),Vector2(16,0),Vector2(15.2,14)]
]
const RECON = [1,3]
const SUPPLY = [7,9]

const NAMES = ["西入口","仓库","控制室","装配间","物流口","中庭","装卸区","货柜场","动力站","设备区","东入口"]
const CENTERS = [Vector2(-30,0),Vector2(-16,-14),Vector2(0,-14),Vector2(16,-14),
    Vector2(-16,0),Vector2.ZERO,Vector2(16,0),Vector2(-16,14),Vector2(0,14),Vector2(16,14),Vector2(30,0)]
# Region pair, passage center, optional shutter ID. The warehouse and
# control room share a wall but have no direct connection.
const LINKS = [
    [0,4,-24,0],[0,7,-24,14],[1,4,-16,-7],[2,5,0,-7,"G"],[2,3,8,-14,"H"],
    [3,6,16,-7],[4,5,-8,0],[5,6,8,0],[4,7,-16,7],[5,8,0,7],
    [6,9,16,7],[6,10,24,0],[9,10,24,14]
]
var polygons := []

func _init():
    _area(-36,-21,-24,21)
    for z in [-21,-7,7]:
        for x in [-24,-8,8]: _area(x,z,x+16,z+14)
    _area(24,-21,36,21)

func _area(x,z,right,bottom):
    polygons.append(PackedVector2Array([Vector2(x,z),Vector2(right,z),Vector2(right,bottom),Vector2(x,bottom)]))

func label_point(zone: int, point: Vector3) -> Vector3:
    if zone in [0,10]: point.z = -11.0
    if zone in [3,6,9]: point.z += 4.0
    return point
