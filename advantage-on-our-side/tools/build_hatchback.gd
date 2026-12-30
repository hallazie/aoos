extends SceneTree
## 生成两厢车的车身和车轮网格并组装场景，运行时会覆盖对应资源。

const DIR="res://prefabs/vehicles/hatchback/"
const RED="cf2728"
const BRIGHT="f44334"
const BLACK="24232c"
const RUBBER="191923"
const CHROME="b8c4cb"
var st: SurfaceTool

func begin():
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func face(points,color,inside):
	for i in range(1,points.size()-1):
		var a=points[0]
		var b=points[i]
		var c=points[i+1]
		var normal=(c-a).cross(b-a).normalized()
		if normal.dot(a-inside)<0:
			normal=-normal
			var tmp=b
			b=c
			c=tmp
		st.set_normal(normal)
		st.set_color(Color(color))
		for p in [a,b,c]: st.add_vertex(p)

func bridge(a,b,colors,center):
	for i in a.size():
		var j=(i+1)%a.size()
		face([a[i],a[j],b[j],b[i]],colors[i%colors.size()],center)

func box(p,size,color,rot=Basis.IDENTITY):
	var lo=[]
	var hi=[]
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		for side in [-1,1]:
			var pt=p+rot*(Vector3(corner.x,side,corner.y)*size*.5)
			if side<0: lo.append(pt)
			else: hi.append(pt)
	bridge(lo,hi,[color],p)
	face(lo,color,p)
	face(hi,color,p)

func disc(p,r,w,color,axis=Vector3.RIGHT,n=16):
	var lo=[]
	var hi=[]
	for i in n:
		var offset=Vector3.UP.rotated(axis,TAU*i/n)*r
		lo.append(p+offset-axis*w*.5)
		hi.append(p+offset+axis*w*.5)
	bridge(lo,hi,[color],p)
	face(lo,color,p)
	face(hi,color,p)

func ring(y,x,rear,front,d):
	return [Vector3(-x+d,y,rear),Vector3(x-d,y,rear),Vector3(x,y,rear+d),
		Vector3(x,y,front-d),Vector3(x-d,y,front),Vector3(-x+d,y,front),
		Vector3(-x,y,front-d),Vector3(-x,y,rear+d)]

func save_mesh(path):
	st.index()
	var mesh=st.commit()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.53
	mesh.surface_set_material(0,mat)
	var result=ResourceSaver.save(mesh,DIR+path)
	assert(result==OK)
	return load(DIR+path)

func wheel():
	begin()
	disc(Vector3.ZERO,.375,.245,RUBBER,Vector3.RIGHT,20)
	for s in [-1,1]:
		for band in [[.12,.341,.033,"292732"],[.14,.233,.026,BLACK],[.158,.203,.029,CHROME],[.177,.149,.018,"68717c"],[.19,.116,.019,"dce3df"]]:
			disc(Vector3(s*band[0],0,0),band[1],band[2],band[3])
		for i in 5:
			disc(Vector3(.19*s,.091*cos(i*TAU/5),.091*sin(i*TAU/5)),.013,.025,"848b93",Vector3.RIGHT,6)
	return save_mesh("wheel.res")

func shell():
	begin()
	var base=ring(.235,.79,-1.87,1.89,.13)
	var sill=ring(.335,.84,-1.94,1.96,.12)
	var belt=ring(.805,.895,-1.955,1.965,.115)
	var hood=ring(.895,.815,-1.88,1.87,.095)
	var glass=ring(.92,.812,-1.79,.72,.09)
	var top=ring(1.493,.695,-1.245,.225,.072)
	var roof=ring(1.555,.637,-1.19,.17,.072)
	var center=Vector3(0,.55,0)
	face(base,BLACK,center)
	bridge(base,sill,["82222a"],center)
	bridge(sill,belt,[RED,"b42226","bd2429",RED,RED,RED,"bd2429","b42226"],center)
	bridge(belt,hood,[BRIGHT],center)
	face(hood,BRIGHT,center)
	bridge(glass,top,["303745",RED,"29313f",RED,"506074",RED,"29313f",RED],Vector3(0,1,-.48))
	bridge(top,roof,[RED],Vector3(0,1.29,-.44))
	face(roof,BRIGHT,center)
	box(Vector3(0,.906,1.28),Vector3(1.38,.036,1.07),RED)
	box(Vector3(0,.928,.873),Vector3(.77,.015,.119),BLACK)
	for i in 8:
		box(Vector3(.09*i-.315,.94,.873),Vector3(.016,.009,.113),"4c4752")
	box(Vector3(0,.632,1.974),Vector3(1.54,.301,.037),BLACK)
	box(Vector3(0,.383,1.976),Vector3(1.83,.118,.132),"34313b")
	box(Vector3(0,.266,1.944),Vector3(1.54,.106,.107),RED)
	box(Vector3(0,.351,2.05),Vector3(.435,.149,.017),RUBBER)
	for x in [-.12,-.057,.015,.094]:
		box(Vector3(x,.35,2.061),Vector3(.032,.079,.007),CHROME,Basis(Vector3.BACK,-.2))
	disc(Vector3(0,.63,2.003),.077,.028,CHROME,Vector3.BACK,6)
	box(Vector3(0,.396,-1.985),Vector3(1.827,.146,.135),BLACK)
	box(Vector3(0,.68,-1.964),Vector3(1.53,.226,.051),BLACK)
	box(Vector3(0,.648,-2.001),Vector3(.4,.136,.026),"e5c684")
	box(Vector3(0,1.508,-1.265),Vector3(1.42,.046,.197),RED)
	box(Vector3(.334,1.69,-.854),Vector3(.018,.365,.018),BLACK,Basis(Vector3.RIGHT,-.46))
	for s in [-1,1]:
		for lamp in [[.175,2.002,BLACK],[.148,2.022,CHROME],[.122,2.039,"fff3d3"]]:
			disc(Vector3(s*.591,.637,lamp[1]),lamp[0],.026,lamp[2],Vector3.BACK)
		box(Vector3(s*.616,.383,2.047),Vector3(.257,.056,.019),"f49a41")
		box(Vector3(s*.54,.677,-2.002),Vector3(.399,.135,.028),"f54836")
		box(Vector3(s*.693,.677,-2.022),Vector3(.109,.133,.02),"ff9532")
		box(Vector3(s*.84,.284,0),Vector3(.094,.11,1.758),BLACK)
		box(Vector3(s*.9,.63,1.756),Vector3(.016,.062,.094),"ffb148")
		box(Vector3(s*.76,1.201,-.743),Vector3(.047,.62,.109),BLACK,Basis(Vector3.BACK,s*.2))
		box(Vector3(s*.762,1.2,-1.273),Vector3(.06,.64,.236),RED,Basis(Vector3.BACK,s*.2)*Basis(Vector3.RIGHT,.55))
		for z in [-.78,.61]:
			box(Vector3(s*.872,.577,z),Vector3(.014,.468,.017),"7e222a",Basis(Vector3.BACK,s*-.112))
		box(Vector3(s*.895,.758,-.581),Vector3(.037,.056,.215),BLACK)
		box(Vector3(s*.899,1.017,.47),Vector3(.255,.067,.073),BLACK)
		box(Vector3(s*1.005,1.073,.46),Vector3(.217,.143,.14),RED)
		box(Vector3(s*1.005,1.073,.386),Vector3(.187,.111,.015),"708699")
		for z in [-1.233,1.247]:
			for i in 6:
				var t=PI*(i+.5)/6.
				var p=Vector3(s*.902,.361+.431*sin(t),z+.431*cos(t))
				box(p,Vector3(.124,.236,.094),BLACK,Basis(Vector3.RIGHT,-t))
	return save_mesh("body.res")

func _initialize():
	var root=Node3D.new()
	root.name="Hatchback"
	root.set_script(load("res://scripts/vehicles/hatchback/hatchback.gd"))
	var body=MeshInstance3D.new()
	body.name="Body"
	body.mesh=shell()
	root.add_child(body)
	body.owner=root
	var tire=wheel()
	for s in [-1,1]:
		for front in [true,false]:
			var node=MeshInstance3D.new()
			node.mesh=tire
			node.name=("Front" if front else "Rear")+("Left" if s<0 else "Right")
			node.position=Vector3(s*.831,.375,1.247 if front else -1.233)
			root.add_child(node)
			node.owner=root
	for high in [false,true]:
		var block=StaticBody3D.new()
		block.name="Cabin" if high else "Engine"
		block.collision_layer=1 | (1<<19)
		block.position=Vector3(0,.772 if high else .465,-.622 if high else 1.36)
		root.add_child(block)
		block.owner=root
		var collider=CollisionShape3D.new()
		collider.shape=BoxShape3D.new()
		collider.shape.size=Vector3(1.79,1.544 if high else .93,2.684 if high else 1.28)
		block.add_child(collider)
		collider.owner=root
	var scene=PackedScene.new()
	var err=scene.pack(root)
	assert(err==OK)
	err=ResourceSaver.save(scene,DIR+"hatchback.tscn")
	assert(err==OK)
	root.free()
	quit()
