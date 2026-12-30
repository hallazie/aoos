@tool
extends MeshInstance3D
## 根据场地尺寸和双方出生线绘制演示战场，计算中线并提供边界检查和位置约束。

## Playable size in metres, along the X and Z axes.
@export var field_size := Vector2(25.2,13.2):
    set(value):
        field_size=value.max(Vector2(2,2))
        if is_node_ready(): _refresh()

var axis := Vector3.RIGHT
var midpoint := Vector3.ZERO
var _previous := []
var bounds: Rect2

func _validate_property(property):
    if property.name=="mesh": property.usage=PROPERTY_USAGE_NONE

func _ready():
    set_process(Engine.is_editor_hint())
    _refresh()

func _process(_dt):
    _refresh()

func _refresh():
    var a=get_node_or_null("../SpawnA")
    var b=get_node_or_null("../SpawnB")
    if not a or not b: return
    var layout=[position,field_size,a.transform,b.transform,a.width,b.width]
    if layout==_previous: return
    _previous=layout
    var center=position.slide(Vector3.UP)
    bounds=Rect2(Vector2(center.x,center.z)-field_size*.5,field_size)
    midpoint=(a.point(0)+b.point(0))*.5
    axis=(b.point(0)-a.point(0)).normalized()
    if axis.is_zero_approx(): axis=Vector3.RIGHT
    var board=BoxMesh.new()
    board.size=Vector3(field_size.x,.48,field_size.y)
    var mat=ShaderMaterial.new()
    mat.shader=preload("res://shaders/battlefield.gdshader")
    mat.set_shader_parameter("front",Vector2(axis.x,axis.z))
    mat.set_shader_parameter("midpoint",Vector2(midpoint.x-center.x,midpoint.z-center.z))
    mat.set_shader_parameter("field_size",field_size)
    board.material=mat
    mesh=board
    if Engine.is_editor_hint(): update_configuration_warnings()

func distance_to_line(p: Vector3) -> float:
    return (p-midpoint).dot(axis)

func inside(p: Vector3) -> bool:
    return bounds.has_point(Vector2(p.x,p.z))

func constrain(p: Vector3) -> Vector3:
    var q=Vector2(p.x,p.z).clamp(bounds.position,bounds.end)
    return Vector3(q.x,0,q.y)

func _get_configuration_warnings():
    var warnings=PackedStringArray()
    if _previous.is_empty(): return warnings
    for spawn in [get_node("../SpawnA"),get_node("../SpawnB")]:
        for f in [-.5,.5]:
            var p=spawn.point(f)
            if not inside(p) or distance_to_line(p)*distance_to_line(spawn.point(0))<=0:
                warnings.append(str(spawn.name," 超出战场或跨过中线，请移动出生点或缩短宽度。"))
                break
    return warnings
