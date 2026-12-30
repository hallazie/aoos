extends RefCounted
## 定义五区行动地图的区域布局、任务目标和双方战术位置。

const OBJECTIVE = 2
const HOME = 0
# 按编制顺序排列，最后两处为机组。敌军分驻东营、北岭和南仓。
const DEPLOYMENT = [
    [Vector2(-18,-2),Vector2(-15,3),Vector2(-16,-8),Vector2(-20,8),Vector2(-23,-6),
        Vector2(-15,9),Vector2(-22,0),Vector2(-23,5),Vector2(-21,-9),Vector2(-18,5)],
    [Vector2(16,-3),Vector2(17,4),Vector2(6,-9),Vector2(5,9),Vector2(22,-7),
        Vector2(15,-9),Vector2(21,0),Vector2(15,9),Vector2(21,-4),Vector2(21,7)]
]
const RECON = [1,1]
const SUPPLY = [3,3]

# Shared vertices along every border. Coordinates are local XZ metres.
const NAMES = ["西营", "北岭", "枢纽", "南仓", "东营"]
const CENTERS = [Vector2(-19,0),Vector2(0,-9),Vector2.ZERO,Vector2(0,9),Vector2(19,0)]
const LINKS = [[0,1,-10,-7.5],[0,2,-10.5,-.5],[0,3,-11,8.25],[1,2,1,-6],[1,4,10.5,-8.25],[2,3,-1,6],[2,4,10,.5],[3,4,10,8.75]]
var polygons = [
    PackedVector2Array([Vector2(-26,-12.5),Vector2(-11,-12.5),Vector2(-9,-5),Vector2(-12,4),Vector2(-10,12.5),Vector2(-26,12.5)]),
    PackedVector2Array([Vector2(-11,-12.5),Vector2(12,-12.5),Vector2(9,-4),Vector2(1,-6),Vector2(-9,-5)]),
    PackedVector2Array([Vector2(-9,-5),Vector2(1,-6),Vector2(9,-4),Vector2(11,5),Vector2(-1,6),Vector2(-12,4)]),
    PackedVector2Array([Vector2(-12,4),Vector2(-1,6),Vector2(11,5),Vector2(9,12.5),Vector2(-10,12.5)]),
    PackedVector2Array([Vector2(12,-12.5),Vector2(26,-12.5),Vector2(26,12.5),Vector2(9,12.5),Vector2(11,5),Vector2(9,-4)])
]
