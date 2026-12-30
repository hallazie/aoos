extends Resource
## 保存一类小队的静态编制和双方单位预制体，部署时为每个成员创建独立实例。
class_name SquadProfile

@export var title := "突击"
@export var enemy_title := ""
@export_range(1,100) var groups := 1
@export_range(1,100) var size := 3
@export_range(0.01,100.0) var speed := 2.15
@export_range(0.01,60.0) var interval := .53
@export_range(0.01,10.0) var vision := 1.0
@export_enum("none", "scout", "medic", "supply") var skill := "none"
@export var air := false
@export var unit_scene: PackedScene
@export var enemy_scene: PackedScene

func create_unit(side: int):
    var scene := enemy_scene if side == 1 and enemy_scene else unit_scene
    var unit = scene.instantiate()
    unit.team = side
    return unit
