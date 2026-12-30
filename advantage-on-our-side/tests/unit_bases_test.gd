extends SceneTree
## 验证步兵、无骨骼地面机械和空中机械各自的单位配置与行为。

const Park = preload("res://maps/industrial_park/industrial_park.tscn")
const Machine = preload("res://scripts/characters/machines/machine_unit.gd")
const Infantry = preload("res://scripts/characters/infantry/infantry_unit.gd")
var fired := 0

func _initialize():
    call_deferred("check")

func check():
    var op = Park.instantiate()
    root.add_child(op)
    var rifle = op.force.units.front()
    assert(rifle is Infantry and rifle.organic and rifle.can_use_cover)
    assert(rifle.mounted_weapon.name == "Rifle")
    var dog := Machine.new()
    var drone := Machine.new()
    dog.aim_height = .55
    dog.eye_height = .65
    drone.elevation = 4
    var machines := [dog, drone]
    for machine in machines:
        machine.position = op.board.center(1)
        op.arena.add_child(machine)
        machine.configure_battle(machines,op.terrain,5.0,.5)
        machine.spawn_projectiles = false
        machine.fired.connect(func(_pose): fired += 1)
        assert(not machine.organic and not machine.can_use_cover)
        assert(not machine.has_node("Skeleton3D"))
        assert(machine.hurtbox.get_child(0).position.is_equal_approx(machine.get_aim_point()-machine.global_position))
        machine.move_to(op.board.center(2))
        machine.shoot()
    op.primary()
    for i in 210: await process_frame
    assert(fired == 2)
    assert(drone.position.distance_to(op.board.center(2)) < .05)
    assert(dog.position.distance_to(op.board.center(2)) > 2)
    var board = op.board
    board.update([drone],4.0)
    assert(board.owners[2] == board.NEUTRAL)
    dog.take_damage(1000)
    assert(dog.dead and not dog.visible and dog.hurtbox.collision_layer == 0)
    op.free()
    print("PASS independent infantry, unrigged ground and air machine profiles")
    quit()
