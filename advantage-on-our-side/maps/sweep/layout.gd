extends RefCounted
## 描述清剿场地边界、集结区、守卫哨位和巡逻路线。建筑内部不参与寻路。

const SIZE = Vector2(54,46)
const DEPLOYMENT = [[Vector2(-21,18)],[Vector2(21,-18)]]
const POSTS = [Vector3(-13,0,9),Vector3(-13,0,-9),Vector3(-5,0,-19),
    Vector3(13,0,-12),Vector3(21,0,3),Vector3(8,0,17)]
# 首个路点为队长出生点，双人组在东侧留出跟随位。
const PATROLS = [
    { "size":1, "route":[Vector3(-24,0,-10),Vector3(-24,0,-21),Vector3(-5,0,-21)] },
    { "size":1, "route":[Vector3(3,0,14),Vector3(3,0,8),Vector3(7,0,3),Vector3(7,0,17)] },
    { "size":2, "route":[Vector3(20,0,-19),Vector3(9,0,-12),Vector3(-3,0,-12),Vector3(8,0,-21)] },
    { "size":2, "route":[Vector3(18,0,10),Vector3(25,0,18),Vector3(25,0,-1),Vector3(15,0,3)] },
]
const OBJECTIVE = 0
const HOME = 0
const LINKS = []
const CENTERS = [Vector2(-18,16)]
var polygons = [PackedVector2Array([-SIZE*.5,Vector2(27,-23),SIZE*.5,Vector2(-27,23)])]
