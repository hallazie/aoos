extends SceneTree
## 实射检查枪口、墙体、集装箱和 SWAT 命中特效，以及暂停与回收。

const Effect = preload("res://scripts/combat/shot_effect.gd")
const Obstacle = preload("res://scripts/environment/obstacle.gd")
const SWAT = preload("res://prefabs/characters/infantry/swat/swat.tscn")
var arena := Node3D.new()

# 无图形模式下无法从 MultiMesh 读回实例矩阵，记录实际提交的落点与法线。
class RecordedStains extends Effect.Stains:
    var last_point: Vector3
    var last_normal: Vector3

    func splash(point: Vector3, normal: Vector3, velocity: Vector3, radius: float):
        last_point = point
        last_normal = normal
        super.splash(point,normal,velocity,radius)

func _initialize():
    call_deferred("check")

func count_kind(kind: int) -> int:
    var count := 0
    for item in arena.get_children():
        if item is Effect and item.kind==kind: count+=1
    return count

func check():
    root.add_child(arena)
    var shooter = SWAT.instantiate()
    shooter.spread_degrees = 0.
    shooter.position.z = 4.
    arena.add_child(shooter)
    var target = SWAT.instantiate()
    target.team = 1
    target.position.x = 2.
    arena.add_child(target)
    for i in 2:
        var obstacle := Obstacle.new()
        obstacle.size = Vector3(1.6,1.6,.5)
        obstacle.position.x = -2.+2.*i
        obstacle.kind = Obstacle.Kind.WALL if i==0 else Obstacle.Kind.CONTAINER
        arena.add_child(obstacle)
    await physics_frame
    await physics_frame
    for x in [-2.,0.,2.]:
        var point := Vector3(x,target.hurtbox.get_node("Spine").global_position.y,2.)
        shooter.fire_weapon(Transform3D(Basis.IDENTITY,point),point+Vector3.BACK)
    assert(count_kind(Effect.Kind.FLASH)==3)
    for i in 10: await physics_frame
    assert(count_kind(Effect.Kind.DUST)==1 and count_kind(Effect.Kind.METAL)==1)
    assert(count_kind(Effect.Kind.BLOOD)==1 and target.health==target.max_health-shooter.damage)
    var point := Vector3(-2,1,0)
    shooter.fire_weapon(Transform3D(Basis.IDENTITY,point),point+Vector3.BACK)
    assert(count_kind(Effect.Kind.DUST)==2)
    arena.process_mode = Node.PROCESS_MODE_DISABLED
    for i in 45: await process_frame
    assert(count_kind(Effect.Kind.METAL)==1)
    arena.process_mode = Node.PROCESS_MODE_INHERIT
    for i in 60: await process_frame
    assert(count_kind(Effect.Kind.BLOOD)==0 and count_kind(Effect.Kind.DUST)==0)
    var stains := arena.get_node("BloodStains") as Effect.Stains
    assert(stains.multimesh.visible_instance_count==13)
    var before := stains.elapsed
    arena.process_mode = Node.PROCESS_MODE_DISABLED
    for i in 5: await process_frame
    assert(stains.elapsed==before)
    arena.process_mode = Node.PROCESS_MODE_INHERIT
    for i in 740: await process_frame
    for item in arena.get_children(): assert(not item is Effect)
    assert(not stains.is_processing() and stains.elapsed>=stains.DRY_SECONDS)
    for i in 1000: stains.deposit(Vector3(i*.01,.012,0),Vector3.RIGHT*.05)
    assert(stains==Effect.Stains.for_arena(arena) and stains.is_processing())
    assert(stains.multimesh.visible_instance_count==1013)
    print("PASS muzzle, cover, obstruction, blood, pause, persistent stains and batching")
    await check_surfaces()
    quit()

func check_surfaces():
    var stage := Node3D.new()
    arena.add_child(stage)
    var stains := RecordedStains.new()
    stains.name = "BloodStains"
    stage.add_child(stains)
    var wall := Obstacle.new()
    wall.position.x = 6.
    wall.rotation.y = .6
    wall.size = Vector3(3,2,.3)
    arena.add_child(wall)
    var low := Obstacle.new()
    low.kind = Obstacle.Kind.BARRIER
    low.position.x = 10.
    low.size = Vector3(2,.75,2)
    arena.add_child(low)
    await physics_frame
    await physics_frame
    var normal := wall.global_basis.z
    var start := wall.position+normal*.8+Vector3.UP
    for point in [start,low.position+Vector3.UP*1.25]:
        var direction := -normal if point==start else Vector3.DOWN
        Effect.spawn(stage,Effect.Kind.BLOOD,point,direction)
        var effect := stage.get_child(-1) as Effect
        for p in effect.particles:
            if not p.soft: p.velocity = direction*5.
        var first := stains.multimesh.visible_instance_count
        for i in 15: await physics_frame
        assert(stains.multimesh.visible_instance_count==first+13)
        assert(stains.last_normal.dot(-direction)>.99)
        if point==start:
            assert(absf(wall.to_local(stains.last_point).z-.15)<.01)
        else:
            assert(absf(stains.last_point.y-.75)<.01)
    print("PASS angled wall and low cover intercept droplets before ground")
