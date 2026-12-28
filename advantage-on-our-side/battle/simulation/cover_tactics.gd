extends RefCounted
## One reservation per position. Points are in battlefield coordinates.
var slots: Array[Dictionary] = []
var cars: Array[Transform3D] = []
var field
var assignments := {}

func setup(board,objects):
	field=board
	for car in objects:
		if car is Node3D and car.has_method("bullet_hit"):
			var frame=board.get_parent().global_transform.affine_inverse()*car.global_transform
			cars.append(frame)
	for frame in cars:
		for side in [-1.,1.]:
			for low in [false,true]:
				var origin=(frame*Vector3(side*1.99,0,1.48 if low else -1.47)).slide(Vector3.UP)
				var peek=origin if low else (frame*Vector3(side*1.99,0,-2.59)).slide(Vector3.UP)
				if not clear(origin) or not clear(peek) or not walkable(origin,peek): continue
				slots.append({"low":low,"origin":origin,"peek":peek,"user":null,
					"lean":-side,"outward":frame.basis.x.normalized()*side})
	_build_routes()

# Cache a visibility graph of walkable corners. Both teams can route around
# the same cars, including when the destination is on the far side of the map.
var corners: Array[Vector3]=[]
var edges: Array=[]
const FOOTPRINT=AABB(Vector3(-1.33,-1,-2.42),Vector3(2.66,2,4.84))

func walkable(a: Vector3,b: Vector3) -> bool:
	for frame in cars:
		var inv=frame.affine_inverse()
		if FOOTPRINT.intersects_segment(inv*a,inv*b)!=null: return false
	return true

func _build_routes():
	for frame in cars:
		for x in [-1.44,1.44]:
			for z in [-2.53,2.53]:
				var p=(frame*Vector3(x,0,z)).slide(Vector3.UP)
				if clear(p): corners.append(p)
	for i in corners.size():
		edges.append([])
		for j in i:
			if walkable(corners[i],corners[j]):
				edges[i].append(j)
				edges[j].append(i)

func route(start: Vector3,goal: Vector3) -> Array:
	if walkable(start,goal): return [goal]
	var costs=[]
	var prev=[]
	var open=[]
	for i in corners.size():
		open.append(i)
		prev.append(-1)
		costs.append(start.distance_to(corners[i]) if walkable(start,corners[i]) else INF)
	var best=INF
	var last=-1
	while not open.is_empty():
		var i=open[0]
		for k in open:
			if costs[k]<costs[i]: i=k
		open.erase(i)
		if costs[i]>=best: break
		var total=costs[i]+goal.distance_to(corners[i])
		if total<best and walkable(corners[i],goal):
			best=total
			last=i
		for j in edges[i]:
			var d=costs[i]+corners[i].distance_to(corners[j])
			if d<costs[j]:
				prev[j]=i
				costs[j]=d
	if last<0: return []
	var path=[goal]
	while last>=0:
		path.push_front(corners[last])
		last=prev[last]
	return path

func clear(point: Vector3) -> bool:
	if not field.inside(point): return false
	for car in cars:
		var local=car.affine_inverse()*point
		if absf(local.x)<1.33 and absf(local.z)<2.42: return false
	return true

func release(u):
	if assignments.has(u):
		assignments[u].user=null
		assignments.erase(u)

func usable(u,slot,enemy) -> bool:
	if slot.user!=null and slot.user!=u: return false
	var toward=enemy.position-slot.origin
	if toward.dot(slot.outward)>=0: return false
	# A valid position must screen the soldier when pulled back.
	return not u.clear_shot(slot.origin+Vector3.UP*(.64 if slot.low else 1.05),enemy.get_aim_point())

func find_slot(u,enemy):
	if assignments.has(u): return assignments[u]
	var best=null
	var nearest=INF
	for slot in slots:
		var cost=u.position.distance_squared_to(slot.origin)
		if cost>36. or cost>=nearest or not usable(u,slot,enemy): continue
		if not walkable(u.position,slot.origin): continue
		# Prefer a firing position, but a defensive position is useful even
		# when the first contact is still outside weapon range.
		if not u.can_attack_from(slot.peek,enemy): cost+=37.
		if cost>=nearest: continue
		best=slot
		nearest=cost
	if best!=null:
		best.user=u
		best.phase="approach"
		best.wait=0.
		best.hold_remaining=0.
		assignments[u]=best
	return best

func step(u,slot,dt: float,can_fire: bool,speed: float) -> Vector3:
	var goal: Vector3=slot.origin
	slot.wait-=dt
	if slot.phase!="approach":
		slot.hold_remaining=maxf(0.,slot.hold_remaining-dt)
	if not can_fire and slot.phase in ["expose","fire"]:
		slot.phase="return"
	if slot.phase=="approach" or slot.phase=="return":
		if u.position.distance_to(goal)<.045:
			if slot.phase=="approach":
				slot.hold_remaining=randf_range(8.,10.)
			slot.phase="hide"
			slot.wait=randf_range(.53,1.05)
	elif slot.phase=="hide":
		if can_fire and slot.wait<=0.:
			slot.phase="expose"
	elif slot.phase=="expose":
		if u.position.distance_to(slot.peek)<.045 and u.crouch<.01:
			slot.phase="fire"
			slot.wait=randf_range(.87,1.28)
	elif slot.phase=="fire" and slot.wait<=0.:
		slot.phase="return"
	var exposed=slot.phase=="expose" or slot.phase=="fire"
	if exposed: goal=slot.peek
	u.cover_state=slot.phase
	var tilt=0.
	if exposed and not slot.low: tilt=slot.lean
	u.take_cover(slot.low and slot.phase=="hide",tilt)
	return (goal-u.position).limit_length(speed*dt)/dt

