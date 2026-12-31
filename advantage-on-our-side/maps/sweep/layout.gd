extends RefCounted
## 描述清剿场地边界、集结区和分散的守卫哨位。建筑内部不参与寻路。

const SIZE = Vector2(54,46)
const DEPLOYMENT = [[Vector2(-21,18)],[Vector2(21,-18)]]
const POSTS = [Vector3(-13,0,9),Vector3(-13,0,-9),Vector3(-5,0,-19),
    Vector3(13,0,-12),Vector3(21,0,3),Vector3(8,0,17)]
const OBJECTIVE = 0
const HOME = 0
const LINKS = []
const CENTERS = [Vector2(-18,16)]
var polygons = [PackedVector2Array([-SIZE*.5,Vector2(27,-23),SIZE*.5,Vector2(-27,23)])]
