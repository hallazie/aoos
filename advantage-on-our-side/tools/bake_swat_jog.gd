extends SceneTree
## 按 SWAT 的腿长和鞋底尺寸生成小跑、倒退循环，只更新预制体的移动动画。

const SCENE = "res://prefabs/characters/infantry/swat/swat.tscn"
const SAMPLES = 60

func _initialize():
	var scene: PackedScene = load(SCENE)
	var unit = scene.instantiate()
	var player: AnimationPlayer = unit.get_node("Locomotion")
	bake(player.get_animation("Run"), 1.50, .70, false)
	bake(player.get_animation("Backpedal"), 1.20, .65, true)
	unit.free()
	var result := ResourceSaver.save(scene, SCENE)
	quit(result)

# 足踝轨迹用局部 Z、离地高度和俯仰角表示。支撑期以匀速向后移，末端绕鞋尖蹬地。
func ankle(phase: float, stride: float, backward: bool) -> Vector3:
	var reach := stride * .16
	var push := smoothstep(.27, .38, phase)
	var pitch := -.53 * push
	var toe_shift := .19 * (1. - cos(pitch) - sin(pitch))
	var rise := .19 * (cos(pitch) - sin(pitch) - 1.)
	if phase <= .38:
		return Vector3(stride * phase - reach - toe_shift, rise, pitch)
	var height := .13 if backward else .21
	var trail := .34 if backward else .46
	var keys := [
		Vector4(.38, .22 * stride - toe_shift, rise, pitch),
		Vector4(.52, trail * .90, height * .84, -.96),
		Vector4(.60, trail, height, -1.08),
		Vector4(.72, trail * .49, height * .89, -.72),
		Vector4(.84, -reach * .66, height * .59, -.19),
		Vector4(.93, -reach * 1.16, .046, .13),
		Vector4(1., -reach, 0., 0.),
		Vector4(1.07, -reach + stride * .07, 0., 0.)]
	for i in range(1, keys.size()):
		var a: Vector4 = keys[i-1]
		var b: Vector4 = keys[i]
		if phase > b.x: continue
		var prev: Vector4 = keys[i-2] if i>1 else Vector4(.34, a.y-stride*.04, rise, pitch)
		var next: Vector4 = keys[i+1]
		var v := a.cubic_interpolate_in_time(b,prev,next,(phase-a.x)/(b.x-a.x),b.x-a.x,prev.x-a.x,next.x-a.x)
		return Vector3(v.y,v.z,v.w)
	return Vector3.ZERO

func bake(clip: Animation, stride: float, duration: float, backward: bool):
	clip.clear()
	clip.length = duration
	clip.loop_mode = Animation.LOOP_LINEAR
	clip.set_meta("stride", stride)
	var hips := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(hips, "Skeleton3D:Hips")
	for side in ["L","R"]:
		for bone in ["Thigh","Shin","Foot"]:
			var track := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("Skeleton3D:"+bone+side))
	for i in SAMPLES+1:
		var t := float(i)/SAMPLES
		var phase := 1.-t if backward else t
		var h := .84 - .025*cos((phase-.16)*TAU*2.)
		clip.track_insert_key(hips,t*duration,Vector3(0,h,0))
		for leg in 2:
			var foot := ankle(fposmod(phase+.5*leg,1.),stride,backward)
			var drop := h-.20-foot.y
			var bend := acos(clampf(Vector2(drop,foot.x).length()/.70,0.,1.))
			var swing := atan2(-foot.x,drop)
			var angles := [swing+bend,-2.*bend,bend-swing+foot.z]
			for j in 3:
				clip.track_insert_key(1+3*leg+j,t*duration,Quaternion(Vector3.RIGHT,angles[j]))
