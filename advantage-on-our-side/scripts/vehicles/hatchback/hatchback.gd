extends Node3D
## 模拟两厢车受弹后的车身晃动，车轮保持固定，局部正 Z 轴指向车头。

signal struck(section: StringName)
var angular_speed := Vector3.ZERO
var angles := Vector3.ZERO
const PIVOT := Vector3(0,.45,0)

func is_metal_surface() -> bool:
	return true

func bullet_hit(section: StringName, point: Vector3, direction: Vector3):
	var local_dir := global_basis.inverse()*direction
	var torque := (to_local(point)-PIVOT).cross(local_dir)
	angular_speed = (angular_speed + torque*1.65 + Vector3(local_dir.z,0,-local_dir.x)*.34).limit_length(1.7)
	struck.emit(section)
	set_physics_process(true)

func _physics_process(delta):
	angular_speed -= (angles*355. + angular_speed*12.)*delta
	angles = (angles+angular_speed*delta).limit_length(.047)
	if angles.length_squared()+angular_speed.length_squared()<.000002:
		angles=Vector3.ZERO
		angular_speed=Vector3.ZERO
		set_physics_process(false)
	var rot=Basis.from_euler(angles)
	$Body.transform=Transform3D(rot,PIVOT-rot*PIVOT)

