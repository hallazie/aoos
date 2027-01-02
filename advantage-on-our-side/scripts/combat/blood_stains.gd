extends MultiMeshInstance3D
## 合批投影战场内的血迹，按撞击方向铺展，沿墙面下淌并逐渐变暗。

const DRY_SECONDS := 12.
var elapsed := 0.
var dry_at := 0.
var material := ShaderMaterial.new()

static func for_arena(arena: Node):
    var batch := arena.get_node_or_null("BloodStains")
    if not batch:
        batch = new()
        batch.name = "BloodStains"
        arena.add_child(batch)
    return batch

func _init():
    top_level = true
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    material.shader = preload("res://shaders/blood_stains.gdshader")
    material.set_shader_parameter("dry_seconds",DRY_SECONDS)
    var volume := BoxMesh.new()
    volume.material = material
    multimesh = MultiMesh.new()
    multimesh.transform_format = MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data = true
    multimesh.mesh = volume
    multimesh.instance_count = 256
    multimesh.visible_instance_count = 0
    set_process(false)

func splash(point: Vector3, normal: Vector3, velocity: Vector3, radius: float):
    var tangent := velocity.slide(normal)
    var grazing := tangent.length()/maxf(.001,velocity.length())
    if tangent.is_zero_approx():
        tangent = Vector3.RIGHT if absf(normal.x)<.9 else Vector3.FORWARD
        tangent = tangent.slide(normal)
    var size := radius*4.0
    var along := tangent.normalized()*size*(1.+grazing)
    deposit(point,along,normal,size)

func deposit(point: Vector3, along: Vector3, normal := Vector3.UP, width := 0.):
    var index := multimesh.visible_instance_count
    if index==multimesh.instance_count:
        # 改变容量会清空实例，只在扩容时整体复制。
        var data := multimesh.buffer
        data.resize(index*2*16) # 3×4 变换矩阵和 4 个自定义分量
        multimesh.instance_count = index*2
        multimesh.buffer = data
    var across := normal.cross(along).normalized()*(width if width>0. else along.length()*.58)
    # 沿法线包住碰撞面附近的装饰凸起，着色器只在深度缓冲中的实际表面着色。
    var depth := .045 if normal.y>.95 else .145
    var basis := Basis(along*2.,across*2.,normal*depth*2.)
    var down := basis.inverse()*Vector3.DOWN*across.length()*2.
    multimesh.set_instance_transform(index,Transform3D(basis,point))
    multimesh.set_instance_custom_data(index,Color(elapsed,index%137,down.x,down.y))
    multimesh.visible_instance_count = index+1
    dry_at = elapsed+DRY_SECONDS
    set_process(true)

func _process(delta: float):
    elapsed = minf(elapsed+delta,dry_at)
    material.set_shader_parameter("elapsed",elapsed)
    if elapsed>=dry_at: set_process(false)
