extends Node3D
## 运行双方持续增援的交战演示，管理士兵生成、伤亡统计、目标胜负和重开操作。

@onready var field=$Battlefield
@onready var spawns=[$SpawnA,$SpawnB]
var cover=preload("res://scripts/combat/cover_tactics.gd").new()
const Firefight = preload("res://strategy/squads/firefight.gd")
const Intent = preload("res://strategy/squads/member_intent.gd")
var _decision := 0.
const GREEN = preload("res://prefabs/characters/infantry/swat/swat.tscn")
const RED = preload("res://prefabs/characters/infantry/swat/swat_red.tscn")
const COLORS = ["b9d87d","ff7862"]
@export_range(.2,10.,.1) var spawn_interval := 1.3
@export_range(1,100) var team_limit := 20
@export_range(.5,3.,.1) var move_speed := 2.15
@export_range(.1,2.,.05) var shot_interval := .1
@export_range(1.,200.) var bullet_speed := 38.
@onready var objectives=[$SpawnA/Cube,$SpawnB/Cube]
var winner:=-1
var troops: Array[Node3D] = []
var deployed := [0,0]
var losses := [0,0]
var alive := [0,0]
var timer := 0.
@onready var camera=$BattleCamera
var hud := Label.new()
var elapsed := 0.

func _ready():
    _build_field()
    team_limit=clampi(team_limit,1,100)
    for core in objectives:
        core.died.connect(_finish.bind(1-core.team))
        _face_camera(core.get_node("Health"))
    cover.setup(field,$Cover.get_children())
    for i in mini(3,team_limit):
        for side in 2:
            _spawn(side,(i-1)*.34)
    timer=spawn_interval

func _spawn(side: int,fraction: float):
    if alive[side]>=mini(100,team_limit): return
    var zone=spawns[side]
    var p=zone.point(fraction)
    # Try other points on this line if a car or the boundary blocks the first.
    for attempt in 33:
        if field.inside(p) and field.distance_to_line(p)*(1 if side else -1)>0 and cover.clear(p):
            break
        if attempt==32: return
        p=zone.point(fposmod(fraction+.5+(attempt+1)*.618034,1.)-.5)
    var u = (RED if side else GREEN).instantiate()
    u.position=p
    var heading=field.axis*(-1. if side else 1.)
    u.rotation.y=atan2(-heading.x,-heading.z)
    u.bullet_speed=bullet_speed
    add_child(u)
    troops.append(u)
    alive[side]+=1
    u.configure_battle(troops,cover,move_speed,shot_interval)
    # Stagger approach lanes to keep a long map from funneling every wave
    # through the same gap. Rifleman still chooses its route and engagements.
    u.flank=deployed[side]%3==2
    deployed[side]+=1
    u.attack_target(objectives[1-side])
    u.died.connect(_on_death.bind(u))
    var bar=Node3D.new()
    u.add_child(bar)
    bar.position.y=1.97
    _face_camera(bar)
    _block(bar,Vector3.ZERO,Vector3(.94,.092,.012),"19272a",true)
    var fill=_block(bar,Vector3(0,0,.012),Vector3(.87,.045,.01),COLORS[side],true)
    u.damaged.connect(func(hp):
        if hp==0:
            camera.view_changed.disconnect(bar.set_global_basis)
            bar.hide()
        else:
            fill.scale.x=float(hp)/u.max_health
            fill.position.x=-.435*(1.-fill.scale.x))

func _on_death(u):
    losses[u.team]+=1
    alive[u.team]-=1
    troops.erase(u)


# 演示中的散兵没有小队，按各自目视到的敌人和附近能参战的友军估算火力。
func _open_fire_orders():
    for u in troops:
        if not u.objective or (u.intent and not u.intent.hold_fire_position): continue
        var enemy = u.opponent
        if u._slot!=null or not is_instance_valid(enemy) or enemy.dead or not u.can_attack_from(u.position,enemy) or u.can_attack_from(u.position,u.objective):
            if u.intent: u.intent = null
            continue
        var ours := 0.
        var theirs := 0.
        for ally in troops:
            if ally.team==u.team and ally.position.distance_to(u.position)<=8. and enemy in ally.sensor.visible and ally.can_attack_from(ally.position,enemy):
                ours += Firefight.power(ally)
        for other in u.sensor.visible:
            if not other.dead and other.can_attack_from(other.position,u):
                theirs += Firefight.power(other)
        var order := Intent.new(Intent.Role.COVER,enemy,true)
        order.hold_fire_position = true
        order.pace = ours>theirs
        u.apply_intent(order)

func _physics_process(dt):
    _decision-=dt
    if _decision<=0.:
        _decision=.2
        _open_fire_orders()
    elapsed+=dt
    timer-=dt
    if timer<=0:
        timer+=spawn_interval
        for side in 2:
            if alive[side]<team_limit:
                _spawn(side,randf_range(-.5,.5))
    hud.text="A  %d HP   /   %d ALIVE   /   %d LOST        %02d : %02d        B  %d HP   /   %d ALIVE   /   %d LOST" % [objectives[0].health,alive[0],losses[0],int(elapsed)/60,int(elapsed)%60,objectives[1].health,alive[1],losses[1]]

func _finish(side: int):
    if winner!=-1: return
    winner=side
    set_physics_process(false)
    for unit in troops: unit.attack_target(null)
    for node in get_children():
        if node.get_script()==preload("res://scripts/combat/tracer.gd"):
            node.set_physics_process(false)
            node.queue_free()
    hud.text="TEAM %s WINS    /    R  RESTART" % ("A" if side==0 else "B")

func _block(parent,p,size,color,unlit=false):
    var obj=MeshInstance3D.new()
    var mesh=BoxMesh.new()
    mesh.size=size
    var mat=StandardMaterial3D.new()
    mat.albedo_color=Color(color)
    if unlit:
        mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
        obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    mesh.material=mat
    obj.mesh=mesh
    obj.position=p
    parent.add_child(obj)
    return obj

func _build_field():
    var ground=StaticBody3D.new()
    var floor_shape=CollisionShape3D.new()
    floor_shape.shape=WorldBoundaryShape3D.new()
    ground.add_child(floor_shape)
    add_child(ground)
    get_viewport().msaa_3d=Viewport.MSAA_4X
    var env=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("18242d")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("f0f6ff")
    env.ambient_light_energy=.6
    camera.environment=env
    camera.setup(field.bounds)
    var sun=DirectionalLight3D.new()
    add_child(sun)
    sun.rotation_degrees=Vector3(-52,-35,0)
    sun.shadow_enabled=true
    sun.light_energy=.75
    hud.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    hud.offset_top=16
    hud.add_theme_font_size_override("font_size",18)
    hud.add_theme_constant_override("outline_size",5)
    hud.add_theme_color_override("font_outline_color",Color("18242d"))
    add_child(hud)

func _face_camera(bar: Node3D):
    bar.global_basis=camera.global_basis
    camera.view_changed.connect(bar.set_global_basis)

## Test an artillery impulse without adding an artillery unit or firing loop.
func test_blast(point: Vector3):
    # Snapshot both lists before damage, so newly killed units receive one impulse.
    var fallen=get_tree().get_nodes_in_group("ragdolls")
    for u in troops.duplicate():
        u.apply_explosion(point,4.,490.,100)
    for doll in fallen:
        if is_ancestor_of(doll):
            doll.blast(point,4.,490.)

func _input(event):
    if winner!=-1:
        if event is InputEventKey and event.pressed and event.keycode==KEY_R:
            get_tree().reload_current_scene()
        return
    if event is InputEventMouseButton and event.pressed:
        if event.shift_pressed and event.button_index==MOUSE_BUTTON_LEFT:
            var point=Plane(Vector3.UP,0.).intersects_ray(camera.project_ray_origin(event.position),camera.project_ray_normal(event.position))
            if point!=null: test_blast(point)
