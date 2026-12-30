extends "res://scripts/characters/tactical_unit.gd"
## 在战场 XZ 平面模拟机械单位，按飞行高度同步偏移碰撞体和武器起点。

@export var body_size := Vector3(.65,.5,1.1)
@export var barrel_length := .55

func _ready():
    super()
    var shape := CollisionShape3D.new()
    shape.shape = BoxShape3D.new()
    shape.shape.size = body_size
    shape.position.y = elevation + aim_height
    hurtbox.add_child(shape)

func _process(_dt):
    var flat := facing.slide(Vector3.UP)
    if not flat.is_zero_approx(): look_at(global_position+flat)
    if _pending:
        _pending = false
        var p := get_aim_point()
        var up := Vector3.RIGHT if absf(facing.y) > .99 else Vector3.UP
        fire_weapon(Transform3D(Basis.looking_at(facing,up),p+facing*barrel_length),p)
