extends SceneTree
## 将 Mixamo 持枪跑、待机和射击的采样曲线适配到 SWAT 骨架，并生成倒退与巡逻步态。

const SCENE = "res://prefabs/characters/infantry/swat/swat.tscn"
const SAMPLES = 60

func _initialize():
	if "--patrol-only" in OS.get_cmdline_user_args():
		var walk := Animation.new()
		walk.resource_name = "PatrolWalk"
		bake(walk,1.32,.86,false,true)
		quit(ResourceSaver.save(walk,SCENE.get_base_dir()+"/patrol_walk.tres"))
		return
	var scene: PackedScene = load(SCENE)
	var unit = scene.instantiate()
	var player: AnimationPlayer = unit.get_node("Locomotion")
	bake(player.get_animation("Run"), 1.50, 22./30., false)
	bake(player.get_animation("Backpedal"), 1.20, .65, true)
	bake_idle(unit.get_node("Stance").get_animation("Idle"))
	bake_shoot(unit.get_node("Action").get_animation("Shoot"))
	unit.free()
	var result := ResourceSaver.save(scene, SCENE)
	quit(result)

# Rifle Run 左右脚分别从第 7、18 帧触地（从零计），对齐取平均。
# 每帧记录髋高（厘米），缩放起伏以适应短腿和厚鞋底。
const HEIGHT = [87.,85.,84.,83.,82.,83.,85.,87.,89.,90.,89.]

func run_height(phase: float) -> float:
	var frame := fposmod(phase*22.,11.)
	var i := int(frame)
	var h := cubic_interpolate(HEIGHT[i],HEIGHT[(i+1)%11],HEIGHT[i-1],HEIGHT[(i+2)%11],frame-i)
	return .812 + (h-82.)*.007

# 以脚踝相对髋的前后位移、抬脚高度和脚尖方向拟合摆腿段。
# 前四分之一周期锁脚，随后绕鞋尖蹬地，收腿峰值在第 13 帧。
func run_ankle(phase: float, stride: float) -> Vector3:
	var frame := phase*22.
	var reach := stride*.136
	var pitch := -.56*smoothstep(5.5,9.,frame)
	var shift := .19*(1.-cos(pitch)-sin(pitch))
	var rise := .19*(cos(pitch)-sin(pitch)-1.)
	if frame<=9.:
		return Vector3(stride*phase-reach-shift,rise,pitch)
	var keys := [
		Vector4(9.,9.*stride/22.-reach-shift,rise,pitch),
		Vector4(10.,.335,.105,-.88),
		Vector4(11.,.392,.158,-1.13),
		Vector4(13.,.337,.236,-1.17),
		Vector4(15.,.064,.191,-.82),
		Vector4(17.,-.126,.108,-.15),
		Vector4(19.,-.283,.053,.16),
		Vector4(20.,-.29,.038,.11),
		Vector4(21.,-.25,.019,.02),
		Vector4(22.,-reach,0.,0.),
		Vector4(23.,-reach+stride/22.,0.,0.)]
	return interpolate_ankle(keys,frame,Vector4(8.,keys[0].y-stride/22.,rise,pitch))

func back_ankle(phase: float, stride: float) -> Vector3:
	var reach := stride * .16
	var push := smoothstep(.27, .38, phase)
	var pitch := -.53 * push
	var toe_shift := .19 * (1. - cos(pitch) - sin(pitch))
	var rise := .19 * (cos(pitch) - sin(pitch) - 1.)
	if phase <= .38:
		return Vector3(stride * phase - reach - toe_shift, rise, pitch)
	var height := .13
	var trail := .34
	var keys := [
		Vector4(.38, .22 * stride - toe_shift, rise, pitch),
		Vector4(.52, trail * .90, height * .84, -.96),
		Vector4(.60, trail, height, -1.08),
		Vector4(.72, trail * .49, height * .89, -.72),
		Vector4(.84, -reach * .66, height * .59, -.19),
		Vector4(.93, -reach * 1.16, .046, .13),
		Vector4(1., -reach, 0., 0.),
		Vector4(1.07, -reach + stride * .07, 0., 0.)]
	return interpolate_ankle(keys,phase,Vector4(.34,keys[0].y-stride*.04,rise,pitch))

func interpolate_ankle(keys: Array, phase: float, first: Vector4) -> Vector3:
	for i in range(1, keys.size()):
		var a: Vector4 = keys[i-1]
		var b: Vector4 = keys[i]
		if phase > b.x: continue
		var prev: Vector4 = keys[i-2] if i>1 else first
		var next: Vector4 = keys[i+1]
		var v := a.cubic_interpolate_in_time(b,prev,next,(phase-a.x)/(b.x-a.x),b.x-a.x,prev.x-a.x,next.x-a.x)
		return Vector3(v.y,v.z,v.w)
	return Vector3.ZERO

# 步行每脚支撑 60% 周期，双脚交替着地时有短暂的双支撑，摆腿时仅略抬鞋尖。
func walk_ankle(phase: float, stride: float) -> Vector3:
	var reach := stride*.25
	var pitch := -.42*smoothstep(.46,.60,phase)
	var shift := .19*(1.-cos(pitch)-sin(pitch))
	var rise := .19*(cos(pitch)-sin(pitch)-1.)
	if phase<=.60:
		return Vector3(stride*phase-reach-shift,rise,pitch)
	var keys := [
		Vector4(.60,.35*stride-shift,rise,pitch),
		Vector4(.67,.34,.105,-.54),
		Vector4(.76,.08,.086,-.25),
		Vector4(.85,-.19,.06,.04),
		Vector4(.94,-.348,.026,.12),
		Vector4(1.,-reach,0.,0.),
		Vector4(1.06,-reach+stride*.06,0.,0.)]
	return interpolate_ankle(keys,phase,Vector4(.56,.31*stride-shift,rise,pitch))

func bake(clip: Animation, stride: float, duration: float, backward: bool, walking := false):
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
		var h := .84 - .025*cos((phase-.16)*TAU*2.) if backward else run_height(phase)
		if walking: h = .831-.028*cos(phase*TAU*2.)
		var sway := -.022*sin(phase*TAU) if walking else 0.
		clip.track_insert_key(hips,t*duration,Vector3(sway,h,0))
		for leg in 2:
			var p := fposmod(phase+.5*leg,1.)
			var foot := back_ankle(p,stride) if backward else run_ankle(p,stride)
			if walking: foot = walk_ankle(p,stride)
			var drop := h-.20-foot.y
			var bend := acos(clampf(Vector2(drop,foot.x).length()/.70,0.,1.))
			var swing := atan2(-foot.x,drop)
			var angles := [swing+bend,-2.*bend,bend-swing+foot.z]
			for j in 3:
				clip.track_insert_key(1+3*leg+j,t*duration,Quaternion(Vector3.RIGHT,angles[j]))

# Rifle Idle 的双手平均高度，按整段 257 帧等距采样并归一化。
# 同步插值原有握枪姿势的两个端点，避免改变手掌与枪的相对位置。
func bake_idle(clip: Animation):
	var levels := [.95,1.,.99,.75,.42,.01,-.41,-.67,-.68,-.68,-.23,.32,-.10,
		-.51,-.54,-.53,-.47,-.43,-.34,-.23,-.09,.08,.31,.57,.95]
	var low := 0
	var high := 0
	for i in clip.track_get_key_count(0):
		var y: float = clip.track_get_key_value(0,i).y
		if y < clip.track_get_key_value(0,low).y: low = i
		if y > clip.track_get_key_value(0,high).y: high = i
	clip.length = 257./30.
	for track in clip.get_track_count():
		var a = clip.track_get_key_value(track,low)
		var b = clip.track_get_key_value(track,high)
		while clip.track_get_key_count(track)>0:
			clip.track_remove_key(track,0)
		for i in levels.size():
			var t := inverse_lerp(-.68,1.,levels[i])
			var pose = a.lerp(b,t) if a is Vector3 else a.slerp(b,t)
			if t==0.: pose = a
			if t==1.: pose = b
			clip.track_insert_key(track,clip.length*i/24.,pose)

# Firing Rifle 双手后移量的归一化曲线，保留原有射击窗口和最大后坐量。
func bake_shoot(clip: Animation):
	var recoil := [0.,.31,.74,1.,.93,.62,.28,.06,0.]
	var times := [0.,.011,.023,.034,.063,.092,.121,.15,.18]
	for track in 2:
		while clip.track_get_key_count(track)>0:
			clip.track_remove_key(track,0)
		for i in recoil.size():
			var w: float = recoil[i]
			var pose = Vector3(0,.004,.042)*w if track==0 else Quaternion(Vector3.RIGHT,.081*w)
			clip.track_insert_key(track,times[i],pose)
