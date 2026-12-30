extends Node3D
## 管理交战演示中的可攻击目标，提供瞄准点、更新生命值并在目标被摧毁时发出信号。

const Tracer = preload("res://scripts/combat/tracer.gd")
signal died
@export_enum("A","B") var team := 0
@export_range(1,10000) var max_health := 510
@onready var health := max_health
var dead := false

func _ready():
    $Hitbox.collision_layer=Tracer.LAYER_A if team==0 else Tracer.LAYER_B
    var mat=StandardMaterial3D.new()
    mat.albedo_color=Color("a6cd53" if team==0 else "f54b41")
    $Body.material_override=mat
    $Health/Fill.material_override=mat
    _refresh()

func get_aim_point() -> Vector3:
    return global_position+Vector3.UP*.87

func take_damage(amount: int, _point := Vector3.INF, _impulse := Vector3.ZERO, _part := ""):
    if dead or amount<=0: return
    health=maxi(health-amount,0)
    _refresh()
    if health==0:
        dead=true
        $Hitbox.collision_layer=0
        $Health.hide()
        var tween=create_tween()
        tween.tween_property($Body,"scale:y",.015,.27)
        tween.parallel().tween_property($Body,"position:y",.015,.27)
        died.emit()

func _refresh():
    var fraction=float(health)/max_health
    $Health/Fill.scale.x=maxf(.001,fraction)
    $Health/Fill.position.x=(fraction-1.)*.84
