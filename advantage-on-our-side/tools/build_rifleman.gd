extends SceneTree
## 生成士兵骨骼、网格、动画和步枪模型，运行时会覆盖对应场景与网格资源。

const UNIT = "res://prefabs/characters/infantry/rifleman/"
const GUN = "res://prefabs/weapons/rifles/"

const DARK = "302737"
const OLIVE = "93955b"
const GREEN = "717646"
const LEATHER = "543d3e"
const GOLD = "e9a648"
const SKIN = "ffb694"
const METAL = "434051"
var mesh_tool := SurfaceTool.new()
var rig := Skeleton3D.new()
var joint := -1
var origin := Vector3.ZERO

func start_surface():
	mesh_tool = SurfaceTool.new()
	mesh_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	joint = -1
	origin = Vector3.ZERO

func bone(label, parent, pos):
	joint = rig.get_bone_count()
	rig.add_bone(label)
	origin = pos
	var parent_id = rig.find_bone(parent) if parent else -1
	rig.set_bone_parent(joint, parent_id)
	var offset = pos
	if parent_id >= 0:
		offset -= rig.get_bone_global_rest(parent_id).origin
	rig.set_bone_rest(joint, Transform3D(Basis.IDENTITY, offset))
	rig.reset_bone_pose(joint)

func tri(a,b,c,color):
	var n = (c-a).cross(b-a).normalized()
	mesh_tool.set_normal(n)
	mesh_tool.set_color(Color(color))
	if joint >= 0:
		mesh_tool.set_bones(PackedInt32Array([joint,0,0,0]))
		mesh_tool.set_weights(PackedFloat32Array([1,0,0,0]))
	for p in [a,b,c]:
		mesh_tool.add_vertex(origin + p)

# Sections are [height, x radius, z radius, optional z offset].
func loft(pos, sections, color, count=12, rot=Basis.IDENTITY):
	var prev = []
	for s in sections:
		var center = Vector3(0,s[0],s[3] if s.size()>3 else 0)
		var ring = []
		for i in count:
			var t = TAU*(i+0.5)/count
			ring.append(pos + rot*(center + Vector3(s[1]*cos(t),0,s[2]*sin(t))))
		for i in count:
			var j = (i+1)%count
			if prev.is_empty():
				tri(pos+rot*center,ring[j],ring[i],color)
			else:
				tri(prev[i],prev[j],ring[j],color)
				tri(prev[i],ring[j],ring[i],color)
				if s == sections.back():
					tri(pos+rot*center,ring[i],ring[j],color)
		prev = ring

func box(pos, size, color, rot=Basis.IDENTITY):
	var x=size.x*0.707107
	var z=size.z*0.707107
	loft(pos,[[-size.y/2,x,z],[size.y/2,x,z]],color,4,rot)

func tube(pos, radius, height, color, rot=Basis.IDENTITY, sides=10):
	loft(pos,[[-height/2,radius,radius],[height/2,radius,radius]],color,sides,rot)

func finish_surface(path):
	mesh_tool.index()
	var mesh = mesh_tool.commit()
	var mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.86
	mesh.surface_set_material(0,mat)
	var err = ResourceSaver.save(mesh,path)
	assert(err==OK)
	return load(path)

func attach(parent, node, label):
	node.name = label
	parent.add_child(node)
	node.owner = parent.owner if parent.owner else parent
	return node

func save_scene(root, path):
	var scene = PackedScene.new()
	var err = scene.pack(root)
	assert(err==OK)
	err = ResourceSaver.save(scene,path)
	assert(err==OK)
	root.free()

func rifle():
	start_surface()
	var along = Basis(Vector3.RIGHT,PI/2)
	var across = Basis(Vector3.FORWARD,PI/2)
	box(Vector3(0,.084,-.17),Vector3(.106,.157,.62),GOLD)
	box(Vector3(0,.109,.197),Vector3(.094,.137,.227),"c6873e",Basis(Vector3.RIGHT,-.09))
	box(Vector3(0,.12,.324),Vector3(.109,.161,.042),DARK)
	box(Vector3(0,.079,.085),Vector3(.117,.17,.038),LEATHER)
	box(Vector3(0,-.047,.012),Vector3(.069,.185,.077),DARK,Basis(Vector3.RIGHT,-.24))
	box(Vector3(0,-.041,-.066),Vector3(.023,.019,.112),LEATHER)
	box(Vector3(0,-.013,-.121),Vector3(.023,.067,.018),LEATHER)
	loft(Vector3(0,0,-.212),[[-.234,.061,.078,-.057],[-.128,.061,.078,-.018],[.025,.061,.078]],"d58b38",4)
	for z in [-.25,-.21]:
		box(Vector3(0,-.102,z),Vector3(.089,.19,.012),"ad6631",Basis(Vector3.RIGHT,.22))
	box(Vector3(0,.178,-.17),Vector3(.084,.04,.44),METAL)
	box(Vector3(0,.219,-.14),Vector3(.075,.071,.174),DARK)
	tube(Vector3(0,.255,-.135),.055,.25,METAL,along)
	for z in [-.27,.0]:
		tube(Vector3(0,.255,z),.065,.042,DARK,along)
		tube(Vector3(0,.255,z+sign(z+.1)*.022),.047,.006,"82bcc5",along)
	box(Vector3(0,.311,-.194),Vector3(.05,.062,.036),DARK)
	box(Vector3(0,.318,-.194),Vector3(.052,.039,.012),"ee525c")
	tube(Vector3(0,.09,-.641),.029,.344,DARK,along)
	tube(Vector3(0,.09,-.49),.075,.053,"b47336",along)
	tube(Vector3(0,.09,-.88),.068,.245,METAL,along)
	for z in [-.78,-.974,-1.004]:
		tube(Vector3(0,.09,z),.072,.022,DARK,along)
	tube(Vector3(0,.09,-.838),.07,.038,GOLD,along)
	tube(Vector3(0,.09,-1.018),.045,.01,"181724",along)
	box(Vector3(0,.173,-.465),Vector3(.029,.17,.029),LEATHER)
	for side in [-1,1]:
		tube(Vector3(.055*side,.088,-.105),.043,.012,"bec6c8",across)
		box(Vector3(.062*side,.088,-.105),Vector3(.004,.009,.075),METAL,Basis(Vector3.RIGHT,.77))
		for i in 3:
			box(Vector3(.054*side,.127,-.32-i*.048),Vector3(.005,.017,.029),LEATHER)
	var root=Node3D.new()
	root.name="Rifle"
	attach(root,MeshInstance3D.new(),"Body").mesh=finish_surface(GUN+"rifle.res")
	attach(root,Marker3D.new(),"Muzzle").position=Vector3(0,.09,-1.025)
	attach(root,Marker3D.new(),"SupportGrip").position=Vector3(0,.002,-.355)
	save_scene(root,GUN+"rifle.tscn")

func soldier():
	start_surface()
	bone("Hips","",Vector3(0,.65,0))
	loft(Vector3.ZERO,[[-.092,.204,.135],[.078,.211,.15]],GREEN)
	for s in [-1,1]:
		var suffix = "R" if s>0 else "L"
		bone("Thigh"+suffix,"Hips",Vector3(.128*s,.64,0))
		loft(Vector3.ZERO,[[-.31,.092,.097],[-.235,.104,.113],[-.085,.118,.128],[.026,.101,.11]],OLIVE,9)
		box(Vector3(s*.101,-.149,.01),Vector3(.05,.123,.14),GREEN)
		box(Vector3(s*.108,-.105,.01),Vector3(.057,.049,.148),OLIVE)
		bone("Shin"+suffix,"Thigh"+suffix,Vector3(.128*s,.365,0))
		loft(Vector3.ZERO,[[-.211,.086,.091],[-.162,.112,.111],[-.056,.094,.105],[.041,.087,.09]],OLIVE,9)
		tube(Vector3(0,-.202,0),.093,.052,LEATHER)
		tube(Vector3(0,-.248,0),.084,.091,METAL)
		bone("Foot"+suffix,"Shin"+suffix,Vector3(.128*s,.092,0))
		loft(Vector3.ZERO,[[-.092,.098,.144,-.05],[-.061,.098,.144,-.05]],"211d30",10)
		loft(Vector3.ZERO,[[-.062,.097,.143,-.05],[-.012,.094,.14,-.05],[.045,.082,.084]],"42374e",10)
	bone("Spine","Hips",Vector3(0,.675,0))
	loft(Vector3.ZERO,[[0,.203,.147],[.311,.255,.167],[.432,.219,.143],[.466,.131,.098]],GREEN)
	loft(Vector3.ZERO,[[.03,.214,.159],[.346,.26,.186],[.39,.23,.16]],LEATHER)
	tube(Vector3(0,.463,0),.127,.123,DARK)
	for s in [-1,1]:
		box(Vector3(.137*s,.378,-.106),Vector3(.075,.19,.09),"795843",Basis(Vector3.BACK,-s*.28))
		box(Vector3(.141*s,.351,-.157),Vector3(.086,.055,.018),"ac8758")
		box(Vector3(.098*s,.195,-.169),Vector3(.166,.167,.073),"684747")
		box(Vector3(.098*s,.242,-.18),Vector3(.173,.067,.087),"82604a")
		box(Vector3(.098*s,.216,-.226),Vector3(.024,.026,.009),"bda077")
	box(Vector3(0,.239,.185),Vector3(.366,.343,.147),LEATHER)
	box(Vector3(0,.312,.26),Vector3(.361,.137,.052),"785847")
	for x in [-.115,.115]:
		box(Vector3(x,.239,.29),Vector3(.036,.338,.026),DARK)
	loft(Vector3.ZERO,[[.015,.224,.169],[.098,.229,.171]],DARK)
	box(Vector3(0,.058,-.17),Vector3(.108,.069,.023),"aa8353")
	bone("Head","Spine",Vector3(0,1.144,0))
	loft(Vector3.ZERO,[[.022,.141,.135,-.07],[.083,.229,.216,-.047],[.197,.256,.25,-.026],[.365,.243,.229]],SKIN,12)
	for s in [-1,1]:
		box(Vector3(s*.216,.164,-.087),Vector3(.06,.245,.102),METAL,Basis(Vector3.RIGHT,.34))
		box(Vector3(s*.189,.094,-.16),Vector3(.049,.054,.05),DARK)
	box(Vector3(0,.119,-.266),Vector3(.156,.035,.009),"351e2b",Basis(Vector3.BACK,.055))
	for i in 4:
		box(Vector3(-.046+.03*i,.125,-.272),Vector3(.024,.013,.006),"ffebd7")
	loft(Vector3.ZERO,[[.209,.354,.344],[.366,.36,.354],[.485,.315,.313],[.574,.232,.226],[.634,.12,.119],[.647,.045,.044]],OLIVE,16)
	loft(Vector3.ZERO,[[.219,.372,.362],[.249,.379,.372],[.389,.367,.364],[.408,.356,.353]],GREEN,16)
	loft(Vector3.ZERO,[[.209,.37,.365],[.229,.375,.369]],"52493b",16)
	for s in [-1,1]:
		box(Vector3(.298*s,.218,.04),Vector3(.124,.218,.262),GREEN,Basis(Vector3.RIGHT,-.135))
		tube(Vector3(.362*s,.213,.033),.056,.016,LEATHER,Basis(Vector3.BACK,PI/2))
		box(Vector3(.368*s,.325,-.025),Vector3(.009,.048,.128),"d4ba7b")
	box(Vector3(0,.309,-.324),Vector3(.449,.168,.117),"635b49")
	box(Vector3(0,.399,-.319),Vector3(.46,.028,.128),LEATHER)
	bone("AimPivot","Spine",Vector3(0,1.076,0))
	bone("Recoil","AimPivot",origin)
	bone("WeaponSocket","Recoil",origin)
	for s in [-1,1]:
		var suffix = "R" if s>0 else "L"
		bone("UpperArm"+suffix,"Recoil",Vector3(.243*s,1.061,0))
		loft(Vector3.ZERO,[[-.332,.083,.089],[-.12,.101,.107],[-.014,.109,.105],[.072,.073,.074]],OLIVE,10)
		box(Vector3(s*.101,-.108,0),Vector3(.013,.091,.112),GREEN)
		box(Vector3(s*.111,-.108,0),Vector3(.008,.024,.078),"ddbd78")
		bone("Forearm"+suffix,"UpperArm"+suffix,Vector3(.243*s,.735,0))
		loft(Vector3.ZERO,[[-.327,.071,.074],[-.222,.082,.089],[-.046,.094,.096],[.049,.077,.08]],OLIVE,10)
		tube(Vector3(0,-.299,0),.083,.065,LEATHER)
		bone("Hand"+suffix,"WeaponSocket",Vector3(0,1.076,0))
		var p = Vector3(0,-.019,0) if s>0 else Vector3(0,.002,-.355)
		box(p,Vector3(.134,.101,.115),LEATHER)
		for i in 3:
			box(p+Vector3(.063*s,.023,.038*(i-1)),Vector3(.029,.078,.03),SKIN)
		box(p+Vector3(-.058*s,.031,0),Vector3(.035,.059,.074),SKIN)

	var root=Node3D.new()
	root.name="Rifleman"
	attach(root,rig,"Skeleton3D")
	var body=attach(rig,MeshInstance3D.new(),"Soldier")
	body.mesh=finish_surface(UNIT+"soldier.res")
	var arrays=body.mesh.surface_get_arrays(0)
	var colors=arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		match colors[i].to_html(false):
			OLIVE: colors[i]=Color("dd403a")
			GREEN: colors[i]=Color("932331")
	arrays[Mesh.ARRAY_COLOR]=colors
	var red=ArrayMesh.new()
	red.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	red.surface_set_material(0,body.mesh.surface_get_material(0))
	var result=ResourceSaver.save(red,UNIT+"soldier_red.res")
	assert(result==OK)
	body.skin=rig.create_skin_from_rest_transforms()
	body.skeleton=NodePath("..")
	var hand=attach(rig,BoneAttachment3D.new(),"Grip")
	hand.bone_name="WeaponSocket"
	var weapon=load(GUN+"rifle.tscn").instantiate()
	attach(hand,weapon,"Rifle")
	var legs=attach(root,AnimationPlayer.new(),"Locomotion")
	var arms=attach(root,AnimationPlayer.new(),"Stance")
	var kick=attach(root,AnimationPlayer.new(),"Action")
	for player in [legs,arms,kick]:
		var lib=AnimationLibrary.new()
		if player==legs:
			lib.add_animation("Stand",stride(0))
			lib.add_animation("Run",stride(1))
			lib.add_animation("Backpedal",stride(-1))
		elif player==arms:
			lib.add_animation("Idle",stance(false))
			lib.add_animation("Aim",stance(true))
		else:
			var a=Animation.new()
			a.length=.18
			for k in [[0.,0.],[.034,1.],[.11,.18],[.18,0.]]:
				key(a,"Recoil",k[0],Vector3(0,.004,.042)*k[1])
				key(a,"Recoil",k[0],Quaternion(Vector3.RIGHT,.081*k[1]))
			lib.add_animation("Shoot",a)
			lib.add_animation("Death",death())
		player.add_animation_library("",lib)
	# Store the relaxed pose for editor inspection.
	for player in [legs,arms]:
		var clip=player.get_animation("Stand" if player==legs else "Idle")
		for i in clip.get_track_count():
			var id=rig.find_bone(clip.track_get_path(i).get_subname(0))
			var val=clip.track_get_key_value(i,0)
			if val is Vector3: rig.set_bone_pose_position(id,val)
			else: rig.set_bone_pose_rotation(id,val)
	hand.transform=rig.get_bone_global_pose(rig.find_bone("WeaponSocket"))
	root.set_script(load("res://scripts/characters/infantry/rifleman/rifleman.gd"))
	save_scene(root,UNIT+"rifleman.tscn")

func key(a,label,t,value):
	var path=NodePath("Skeleton3D:"+label)
	var kind=Animation.TYPE_POSITION_3D if value is Vector3 else Animation.TYPE_ROTATION_3D
	var idx=a.find_track(path,kind)
	if idx<0:
		idx=a.add_track(kind)
		a.track_set_path(idx,path)
	a.track_insert_key(idx,t,value)

func death():
	var clip=Animation.new()
	clip.length=.94
	# Impact, buckling knees, fall, bounce and settle.
	for frame in [
		[0.,.61,0.,0.,.2,-.4,0.,0.],
		[.095,.59,.045,.16,.19,-.64,.22,-.15],
		[.27,.42,.17,.36,.49,-1.55,-.32,.17],
		[.47,.235,.32,.85,.41,-1.33,-.62,.25],
		[.65,.17,.43,1.42,.26,-.42,-.99,.22],
		[.73,.205,.46,1.24,.22,-.32,-.82,.23],
		[.94,.163,.48,1.36,.21,-.17,-1.13,.23]]:
		var t=frame[0]
		key(clip,"Hips",t,Vector3(0,frame[1],frame[2]))
		key(clip,"Hips",t,Quaternion(Vector3.RIGHT,frame[3]))
		key(clip,"Spine",t,Quaternion.IDENTITY)
		for side in ["L","R"]:
			var sign_x=1. if side=="L" else -1.
			key(clip,"Thigh"+side,t,Quaternion(Vector3.UP,sign_x*t*.21)*Quaternion(Vector3.RIGHT,frame[4]))
			key(clip,"Shin"+side,t,Quaternion(Vector3.RIGHT,frame[5]))
			key(clip,"Foot"+side,t,Quaternion(Vector3.RIGHT,.18*(1.-t)))
		key(clip,"AimPivot",t,Quaternion(Vector3.RIGHT,frame[6]))
		key(clip,"Head",t,Quaternion(Vector3.RIGHT,frame[7])*Quaternion(Vector3.UP,t*.37))
		key(clip,"Recoil",t,Vector3.ZERO)
		key(clip,"Recoil",t,Quaternion.IDENTITY)
	return clip

func stride(dir):
	var a=Animation.new()
	a.length= .56 if dir==1 else (.69 if dir==-1 else 2.4)
	a.loop_mode=Animation.LOOP_LINEAR
	for i in 33:
		var t=a.length*i/32.
		var phase=TAU*i/32.
		var h=.604+.026*cos(phase*2) if dir else .618+.005*sin(phase)
		key(a,"Hips",t,Vector3(0,h,0))
		for s in [-1,1]:
			var suffix="R" if s>0 else "L"
			var f=fposmod(i/32.+(.5 if s>0 else 0.),1.)
			var step=.20 if dir==1 else .141
			var z=dir*step*(4*f-1 if f<.5 else cos((f-.5)*TAU)) if dir else s*.079
			var lift=(.142 if dir>0 else .089)*maxf(0,-sin(f*TAU)) if dir else 0.
			var y=h-.01-.092-lift
			var bend=acos(clampf(Vector2(y,z).length()/.548,0,1))
			var angle=atan2(-z,y)
			key(a,"Thigh"+suffix,t,Quaternion(Vector3.RIGHT,angle+bend))
			key(a,"Shin"+suffix,t,Quaternion(Vector3.RIGHT,-2*bend))
			key(a,"Foot"+suffix,t,Quaternion(Vector3.RIGHT,bend-angle-lift*2.1))
	return a

func stance(aim):
	var a=Animation.new()
	a.length=2.4
	a.loop_mode=Animation.LOOP_LINEAR
	for i in 17:
		var t=a.length*i/16.
		var breath=sin(TAU*i/16.)
		var gun=Vector3(.139,-.168,-.237) if aim else Vector3(.117,-.25,-.231)
		gun.y+=breath*(.003 if aim else .011)
		var q=Quaternion(Vector3.UP,0.0 if aim else .56)*Quaternion(Vector3.RIGHT,0. if aim else -.29+.008*breath)
		key(a,"WeaponSocket",t,gun)
		key(a,"WeaponSocket",t,q)
		key(a,"Head",t,Quaternion(Vector3.BACK,(-.083 if aim else 0.))*Quaternion(Vector3.RIGHT,-.055+.016*breath))
		for s in [-1,1]:
			var suffix="R" if s>0 else "L"
			var start=Vector3(.243*s,-.015,0)
			var goal=gun+q*(Vector3(0,-.019,0) if s>0 else Vector3(0,.002,-.355))
			var delta=goal-start
			var axis=delta.normalized()
			var pole=Vector3(s*.52,-1,.11).slide(axis).normalized()
			var elbow=start+delta*.5+pole*sqrt(maxf(0,.326*.326-delta.length_squared()*.25))
			var upper=Quaternion(Vector3.DOWN,(elbow-start).normalized())
			var lower=Quaternion(Vector3.DOWN,(goal-elbow).normalized())
			key(a,"UpperArm"+suffix,t,upper)
			key(a,"Forearm"+suffix,t,upper.inverse()*lower)
	return a

func _initialize():
	rifle()
	soldier()
	quit()



