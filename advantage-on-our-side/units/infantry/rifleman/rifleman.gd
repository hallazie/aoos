extends "res://units/infantry/infantry_unit.gd"

func _ready():
    mounted_weapon = $Skeleton3D/Grip/Rifle
    muzzle = mounted_weapon.get_node("Muzzle")
    super()
