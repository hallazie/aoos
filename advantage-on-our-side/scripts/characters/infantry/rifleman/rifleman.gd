extends "res://scripts/characters/infantry/infantry_unit.gd"
## 将步枪兵骨骼上的步枪和枪口节点绑定到步兵基类的武器接口。

func _ready():
    mounted_weapon = $Skeleton3D/Grip/Rifle
    muzzle = mounted_weapon.get_node("Muzzle")
    super()
