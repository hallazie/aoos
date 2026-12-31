extends Node3D
## 演示单个步枪兵的移动和射击姿态，处理演示输入并显示当前状态。

@onready var unit = $Rifleman
var camera := Camera3D.new()
var elapsed := 0.
var manual := false
var cooldown := 0.
var flash := MeshInstance3D.new()
var status := Label.new()

func _ready():
    get_viewport().msaa_3d=Viewport.MSAA_4X
    var env = Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("283942")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("fff4ef")
    env.ambient_light_energy=.38
    camera.environment=env
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    camera.size=3.4
    add_child(camera)
    camera.position=Vector3(4,2.9,-5)
    camera.look_at(Vector3(0,.73,0))
    var sun=DirectionalLight3D.new()
    add_child(sun)
    sun.rotation_degrees=Vector3(-48,148,0)
    sun.shadow_enabled=true
    sun.light_energy=.67
    var rim=DirectionalLight3D.new()
    add_child(rim)
    rim.rotation_degrees=Vector3(-28,-44,0)
    rim.light_color=Color("a1deff")
    rim.light_energy=.65
    var ground=StaticBody3D.new()
    var floor_shape=CollisionShape3D.new()
    floor_shape.shape=WorldBoundaryShape3D.new()
    ground.add_child(floor_shape)
    add_child(ground)
    var floor_mesh=MeshInstance3D.new()
    floor_mesh.mesh=PlaneMesh.new()
    floor_mesh.mesh.size=Vector2(40,40)
    floor_mesh.material_override=material("354852")
    add_child(floor_mesh)
    for i in range(-10,11):
        for axis in 2:
            var line=MeshInstance3D.new()
            line.mesh=BoxMesh.new()
            line.mesh.size=Vector3(.009,.002,22)
            line.position=Vector3(i,.001,0)
            if axis:
                line.rotation.y=PI/2
                line.position=Vector3(0,.001,i)
            line.material_override=material("465c64")
            add_child(line)
    flash.mesh=SphereMesh.new()
    flash.scale=Vector3(.17,.17,.39)
    flash.position.z=-.12
    flash.material_override=material("ffda80")
    flash.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    flash.hide()
    unit.muzzle.add_child(flash)
    unit.fired.connect(func(_pose):
        flash.show()
        get_tree().create_timer(.058).timeout.connect(flash.hide))
    status.position=Vector2(24,22)
    status.add_theme_font_size_override("font_size",19)
    add_child(status)

func material(color):
    var m=StandardMaterial3D.new()
    m.albedo_color=Color(color)
    return m

func _input(event):
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_TAB:
            manual=not manual
            elapsed=0
            unit.position=Vector3.ZERO
        if event.keycode==KEY_SPACE: unit.shoot()
    if event is InputEventMouseButton and event.pressed:
        if event.button_index==MOUSE_BUTTON_WHEEL_UP: camera.size=maxf(2.2,camera.size-.3)
        if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: camera.size=minf(9.,camera.size+.3)

func _process(dt):
    elapsed+=dt
    cooldown-=dt
    var v=Vector3.ZERO
    var aim=Vector3.FORWARD
    var raised=true
    var firing=false
    if manual:
        var x=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
        var z=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
        v=(camera.basis*Vector3(x,0,z)).slide(Vector3.UP).normalized()*2.15
        unit.position+=v*dt
        var mouse=get_viewport().get_mouse_position()
        var point=Plane(Vector3.UP,.9).intersects_ray(camera.project_ray_origin(mouse),camera.project_ray_normal(mouse))
        if point: aim=(point-unit.position).slide(Vector3.UP)
        firing=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
        status.text="MANUAL    /    WASD move    •    Mouse aim    •    Click fire    •    Tab auto"
    else:
        var t=fmod(elapsed,10.)
        raised=t>=2.
        if raised:
            var angle=(t-2.)*PI/2.
            unit.position=Vector3(sin(angle),0,cos(angle)-1)*1.37
            v=Vector3(cos(angle),0,-sin(angle))*(1.37*PI/2.)
            aim=v if t<6. else Vector3(cos(angle*2.),.09*sin(angle),-sin(angle*2.))
            firing=t>2.6
        else: unit.position=Vector3.ZERO
        status.text="AUTO    /    %s    •    Tab manual    •    Wheel zoom" % ("MOVE + AIM + FIRE" if raised else "IDLE")
    camera.position=unit.position+Vector3(4,2.9,-5)
    unit.set_motion(v,aim,raised)
    if firing and cooldown<=0:
        unit.shoot()
        cooldown=.38
