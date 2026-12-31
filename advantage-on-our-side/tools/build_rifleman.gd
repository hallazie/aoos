extends SceneTree
## 生成士兵骨骼、网格、动画和步枪模型。传入 -- --mesh-only 仅覆盖两色士兵网格，默认也覆盖场景与步枪。

const UNIT = "res://prefabs/characters/infantry/rifleman/"
const GUN = "res://prefabs/weapons/rifles/"

const DARK = "302737"
const CLOTH = "214050"
const ARMOR = "28505b"
const PLATE = "395762"
const WEB = "142730"
const LEATHER = "543d3e"
const GOLD = "e9a648"
const SKIN = "c47b56"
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
	var err = ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS if joint>=0 else 0)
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

# 八边形截面按高度、半宽、半深、前后偏移排列。埋在相邻部件里的端面可省略。
func shell(pos, sections, color, rot=Basis.IDENTITY, bottom=true, top=true):
	var prev = []
	for k in sections.size():
		var section = sections[k]
		var center = Vector3(0,section[0],section[3] if section.size()>3 else 0)
		var ring = []
		for corner in [Vector2(1,.48),Vector2(.56,1),Vector2(-.56,1),Vector2(-1,.48),
				Vector2(-1,-.48),Vector2(-.56,-1),Vector2(.56,-1),Vector2(1,-.48)]:
			ring.append(pos + rot*(center + Vector3(corner.x*section[1],0,corner.y*section[2])))
		if k==0 and bottom:
			for i in range(1,7):
				tri(ring[0],ring[i+1],ring[i],color)
		if k>0:
			for i in 8:
				var j = (i+1)%8
				tri(prev[i],prev[j],ring[j],color)
				tri(prev[i],ring[j],ring[i],color)
		if k==sections.size()-1 and top:
			for i in range(1,7):
				tri(ring[0],ring[i],ring[i+1],color)
		prev=ring

func leg(s, suffix):
	bone("Thigh"+suffix,"Hips",Vector3(.128*s,.64,0))
	shell(Vector3.ZERO,[[-.31,.082,.088],[-.17,.105,.113],[-.055,.11,.118],[.025,.09,.095]],CLOTH)
	shell(Vector3.ZERO,[[-.231,.102,.11],[-.19,.107,.116]],WEB)
	bone("Shin"+suffix,"Thigh"+suffix,Vector3(.128*s,.365,0))
	shell(Vector3.ZERO,[[-.26,.073,.081],[-.145,.092,.099],[-.085,.101,.109],[.039,.083,.087]],CLOTH)
	shell(Vector3.ZERO,[[-.134,.098,.109],[-.063,.105,.113]],WEB)
	shell(Vector3(0,0,-.087),[[-.126,.064,.031],[-.036,.096,.057],[.037,.078,.035]],PLATE)
	bone("Foot"+suffix,"Shin"+suffix,Vector3(.128*s,.092,0))
	# 厚底短靴，鞋面由鞋头向踝部收窄。
	shell(Vector3.ZERO,[[-.092,.103,.159,-.055],[-.056,.105,.162,-.055]],"b57430",Basis.IDENTITY,true,false)
	shell(Vector3.ZERO,[[-.056,.105,.162,-.055],[-.042,.105,.162,-.055]],"e8c07a",Basis.IDENTITY,false,false)
	shell(Vector3.ZERO,[[-.042,.105,.162,-.055],[.006,.097,.148,-.051],[.049,.087,.096],[.106,.091,.097]],"cc871d",Basis.IDENTITY,false)
	shell(Vector3.ZERO,[[.076,.094,.1],[.104,.095,.102]],"e49c2e")
	for i in 2:
		box(Vector3(0,.025+i*.032,-.149+i*.043),Vector3(.115,.019,.022),WEB,Basis(Vector3.RIGHT,-.42))

func vest():
	bone("Spine","Hips",Vector3(0,.675,0))
	shell(Vector3.ZERO,[[0,.185,.133],[.29,.233,.158],[.393,.222,.132],[.45,.139,.105]],CLOTH)
	shell(Vector3.ZERO,[[.382,.144,.126],[.496,.156,.142]],WEB)
	shell(Vector3.ZERO,[[.09,.207,.152],[.32,.244,.168],[.404,.195,.136]],ARMOR)
	shell(Vector3.ZERO,[[.014,.219,.156],[.098,.221,.162]],WEB)
	box(Vector3(0,.056,-.165),Vector3(.103,.061,.023),PLATE)
	for s in [-1,1]:
		box(Vector3(.205*s,.069,-.046),Vector3(.082,.118,.131),ARMOR)
		box(Vector3(.21*s,.107,-.046),Vector3(.089,.049,.139),PLATE)
		box(Vector3(.153*s,.371,-.107),Vector3(.076,.164,.084),WEB,Basis(Vector3.BACK,-s*.34))
	# 胸前短硬板和腹部叠片，后背为贴身背甲。
	shell(Vector3(0,0,-.14),[[.113,.14,.031],[.216,.166,.049]],PLATE)
	shell(Vector3(0,0,-.133),[[.196,.139,.055],[.287,.188,.078],[.37,.152,.062],[.39,.113,.042]],PLATE)
	shell(Vector3(0,0,.142),[[.128,.146,.036],[.266,.189,.077],[.371,.153,.059],[.391,.113,.04]],PLATE)

func helmet():
	bone("Head","Spine",Vector3(0,1.144,0))
	shell(Vector3.ZERO,[[.017,.124,.123],[.129,.19,.191,-.02],[.333,.194,.197,-.02]],WEB)
	# 露出的眼周收在帽檐和面罩之间。
	box(Vector3(0,.227,-.213),Vector3(.278,.12,.029),SKIN)
	for s in [-1,1]:
		box(Vector3(s*.068,.221,-.231),Vector3(.048,.04,.012),"ffdfb8")
		box(Vector3(s*.063,.222,-.24),Vector3(.032,.041,.01),"101923")
		box(Vector3(s*.069,.252,-.241),Vector3(.108,.033,.019),"111820",Basis(Vector3.BACK,s*.21))
		box(Vector3(s*.151,.213,-.186),Vector3(.049,.134,.103),WEB,Basis(Vector3.UP,-s*.34))
	shell(Vector3.ZERO,[[.006,.091,.106,-.102],[.089,.152,.167,-.081],[.179,.179,.166,-.066]],"19272f")
	# 鼻梁折线向下汇入面罩中缝。
	var ridge=Vector3(0,.215,-.266)
	var chin=Vector3(0,.088,-.248)
	var bridge=Vector3(0,.216,-.213)
	for s in [-1,1]:
		var cheek=Vector3(s*.135,.176,-.211)
		var edge=Vector3(s*.102,.091,-.24)
		if s<0:
			tri(ridge,bridge,cheek,"30424a")
			tri(ridge,cheek,chin,"30424a")
			tri(chin,cheek,edge,"22333e")
		else:
			tri(ridge,cheek,bridge,"30424a")
			tri(ridge,chin,cheek,"30424a")
			tri(chin,edge,cheek,"22333e")
	shell(Vector3.ZERO,[[.276,.225,.242],[.399,.216,.224],[.483,.17,.181],[.529,.089,.097]],ARMOR)
	shell(Vector3.ZERO,[[.268,.233,.259,-.012],[.296,.229,.253,-.012]],PLATE)
	shell(Vector3(0,0,.135),[[.134,.204,.099],[.287,.22,.102]],ARMOR)
	box(Vector3(0,.36,-.243),Vector3(.115,.074,.025),WEB,Basis(Vector3.RIGHT,.14))
	for s in [-1,1]:
		var across=Basis(Vector3.BACK,-s*PI/2)
		shell(Vector3(.18*s,.201,-.033),[[0,.119,.115],[.066,.115,.11],[.091,.087,.084]],WEB,across,false)
		shell(Vector3(.268*s,.201,-.033),[[0,.084,.08],[.017,.077,.072]],PLATE,across,false)

func soldier(mesh_only=false):
	start_surface()
	bone("Hips","",Vector3(0,.65,0))
	shell(Vector3.ZERO,[[-.099,.17,.115],[.062,.203,.144]],CLOTH)
	leg(-1,"L")
	leg(1,"R")
	vest()
	helmet()

	bone("AimPivot","Spine",Vector3(0,1.076,0))
	bone("Recoil","AimPivot",origin)
	bone("WeaponSocket","Recoil",origin)
	for s in [-1,1]:
		var suffix = "R" if s>0 else "L"
		bone("UpperArm"+suffix,"Recoil",Vector3(.243*s,1.061,0))
		shell(Vector3.ZERO,[[-.349,.077,.083],[-.138,.094,.101],[.032,.086,.09]],CLOTH)
		var tilt=Basis(Vector3.BACK,s*.29)
		shell(Vector3(.019*s,0,0),[[-.136,.116,.129],[-.092,.121,.131],[.04,.096,.097],[.071,.058,.065]],ARMOR,tilt)
		shell(Vector3(.019*s,0,0),[[-.137,.118,.13],[-.113,.124,.134]],PLATE,tilt)
		bone("Forearm"+suffix,"UpperArm"+suffix,Vector3(.243*s,.735,0))
		shell(Vector3.ZERO,[[-.33,.062,.069],[-.098,.092,.099],[.044,.078,.08]],WEB)
		shell(Vector3.ZERO,[[-.245,.078,.081],[-.092,.096,.103]],PLATE)
		shell(Vector3.ZERO,[[-.088,.1,.106],[-.014,.102,.108],[.025,.083,.089]],ARMOR)
		bone("Hand"+suffix,"WeaponSocket",Vector3(0,1.076,0))
		var p = Vector3(0,-.019,0) if s>0 else Vector3(0,.002,-.355)
		shell(p,[[-.063,.062,.062],[.031,.076,.071],[.059,.058,.055]],WEB)
		box(p+Vector3(-.058*s,.031,0),Vector3(.035,.059,.074),PLATE)

	var root=Node3D.new()
	root.name="Rifleman"
	attach(root,rig,"Skeleton3D")
	var body=attach(rig,MeshInstance3D.new(),"Soldier")
	body.mesh=finish_surface(UNIT+"soldier.res")
	var arrays=body.mesh.surface_get_arrays(0)
	var colors=arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		match colors[i].to_html(false):
			CLOTH: colors[i]=Color("762a37")
			ARMOR: colors[i]=Color("c23738")
			PLATE: colors[i]=Color("e45546")
	arrays[Mesh.ARRAY_COLOR]=colors
	var red=ArrayMesh.new()
	red.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	red.surface_set_material(0,body.mesh.surface_get_material(0))
	var result=ResourceSaver.save(red,UNIT+"soldier_red.res",ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)
	print("Soldier triangles: ", arrays[Mesh.ARRAY_INDEX].size()/3)
	if mesh_only:
		root.free()
		return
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
	var mesh_only = "--mesh-only" in OS.get_cmdline_user_args()
	if not mesh_only:
		rifle()
	soldier(mesh_only)
	quit()



