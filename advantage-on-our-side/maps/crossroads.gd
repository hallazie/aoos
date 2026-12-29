extends RefCounted

const OBJECTIVE = 2
const HOME = 0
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
