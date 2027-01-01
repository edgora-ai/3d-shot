extends RefCounted

const TOON = preload("res://shaders/toon.gdshader")
const INK = preload("res://shaders/outline.gdshader")
const FOLIAGE = preload("res://shaders/foliage.gdshader")
const TREE_CANOPY = preload("res://shaders/tree_canopy.gdshader")
const TREE_CANOPY_MOBILE = preload("res://shaders/tree_canopy_mobile.gdshader")
const TREE_BARK = preload("res://shaders/tree_bark.gdshader")
const ARCO_GLASS = preload("res://shaders/arco_glass.gdshader")
const ARCO_CONCRETE = preload("res://shaders/arco_concrete.gdshader")
const BLOB_SHADOW = preload("res://shaders/blob_shadow.gdshader")
const ARCH_CONC_DIFF = preload("res://assets/arch/concrete_diff.jpg")
const ARCH_CONC_NOR = preload("res://assets/arch/concrete_nor.jpg")
const ARCH_METAL_DIFF = preload("res://assets/arch/metal_diff.jpg")
var shapes: Dictionary = {}
var paints: Dictionary = {}
var fused_meshes := {}
var palette := {}
var batches: Dictionary = {}
var glb_meshes: Dictionary = {}
var glb_batches: Dictionary = {}
var batch_enabled := true
var ink := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var arco_glass_mats: Array[ShaderMaterial] = []
var shadow := ShaderMaterial.new()
var outline := false

func _init():
	ink.shader = INK
	glass.shader = TOON
	glass.set_shader_parameter("windows", true)
	shadow.shader = BLOB_SHADOW
	shapes.box = BoxMesh.new()
	shapes.flat = PlaneMesh.new()
	shapes.flat.size = Vector2.ONE
	for key in ["orb", "rock", "fruit", "gem"]:
		var mesh := SphereMesh.new()
		mesh.radial_segments = {"orb":16, "rock":8, "fruit":10, "gem":5}[key]
		mesh.rings = {"orb":10, "rock":4, "fruit":6, "gem":1}[key]
		shapes[key] = mesh
	shapes.boulder = make_rock_mesh(9,5,.25)
	shapes.crag = make_rock_mesh(8,5,.32)
	shapes.leaf_tuft = make_foliage_cluster()
	shapes.palm_frond = make_palm_frond()
	shapes.pine_tier = make_pine_tier()
	shapes.flared_trunk = make_flared_trunk()
	for key in ["tube", "cone", "trunk", "hex", "spire"]:
		var mesh := CylinderMesh.new()
		mesh.height = 1.0
		mesh.radial_segments = {"tube":16, "cone":10, "trunk":7, "hex":6, "spire":4}[key]
		mesh.rings = 0
		mesh.top_radius = {"tube":.5, "cone":0.0, "trunk":.25, "hex":.5, "spire":0.0}[key]
		shapes[key] = mesh
	var hoop := TorusMesh.new()
	hoop.inner_radius = .443
	hoop.outer_radius = .50
	hoop.rings = 44
	hoop.ring_segments = 6
	shapes.ring = hoop

func paint(c, glow: float = 0.0, kind: String = "") -> ShaderMaterial:
	if kind == "window":
		return glass
	if kind in ["foliage","palm","pine_leaf"]:
		var fkey := "fol:"+kind
		if not paints.has(fkey):
			var fm := ShaderMaterial.new()
			fm.shader = FOLIAGE
			fm.set_shader_parameter("palm", kind == "palm")
			fm.set_shader_parameter("pine", kind == "pine_leaf")
			paints[fkey] = fm
		return paints[fkey]
	if not palette.is_empty(): c = palette.get(c,c)
	var key := str(c, ":", glow, ":", kind, ":", outline)
	if not paints.has(key):
		var m := ShaderMaterial.new()
		m.shader = TOON
		var col: Color = Color(c) if c is String else c
		m.set_shader_parameter("tint", col)
		m.set_shader_parameter("glow", glow)
		m.set_shader_parameter("leaf", kind == "leaf")
		m.set_shader_parameter("lacquer", kind == "lacquer")
		if outline:
			m.set_shader_parameter("rim", .18)
			if glow == 0.0:
				m.next_pass = ink
		paints[key] = m
	return paints[key]

func node(parent: Node, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	return n

func mesh_node(parent: Node, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	parent.add_child(n)
	n.position = at
	return n

func piece(parent: Node, key: String, pos: Vector3, size: Vector3, c, glow := 0.0, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := mesh_node(parent, shapes[key], paint(c, glow), pos)
	m.rotation = rot
	m.scale = size
	if glow > 0.0:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func from_y(v: Vector3) -> Basis:
	var y := v.normalized()
	var x := y.cross(Vector3.BACK if absf(y.z)<.98 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

func line(parent: Node, a: Vector3, b: Vector3, width: float, c, glow := 0.0, key := "tube") -> MeshInstance3D:
	var m := piece(parent, key, (a+b)*.5, Vector3.ONE, c, glow)
	m.basis = from_y(b-a).scaled_local(Vector3(width,a.distance_to(b),width))
	return m

func blob(parent: Node, size: Vector2, chassis := false) -> MeshInstance3D:
	var m := mesh_node(parent, shapes.flat, shadow)
	m.scale = Vector3(size.x,1.,size.y)
	if chassis: m.set_instance_shader_parameter("chassis",true)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

func array_mesh(verts: PackedVector3Array, indices: PackedInt32Array, normals := PackedVector3Array(), uvs := PackedVector2Array(), secondary := PackedVector2Array(), lods := {}) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	if not normals.is_empty(): arrays[Mesh.ARRAY_NORMAL] = normals
	if not uvs.is_empty(): arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not secondary.is_empty(): arrays[Mesh.ARRAY_TEX_UV2] = secondary
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	return mesh

func sphere_lod(source: SphereMesh) -> ArrayMesh:
	var coarse := SphereMesh.new()
	coarse.radial_segments = 6
	coarse.rings = 2
	return mesh_lod(source,coarse,.4)

func make_rock_mesh(segs: int, rings: int, jagged: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var stride := segs+1
	for r in rings+1:
		var v := float(r)/rings
		var phi := v*PI
		var sy := cos(phi)
		var sr := sin(phi)
		for s in segs+1:
			var u := float(s)/segs
			var theta := u*TAU
			var d := Vector3(cos(theta)*sr,sy,sin(theta)*sr)
			# Deterministic planar faceting & natural weathered crag relief
			var disp := 1.0+jagged*(.48*sin(d.x*3.7+d.z*2.9)*cos(d.y*3.1+.5)+.32*sin(d.y*5.3-d.x*4.1)+.20*cos(d.z*6.7+d.y*4.3))
			# Gently flatten top for mossy tabletop boulder look
			if d.y>.42: disp *= 1.-.14*(d.y-.42)
			verts.append(d*(.5*disp))
			normals.append(Vector3.ZERO)
	for r in rings:
		for s in segs:
			var a := r*stride+s
			var b := a+1
			var c := a+stride
			var d := c+1
			indices.append_array([a,c,b,b,c,d])
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var n := (verts[c]-verts[a]).cross(verts[b]-verts[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	return array_mesh(verts,indices,normals)

func make_foliage_cluster() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var coarse := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40917
	var card_count := 7
	for i in card_count:
		# Fibonacci hemisphere/sphere distribution of painterly outward-facing leaf cards
		var t := (float(i)+.5)/card_count
		var phi := acos(clampf(1.-1.68*t,-.78,1.))
		var theta := i*2.399963
		var dir := Vector3(sin(phi)*cos(theta),cos(phi)*.88+.10,sin(phi)*sin(theta)).normalized()
		var center := dir*rng.randf_range(.18,.38)
		var card_size := rng.randf_range(.74,.96)
		var up := Vector3.UP if absf(dir.y)<.9 else Vector3.RIGHT
		var right := dir.cross(up).normalized()
		var tangent := right.cross(dir).normalized()
		var spin := rng.randf()*TAU
		var rx := (right*cos(spin)+tangent*sin(spin))*card_size
		var ry := (-right*sin(spin)+tangent*cos(spin))*card_size
		var k := verts.size()
		# Slightly cupped 4-corner card with spherical outward normal for silky Ghibli lighting!
		var corners := [center-rx-ry-dir*.08,center+rx-ry-dir*.08,center+rx+ry+dir*.06,center-rx+ry+dir*.06]
		for c_pos in corners:
			verts.append(c_pos)
			normals.append((c_pos+Vector3.UP*.24).normalized())
		uvs.append_array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)])
		indices.append_array([k,k+2,k+1,k,k+3,k+2])
		if i<3: coarse.append_array([k,k+1,k+2,k,k+2,k+3])
	return array_mesh(verts,indices,normals,uvs,PackedVector2Array(),{.14:coarse})

func make_palm_frond() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs := 4
	for i in segs+1:
		var t := float(i)/segs
		# Lush wide arched tropical coconut palm frond
		var z := t*1.0
		var y := sin(t*PI*.78)*.26 - t*t*.42
		var w := sin(pow(t,.65)*PI)*.54
		var fold := .065*w
		var k := verts.size()
		verts.append(Vector3(-w,y-fold,z))
		verts.append(Vector3(0.,y+fold*.7,z))
		verts.append(Vector3(w,y-fold,z))
		var up := Vector3(0.,1.,.25*t).normalized()
		normals.append((up+Vector3(-.38,0.,0.)).normalized())
		normals.append(up)
		normals.append((up+Vector3(.38,0.,0.)).normalized())
		uvs.append(Vector2(0.,t))
		uvs.append(Vector2(.5,t))
		uvs.append(Vector2(1.,t))
		if i>0:
			var p := k-3
			indices.append_array([p,p+1,k+1,p,k+1,k,p+1,p+2,k+2,p+1,k+2,k+1])
	return array_mesh(verts,indices,normals,uvs)

func make_pine_tier() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var boughs := 7
	for i in boughs:
		var a := TAU*i/boughs+(i%2)*.14
		var dir := Vector3(cos(a),0.,sin(a))
		var side := Vector3(-dir.z,0.,dir.x)
		var lift := .14 if i%2==0 else .04
		var reach := .64 if i%2==0 else .54
		var drop := -.26 if i%2==0 else -.32
		var half_w := .34
		var k := verts.size()
		var p0 := Vector3(0.,lift+.18,0.)-side*.12
		var p1 := Vector3(0.,lift+.18,0.)+side*.12
		var p2 := dir*reach+Vector3(0.,drop,0.)+side*half_w
		var p3 := dir*reach+Vector3(0.,drop,0.)-side*half_w
		verts.append_array([p0,p1,p2,p3])
		var n := (Vector3.UP+dir*.45).normalized()
		normals.append_array([n,n,n,n])
		uvs.append_array([Vector2(.15,0.),Vector2(.85,0.),Vector2(1.,1.),Vector2(0.,1.)])
		indices.append_array([k,k+2,k+1,k,k+3,k+2])
	return array_mesh(verts,indices,normals,uvs)

func make_flared_trunk() -> ArrayMesh:
	# Organic tapered tree trunk with flared buttress roots gripping the earth
	var rings := [
		[-.50,.86,.86,0.,0.],[-.28,.48,.48,.01,-.01],
		[.12,.35,.35,.03,.02],[.52,.20,.20,0.,.02]
	]
	var sides := 6
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for j in rings.size():
		var r: Array = rings[j]
		for i in sides:
			var a := TAU*i/sides
			var flare := 1.0+(.28*cos(a*4.) if j==0 else (.12*cos(a*4.) if j==1 else 0.))
			verts.append(Vector3(sin(a)*r[1]*flare+r[4],r[0],cos(a)*r[2]*flare+r[3]))
			normals.append(Vector3.ZERO)
			if j>0:
				var v := (j-1)*sides+i
				var w := (j-1)*sides+(i+1)%sides
				indices.append_array([v,v+sides,w+sides,v,w+sides,w])
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var d := indices[i+2]
		var n := (verts[d]-verts[a]).cross(verts[b]-verts[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[d] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	return array_mesh(verts,indices,normals)

func make_butterfly_mesh() -> ArrayMesh:
	var verts := PackedVector3Array([
		Vector3(0., 0., -0.55), Vector3(0., 0., 0.55),
		Vector3(-1.05, 0.14, -0.78), Vector3(-0.88, 0.06, 0.62),
		Vector3( 1.05, 0.14, -0.78), Vector3( 0.88, 0.06, 0.62),
	])
	var indices := PackedInt32Array([0, 2, 1, 1, 2, 3, 0, 1, 4, 1, 5, 4])
	var normals := PackedVector3Array()
	normals.resize(6); normals.fill(Vector3.UP)
	return array_mesh(verts, indices, normals)

func make_sunbeam_mesh() -> ArrayMesh:
	# Open capless tapered light-shaft frustum (ZERO solid cylinder top/bottom caps!)
	var segs := 18
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for r in 2:
		var y := -0.5 if r == 0 else 0.5
		var rad := 0.85 if r == 0 else 0.42
		for s in segs + 1:
			var a := TAU * float(s) / float(segs)
			verts.append(Vector3(cos(a) * rad, y, sin(a) * rad))
			normals.append(Vector3(cos(a), 0.18, sin(a)).normalized())
	var stride := segs + 1
	for s in segs:
		indices.append_array([s, s + 1, s + stride, s + 1, s + stride + 1, s + stride])
	return array_mesh(verts, indices, normals)

func make_waterfall_mesh(width: float, height: float, curve_out: float) -> ArrayMesh:
	# Curved parabolic plunging waterfall ribbon (Y: 0 crest -> -height plunge pool, bulging forward +Z!)
	var cols := 10
	var rows := 18
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for r in rows + 1:
		var v := float(r) / float(rows) # 0 top crest -> 1 bottom plunge pool
		var y := -v * height
		var z := sin(v * PI * 0.62) * curve_out + v * curve_out * 0.45
		var w_cur := width * (0.86 + 0.34 * v)
		for c in cols + 1:
			var u := float(c) / float(cols)
			var x := (u - 0.5) * w_cur
			var billow := sin(u * PI) * 0.32 * sin(v * PI)
			verts.append(Vector3(x, y, z + billow))
			normals.append(Vector3((u - 0.5) * 0.4, 0.25, 1.0).normalized())
			uvs.append(Vector2(u, v))
	var stride := cols + 1
	for r in rows:
		for c in cols:
			var a := r * stride + c
			indices.append_array([a, a + 1, a + stride, a + 1, a + stride + 1, a + stride])
	return array_mesh(verts, indices, normals, uvs)

func make_jellyfish_mesh() -> ArrayMesh:
	# Multi-part Moon Jellyfish: translucent sculpted bell (UV2.x=0), glowing clover organs (UV2.x=1), trailing tentacles (UV2.x=2)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	# 1. Translucent umbrella bell dome
	var segs := 24
	var rings := 10
	for r in rings+1:
		var v := float(r)/rings # 0 at bottom scalloped rim, 1 at top crown
		var rad := sin(pow(1.-v,.72)*PI*.58)*1.05
		var y := sin(v*PI*.5)*.62 - .06*(1.-v)
		for s in segs+1:
			var u := float(s)/segs
			var a := u*TAU
			var scallop := 1.0+.055*sin(a*12.)*(1.-v)
			var p := Vector3(cos(a)*rad*scallop,y,sin(a)*rad*scallop)
			verts.append(p)
			normals.append(Vector3(cos(a)*(1.-v*.65),v*.85+.18,sin(a)*(1.-v*.65)).normalized())
			uvs.append(Vector2(u,v))
			uv2s.append(Vector2(0.,0.))
	var stride := segs+1
	for r in rings:
		for s in segs:
			var a := r*stride+s
			var b := a+1
			var c := a+stride
			var d := c+1
			indices.append_array([a,b,c,b,d,c])
	# 2. Four glowing internal moon-jellyfish horseshoe clover rings
	for lobe in 4:
		var la := lobe*PI*.5+PI*.25
		var center := Vector3(cos(la)*.32,.34,sin(la)*.32)
		var ring_segs := 10
		var base_idx := verts.size()
		for j in ring_segs+1:
			var t := float(j)/ring_segs
			var ang := t*TAU
			var inner := center+Vector3(cos(ang)*.10,0.,sin(ang)*.10)
			var outer := center+Vector3(cos(ang)*.22,-.04,sin(ang)*.22)
			verts.append_array([inner,outer])
			normals.append_array([Vector3.UP,Vector3.UP])
			uvs.append_array([Vector2(t,0.),Vector2(t,1.)])
			uv2s.append_array([Vector2(1.,0.),Vector2(1.,0.)])
			if j>0:
				var k := base_idx+j*2
				indices.append_array([k-2,k-1,k,k-1,k+1,k])
	# 3. 14 delicate trailing outer tentacles + 4 central ruffled oral ribbons
	for i in 18:
		var is_oral := i>=14
		var ang := (TAU*i/14. if not is_oral else TAU*(i-14)/4.+.4)
		var r0 := .18 if is_oral else .86
		var length := 2.35 if is_oral else 2.85+(i%3)*.45
		var half_w := .11 if is_oral else .024
		var t_segs := 12
		var base_idx := verts.size()
		var tang := Vector3(-sin(ang),0.,cos(ang))
		for j in t_segs+1:
			var t := float(j)/t_segs
			var w := half_w*(1.-t*.72)*(1.+.35*sin(t*14.) if is_oral else 1.)
			var cx := cos(ang)*(r0*(1.-t*.22)) + sin(t*4.+i)*.07
			var cz := sin(ang)*(r0*(1.-t*.22)) + cos(t*3.5+i)*.07
			var cy := (.20 if is_oral else -.03) - t*length
			var mid := Vector3(cx,cy,cz)
			verts.append_array([mid-tang*w,mid+tang*w])
			var n := Vector3(cos(ang),0.,sin(ang))
			normals.append_array([n,n])
			uvs.append_array([Vector2(0.,t),Vector2(1.,t)])
			uv2s.append_array([Vector2(2.,0.),Vector2(2.,0.)])
			if j>0:
				var k := base_idx+j*2
				indices.append_array([k-2,k,k-1,k-1,k,k+1])
	return array_mesh(verts,indices,normals,uvs,uv2s)

func make_rainbow_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs := 48
	var r_inner := 215.
	var r_outer := 248.
	for i in segs+1:
		var t := float(i)/segs
		var a := lerpf(.08,PI-.08,t)
		var ca := cos(a)
		var sa := sin(a)
		verts.append_array([Vector3(ca*r_inner,sa*r_inner,0.),Vector3(ca*r_outer,sa*r_outer,0.)])
		normals.append_array([Vector3.BACK,Vector3.BACK])
		uvs.append_array([Vector2(t,0.),Vector2(t,1.)])
		if i>0:
			var k := i*2
			indices.append_array([k-2,k,k-1,k-1,k,k+1])
	return array_mesh(verts,indices,normals,uvs)

func tree_lod(source: CylinderMesh) -> ArrayMesh:
	var coarse := source.duplicate() as CylinderMesh
	coarse.radial_segments = 4
	return mesh_lod(source,coarse,.29)

func mesh_lod(source: PrimitiveMesh, coarse: PrimitiveMesh, threshold: float) -> ArrayMesh:
	var near_arrays := source.surface_get_arrays(0)
	var far_arrays := coarse.surface_get_arrays(0)
	var vertices: PackedVector3Array = near_arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = near_arrays[Mesh.ARRAY_NORMAL]
	var distant: PackedInt32Array = far_arrays[Mesh.ARRAY_INDEX]
	for index in distant.size(): distant[index] += vertices.size()
	vertices.append_array(far_arrays[Mesh.ARRAY_VERTEX])
	normals.append_array(far_arrays[Mesh.ARRAY_NORMAL])
	var surfaces := []
	surfaces.resize(Mesh.ARRAY_MAX)
	surfaces[Mesh.ARRAY_VERTEX] = vertices
	surfaces[Mesh.ARRAY_NORMAL] = normals
	surfaces[Mesh.ARRAY_INDEX] = near_arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surfaces,[],{threshold:distant})
	return mesh

# Each elliptical section is [height, half width, half depth, z offset, x offset, front drop].
func loft(parent: Node, rings: Array, c, sides := 12, glow := 0.0) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var indices := PackedInt32Array()
	var normals := PackedVector3Array()
	for j in rings.size():
		var r: Array = rings[j]
		for i in sides:
			var a := TAU*i/sides
			var y: float = r[0]
			if r.size()>5 and cos(a)<0.: y -= r[5]*(1.-absf(sin(a)))
			verts.append(Vector3(sin(a)*r[1]+(r[4] if r.size()>4 else 0.),y,cos(a)*r[2]+(r[3] if r.size()>3 else 0.)))
			normals.append(Vector3.ZERO)
			if j>0:
				var v := (j-1)*sides+i
				var w := (j-1)*sides+(i+1)%sides
				indices.append_array([v,v+sides,w+sides,v,w+sides,w])
	for i in range(1,sides-1):
		var top := (rings.size()-1)*sides
		indices.append_array([0,i,i+1,top,top+i+1,top+i])
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var d := indices[i+2]
		var n := (verts[d]-verts[a]).cross(verts[b]-verts[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[d] += n
	for i in normals.size(): normals[i] = normals[i].normalized()
	return mesh_node(parent,array_mesh(verts,indices,normals),paint(c,glow))

# Group static details by mesh, surface and patch so the renderer can cull whole groves.
# Only direct, rigid parts share a draw; moving joints live on child nodes.
func fuse(joint: Node3D, model := ""):
	var groups := {}
	for part in joint.get_children():
		if not part is MeshInstance3D or part.skin!=null: continue
		var mat := part.material_override as ShaderMaterial
		if mat==null or mat.shader!=TOON: continue
		var emissive: bool = mat.get_shader_parameter("glow")>0.
		if not groups.has(emissive): groups[emissive] = []
		groups[emissive].append(part)
	for emissive in groups:
		if groups[emissive].size()<2: continue
		var glow := 0.
		if emissive:
			for part: MeshInstance3D in groups[emissive]: glow = maxf(glow,part.material_override.get_shader_parameter("glow"))
		var key := model+("/light" if emissive else "/body")
		var mesh: ArrayMesh = fused_meshes.get(key)
		if not mesh:
			mesh = merge_parts(groups[emissive],glow)
			if not model.is_empty(): fused_meshes[key] = mesh
		for part: MeshInstance3D in groups[emissive]: part.free()
		var fused := mesh_node(joint,mesh,paint(Color.WHITE,glow))
		if glow>0.: fused.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func merge_parts(parts: Array, glow: float) -> ArrayMesh:
	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: MeshInstance3D in parts:
		var arrays := part.mesh.surface_get_arrays(0)
		var offset := positions.size()
		var tint: Color = part.material_override.get_shader_parameter("tint")
		tint = tint.srgb_to_linear()
		if glow>0.: tint.a = part.material_override.get_shader_parameter("glow")/glow
		var normal_matrix := part.basis.inverse().transposed()
		for vertex in arrays[Mesh.ARRAY_VERTEX]:
			positions.append(part.transform*vertex)
			colors.append(tint)
		for normal in arrays[Mesh.ARRAY_NORMAL]: normals.append((normal_matrix*normal).normalized())
		for index in arrays[Mesh.ARRAY_INDEX]: indices.append(index+offset)
	var surfaces := []
	surfaces.resize(Mesh.ARRAY_MAX)
	surfaces[Mesh.ARRAY_VERTEX] = positions
	surfaces[Mesh.ARRAY_INDEX] = indices
	surfaces[Mesh.ARRAY_NORMAL] = normals
	surfaces[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surfaces)
	return mesh

func stamp(key: String, at: Vector3, size: Vector3, c, rot := Vector3.ZERO, kind := "", glow := 0.0):
	if not batch_enabled: return
	var transform := Transform3D(Basis.from_euler(rot).scaled_local(size),at)
	var g_bucket := roundf(glow * 2.0) * 0.5
	var id := str(key,"/",kind,"/",g_bucket,"/",roundi(at.x/900.),"/",roundi(at.z/900.))
	if not batches.has(id): batches[id] = [key,kind,g_bucket,[],PackedColorArray()]
	var batch: Array = batches[id]
	batch[3].append(transform)
	var color: Color = Color(c) if c is String else c
	batch[4].append(color.srgb_to_linear())

func beam(key: String, a: Vector3, b: Vector3, w: float, c, glow := 0.0):
	stamp(key,(a+b)*.5,Vector3(w,a.distance_to(b),w),c,from_y(b-a).get_euler(),"",glow)

func load_glb_mesh(key: String, scene: PackedScene, leaf_scissor := true) -> Mesh:
	if glb_meshes.has(key): return glb_meshes[key]
	var inst: Node = scene.instantiate()
	var found: Mesh = null
	for n in inst.find_children("*","MeshInstance3D",true,false):
		var mi := n as MeshInstance3D
		if mi and mi.mesh:
			found = mi.mesh.duplicate()
			for s in found.get_surface_count():
				var m := found.surface_get_material(s)
				if m is StandardMaterial3D:
					var sm: StandardMaterial3D = m.duplicate()
					var sname := sm.resource_name.to_lower()
					var is_tree := key in ["tree_hero", "tree_lod", "tree_b", "tree_b_lod", "tree_c", "tree_c_lod", "palm", "palm_lod", "pine", "maple", "maple_lod", "blossom", "snow_pine", "dry_tree"]
					if leaf_scissor and is_tree and ("leaf" in sname or "leaves" in sname or "foliage" in sname or "frond" in sname or "needle" in sname):
						# AAA Stylized Botanical Canopy Shader: spherical canopy normals + living ocean wind + backlit stained-glass SSS!
						var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
						var tmat := ShaderMaterial.new()
						tmat.shader = TREE_CANOPY_MOBILE if is_gles3 else TREE_CANOPY
						if sm.albedo_texture: tmat.set_shader_parameter("albedo_tex", sm.albedo_texture)
						if not is_gles3:
							if sm.normal_texture:
								tmat.set_shader_parameter("normal_tex", sm.normal_texture)
								tmat.set_shader_parameter("has_normal", true)
							else:
								tmat.set_shader_parameter("has_normal", false)
						tmat.set_shader_parameter("alpha_cutoff", 0.36)
						tmat.set_shader_parameter("crown_center_y", 0.64)
						tmat.set_shader_parameter("sphere_blend", 0.82)
						if key == "blossom":
							# Luminous Ghibli Kyoto Sakura: warm ivory-blush sunlit crest -> soft rose-lavender underside!
							tmat.set_shader_parameter("albedo_gain", 0.86)
							tmat.set_shader_parameter("sat_boost", 0.94)
							tmat.set_shader_parameter("sun_tint", Color(1.12, 1.04, 1.02))
							tmat.set_shader_parameter("shadow_tint", Color(0.62, 0.48, 0.66))
							tmat.set_shader_parameter("sss_color", Color(1.0, 0.78, 0.86))
							tmat.set_shader_parameter("sss_strength", 0.62)
							tmat.set_shader_parameter("hue_cool", Color(0.95, 0.90, 1.02))
							tmat.set_shader_parameter("hue_warm", Color(1.08, 1.00, 0.96))
							tmat.set_shader_parameter("wind_sway", 0.16)
							tmat.set_shader_parameter("normal_strength", 0.12)
						elif key in ["maple", "maple_lod"]:
							# Sculpted Kyoto Autumn Maple: glowing amber-gold sunlit crest -> deep burgundy-vermilion interior!
							tmat.set_shader_parameter("albedo_gain", 0.72)
							tmat.set_shader_parameter("sat_boost", 1.02)
							tmat.set_shader_parameter("sun_tint", Color(1.18, 0.98, 0.68))
							tmat.set_shader_parameter("shadow_tint", Color(0.46, 0.19, 0.24))
							tmat.set_shader_parameter("sss_color", Color(1.0, 0.56, 0.18))
							tmat.set_shader_parameter("sss_strength", 0.72)
							tmat.set_shader_parameter("hue_cool", Color(0.94, 0.76, 0.78))
							tmat.set_shader_parameter("hue_warm", Color(1.14, 1.04, 0.72))
							tmat.set_shader_parameter("wind_sway", 0.17)
							tmat.set_shader_parameter("normal_strength", 0.14)
						elif key == "snow_pine":
							tmat.set_shader_parameter("crown_center_y", 0.42)
							tmat.set_shader_parameter("albedo_gain", 1.04)
							tmat.set_shader_parameter("sat_boost", 1.00)
							tmat.set_shader_parameter("sun_tint", Color(1.10, 1.12, 1.14))
							tmat.set_shader_parameter("shadow_tint", Color(0.62, 0.76, 0.92))
							tmat.set_shader_parameter("sss_color", Color(0.82, 0.94, 1.0))
							tmat.set_shader_parameter("sss_strength", 0.42)
							tmat.set_shader_parameter("hue_cool", Color(0.94, 0.98, 1.04))
							tmat.set_shader_parameter("hue_warm", Color(1.04, 1.04, 1.02))
							tmat.set_shader_parameter("wind_sway", 0.08)
							tmat.set_shader_parameter("normal_strength", 0.14)
						elif key == "pine":
							# Layered Alpine Cedar-Pine: warm sunlit olive-pine outer needles -> cool misty blue-spruce shadow!
							tmat.set_shader_parameter("crown_center_y", 0.42)
							tmat.set_shader_parameter("sphere_blend", 0.76)
							tmat.set_shader_parameter("albedo_gain", 0.88)
							tmat.set_shader_parameter("sat_boost", 0.88)
							tmat.set_shader_parameter("sun_tint", Color(1.14, 1.12, 0.84))
							tmat.set_shader_parameter("shadow_tint", Color(0.24, 0.42, 0.50))
							tmat.set_shader_parameter("sss_color", Color(0.66, 0.86, 0.40))
							tmat.set_shader_parameter("sss_strength", 0.54)
							tmat.set_shader_parameter("hue_cool", Color(0.84, 0.96, 1.02))
							tmat.set_shader_parameter("hue_warm", Color(1.08, 1.04, 0.82))
							tmat.set_shader_parameter("wind_sway", 0.12)
							tmat.set_shader_parameter("normal_strength", 0.16)
						elif key in ["palm", "palm_lod"]:
							tmat.set_shader_parameter("crown_center_y", 0.82)
							tmat.set_shader_parameter("sphere_blend", 0.58)
							tmat.set_shader_parameter("albedo_gain", 0.64)
							tmat.set_shader_parameter("sat_boost", 0.96)
							tmat.set_shader_parameter("sun_tint", Color(1.12, 1.08, 0.82))
							tmat.set_shader_parameter("shadow_tint", Color(0.24, 0.46, 0.46))
							tmat.set_shader_parameter("sss_color", Color(0.72, 0.90, 0.36))
							tmat.set_shader_parameter("sss_strength", 0.58)
							tmat.set_shader_parameter("hue_cool", Color(0.86, 0.98, 1.00))
							tmat.set_shader_parameter("hue_warm", Color(1.08, 1.02, 0.82))
							tmat.set_shader_parameter("wind_sway", 0.24)
							tmat.set_shader_parameter("normal_strength", 0.18)
						elif key == "dry_tree":
							# Authentic sun-baked Desert Acacia / Golden-Olive Mesa Juniper!
							tmat.set_shader_parameter("albedo_gain", 0.72)
							tmat.set_shader_parameter("sat_boost", 0.74)
							tmat.set_shader_parameter("sun_tint", Color(1.26, 0.98, 0.58))
							tmat.set_shader_parameter("shadow_tint", Color(0.48, 0.38, 0.26))
							tmat.set_shader_parameter("sss_color", Color(0.96, 0.74, 0.32))
							tmat.set_shader_parameter("sss_strength", 0.38)
							tmat.set_shader_parameter("hue_cool", Color(1.02, 0.92, 0.74))
							tmat.set_shader_parameter("hue_warm", Color(1.22, 0.94, 0.58))
							tmat.set_shader_parameter("wind_sway", 0.11)
							tmat.set_shader_parameter("normal_strength", 0.18)
						elif key in ["tree_b", "tree_b_lod"]:
							# Species B (Ghibli Meadow Camphor): lush sculpted sunlit olive-jade crown -> velvety blue-emerald belly!
							tmat.set_shader_parameter("albedo_gain", 0.62)
							tmat.set_shader_parameter("sat_boost", 0.94)
							tmat.set_shader_parameter("sun_tint", Color(1.12, 1.08, 0.84))
							tmat.set_shader_parameter("shadow_tint", Color(0.24, 0.46, 0.54))
							tmat.set_shader_parameter("sss_color", Color(0.66, 0.86, 0.36))
							tmat.set_shader_parameter("sss_strength", 0.56)
							tmat.set_shader_parameter("hue_cool", Color(0.86, 0.98, 1.04))
							tmat.set_shader_parameter("hue_warm", Color(1.08, 1.02, 0.82))
							tmat.set_shader_parameter("wind_sway", 0.16)
							tmat.set_shader_parameter("normal_strength", 0.14)
						elif key in ["tree_c", "tree_c_lod"]:
							# Species C (Coastal Sun-Dappled Acacia): warm golden-sage sunlit canopy -> deep misty teal shadows!
							tmat.set_shader_parameter("albedo_gain", 0.64)
							tmat.set_shader_parameter("sat_boost", 0.92)
							tmat.set_shader_parameter("sun_tint", Color(1.16, 1.08, 0.80))
							tmat.set_shader_parameter("shadow_tint", Color(0.26, 0.44, 0.50))
							tmat.set_shader_parameter("sss_color", Color(0.74, 0.88, 0.34))
							tmat.set_shader_parameter("sss_strength", 0.56)
							tmat.set_shader_parameter("hue_cool", Color(0.88, 0.98, 0.98))
							tmat.set_shader_parameter("hue_warm", Color(1.10, 1.02, 0.80))
							tmat.set_shader_parameter("wind_sway", 0.17)
							tmat.set_shader_parameter("normal_strength", 0.14)
						else:
							# Species A (Hero Tidefall Coastal Banyan): rich sculptural Pacific emerald with warm sunlit crown crest!
							tmat.set_shader_parameter("albedo_gain", 0.58)
							tmat.set_shader_parameter("sat_boost", 0.96)
							tmat.set_shader_parameter("sun_tint", Color(1.12, 1.08, 0.84))
							tmat.set_shader_parameter("shadow_tint", Color(0.22, 0.44, 0.54))
							tmat.set_shader_parameter("sss_color", Color(0.64, 0.86, 0.38))
							tmat.set_shader_parameter("sss_strength", 0.58)
							tmat.set_shader_parameter("hue_cool", Color(0.84, 0.98, 1.06))
							tmat.set_shader_parameter("hue_warm", Color(1.08, 1.02, 0.84))
							tmat.set_shader_parameter("wind_sway", 0.15)
							tmat.set_shader_parameter("normal_strength", 0.14)
						found.surface_set_material(s, tmat)
						continue
					elif is_tree and not ("coconut" in sname) and ("bark" in sname or "trunk" in sname or "wood" in sname or "branch" in sname or "stem" in sname or not ("leaf" in sname or "leaves" in sname or "foliage" in sname or "frond" in sname or "needle" in sname)):
						# Warm natural botanical bark shader (eliminates burnt-black charcoal trunks & cardboard root seams!)
						var bkm := ShaderMaterial.new()
						bkm.shader = TREE_BARK
						if sm.albedo_texture:
							bkm.set_shader_parameter("albedo_tex", sm.albedo_texture)
							bkm.set_shader_parameter("has_tex", true)
						else:
							bkm.set_shader_parameter("has_tex", false)
						if sm.normal_texture:
							bkm.set_shader_parameter("normal_tex", sm.normal_texture)
							bkm.set_shader_parameter("has_normal", true)
						else:
							bkm.set_shader_parameter("has_normal", false)
						if key == "blossom":
							bkm.set_shader_parameter("bark_tint", Color(0.66, 0.54, 0.50))
							bkm.set_shader_parameter("albedo_gain", 1.48)
							bkm.set_shader_parameter("moss_amount", 0.16)
						elif key in ["maple", "maple_lod"]:
							bkm.set_shader_parameter("bark_tint", Color(0.68, 0.48, 0.36))
							bkm.set_shader_parameter("albedo_gain", 1.48)
							bkm.set_shader_parameter("moss_amount", 0.22)
						elif key in ["tree_c", "tree_c_lod"]:
							bkm.set_shader_parameter("bark_tint", Color(0.70, 0.54, 0.38))
							bkm.set_shader_parameter("albedo_gain", 1.48)
							bkm.set_shader_parameter("moss_amount", 0.26)
						elif key in ["palm", "palm_lod"]:
							bkm.set_shader_parameter("bark_tint", Color(0.66, 0.52, 0.38))
							bkm.set_shader_parameter("albedo_gain", 1.42)
							bkm.set_shader_parameter("moss_amount", 0.08)
							bkm.set_shader_parameter("wind_sway", 0.22)
						elif key in ["pine", "snow_pine"]:
							bkm.set_shader_parameter("bark_tint", Color(0.62, 0.42, 0.30))
							bkm.set_shader_parameter("albedo_gain", 1.42)
							bkm.set_shader_parameter("moss_amount", 0.14)
						else:
							bkm.set_shader_parameter("bark_tint", Color(0.62, 0.48, 0.34))
							bkm.set_shader_parameter("albedo_gain", 1.40)
							bkm.set_shader_parameter("moss_amount", 0.30)
						found.surface_set_material(s, bkm)
						continue
					elif leaf_scissor and ("leaf" in sname or "leaves" in sname or "shrub" in sname or "foliage" in sname or "fern" in sname or "calathea" in sname or "frond" in sname or "needle" in sname):
						if key in ["shrub_a", "shrub_b"]:
							# Upgrade dark scanned coastal bushes to our sunlit botanical shader so understory harmonizes cleanly with trees!
							var is_gles3_b := RenderingServer.get_current_rendering_method() == "gl_compatibility"
							var bmat := ShaderMaterial.new()
							bmat.shader = TREE_CANOPY_MOBILE if is_gles3_b else TREE_CANOPY
							if sm.albedo_texture: bmat.set_shader_parameter("albedo_tex", sm.albedo_texture)
							if not is_gles3_b:
								if sm.normal_texture:
									bmat.set_shader_parameter("normal_tex", sm.normal_texture)
									bmat.set_shader_parameter("has_normal", true)
								else:
									bmat.set_shader_parameter("has_normal", false)
							bmat.set_shader_parameter("alpha_cutoff", 0.38)
							bmat.set_shader_parameter("albedo_gain", 1.38)
							bmat.set_shader_parameter("sat_boost", 1.24)
							bmat.set_shader_parameter("sun_tint", Color(0.84, 1.22, 0.66))
							bmat.set_shader_parameter("shadow_tint", Color(0.32, 0.56, 0.46))
							bmat.set_shader_parameter("sss_color", Color(0.66, 0.92, 0.32))
							bmat.set_shader_parameter("sss_strength", 0.45)
							bmat.set_shader_parameter("wind_sway", 0.08)
							bmat.set_shader_parameter("normal_strength", 0.25)
							found.surface_set_material(s, bmat)
							continue
						sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						sm.alpha_scissor_threshold = 0.36
						sm.cull_mode = BaseMaterial3D.CULL_DISABLED
						sm.roughness = 0.68
						sm.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
						sm.backlight_enabled = true
						sm.backlight = Color(0.28, 0.42, 0.16)
					elif key in ["boulder","rock_crag","rock_moss","coastal_cliff","coastal_cliff_b","rock_face","rock_face_b","coast_rocks"]:
						# Harmonize scanned rock & cliff assets into cool weathered matte coastal granite/basalt!
						if key == "rock_moss": sm.albedo_color = Color(0.76, 0.82, 0.78)
						elif key in ["coastal_cliff", "coastal_cliff_b", "rock_face", "rock_face_b", "coast_rocks"]: sm.albedo_color = Color(0.74, 0.79, 0.84)
						else: sm.albedo_color = Color(0.58, 0.65, 0.70)
						sm.roughness = maxf(sm.roughness, 0.88)
						sm.metallic = 0.0
					elif key in ["fort_ruin", "barrier"]:
						sm.roughness = maxf(sm.roughness, 0.85)
						sm.metallic = 0.0
					elif key in ["coastal_cafe", "harbor_pier", "roadside_diner", "neon_billboard", "bus_shelter", "cafe_patio", "vending_kiosk", "story_terminal"]:
						# Enable baked Blender crevice/contact AO, plank warmth jitter & marine waterline patina!
						sm.vertex_color_use_as_albedo = true
						if "glass" in sname:
							sm.clearcoat_enabled = true
							sm.clearcoat = 0.94
							sm.clearcoat_roughness = 0.05
							sm.roughness = 0.05
						elif "surfboard" in sname or "enamel" in sname or "terminalui" in sname:
							sm.clearcoat_enabled = true
							sm.clearcoat = 0.85
							sm.clearcoat_roughness = 0.08
						elif "leaf" in sname or "leaves" in sname or "plant" in sname:
							sm.cull_mode = BaseMaterial3D.CULL_DISABLED
							sm.roughness = 0.62
							sm.backlight_enabled = true
							sm.backlight = Color(0.24, 0.36, 0.14)
					elif "arcoglass" in sname or "spireglass" in sname:
						var gm := ShaderMaterial.new()
						gm.shader = ARCO_GLASS
						gm.set_shader_parameter("glass_tint", sm.albedo_color)
						gm.set_shader_parameter("night", 0.0)
						arco_glass_mats.append(gm)
						found.surface_set_material(s, gm)
						continue
					elif "arcoconcrete" in sname:
						var cm := ShaderMaterial.new()
						cm.shader = ARCO_CONCRETE
						cm.set_shader_parameter("concrete_tint", sm.albedo_color)
						cm.set_shader_parameter("trim_tint", Color(0.28, 0.34, 0.42))
						cm.set_shader_parameter("accent_tint", Color(0.32, 0.90, 1.0))
						cm.set_shader_parameter("night", 0.0)
						arco_glass_mats.append(cm)
						found.surface_set_material(s, cm)
						continue
					elif "spireconcrete" in sname:
						sm.albedo_texture = ARCH_CONC_DIFF
						sm.normal_enabled = true
						sm.normal_texture = ARCH_CONC_NOR
						sm.normal_scale = 0.72
						sm.roughness = 0.88
						sm.metallic = 0.05
					elif "spiresteel" in sname:
						sm.albedo_texture = ARCH_METAL_DIFF
						sm.roughness = 0.44
						sm.metallic = 0.64
					found.surface_set_material(s, sm)
			break
	inst.free()
	if found: glb_meshes[key] = found
	return found

func clone_glb_tinted(dst_key: String, src_key: String, concrete_col: Color, steel_col: Color, glass_col: Color, warm_col: Color, accent_col: Color, accent_energy := 1.45) -> Mesh:
	if not glb_meshes.has(src_key): return null
	var dup: Mesh = (glb_meshes[src_key] as Mesh).duplicate() as Mesh
	for s in dup.get_surface_count():
		var m: Material = dup.surface_get_material(s)
		if m is ShaderMaterial and (m as ShaderMaterial).shader == ARCO_GLASS:
			var gm := (m as ShaderMaterial).duplicate() as ShaderMaterial
			gm.set_shader_parameter("glass_tint", glass_col)
			gm.set_shader_parameter("warm_tint", warm_col)
			gm.set_shader_parameter("cool_tint", accent_col)
			gm.set_shader_parameter("night", 0.0)
			arco_glass_mats.append(gm)
			dup.surface_set_material(s, gm)
			continue
		if m is ShaderMaterial and (m as ShaderMaterial).shader == ARCO_CONCRETE:
			var cm := (m as ShaderMaterial).duplicate() as ShaderMaterial
			cm.set_shader_parameter("concrete_tint", concrete_col)
			cm.set_shader_parameter("trim_tint", steel_col)
			cm.set_shader_parameter("accent_tint", accent_col)
			cm.set_shader_parameter("night", 0.0)
			arco_glass_mats.append(cm)
			dup.surface_set_material(s, cm)
			continue
		if not m is StandardMaterial3D: continue
		var sm := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
		var sn := sm.resource_name.to_lower()
		if "concrete" in sn:
			# World-space architectural precast cladding + recessed slit windows (ZERO vertical UV smearing on 26m-150m towers!)
			var cm := ShaderMaterial.new()
			cm.shader = ARCO_CONCRETE
			cm.set_shader_parameter("concrete_tint", concrete_col)
			cm.set_shader_parameter("trim_tint", steel_col)
			cm.set_shader_parameter("accent_tint", accent_col)
			cm.set_shader_parameter("night", 0.0)
			arco_glass_mats.append(cm)
			dup.surface_set_material(s, cm)
			continue
		elif "steel" in sn:
			# Brushed Architectural Titanium/Bronze Mullion Frame PBR!
			sm.albedo_texture = ARCH_METAL_DIFF
			sm.albedo_color = steel_col
			sm.roughness = 0.46
			sm.metallic = 0.62
		elif "glass" in sn:
			# Planar-normal architectural curtain wall with animated night-lit office interiors (eliminates curved-normal black hourglasses!)
			var gm := ShaderMaterial.new()
			gm.shader = ARCO_GLASS
			gm.set_shader_parameter("glass_tint", glass_col)
			gm.set_shader_parameter("warm_tint", warm_col)
			gm.set_shader_parameter("cool_tint", accent_col)
			gm.set_shader_parameter("night", 0.0)
			arco_glass_mats.append(gm)
			dup.surface_set_material(s, gm)
			continue
		elif "warm" in sn:
			sm.albedo_color = warm_col
			sm.emission_enabled = true
			sm.emission = warm_col
			sm.emission_energy_multiplier = 0.72
		elif "accent" in sn:
			sm.albedo_color = accent_col
			sm.emission_enabled = true
			sm.emission = accent_col
			sm.emission_energy_multiplier = accent_energy * 0.85
		dup.surface_set_material(s, sm)
	glb_meshes[dst_key] = dup
	return dup

# Merge flat-color untextured StandardMaterial3D surfaces into minimal vertex-colored buckets to slash draw calls!
static func merge_flat_mesh(src: Mesh, mat_adjust: Callable = Callable()) -> ArrayMesh:
	var out := ArrayMesh.new()
	var buckets := {}
	var extra_surfs: Array = []
	for s in src.get_surface_count():
		var m := src.surface_get_material(s)
		var arrays := src.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var sm: StandardMaterial3D = null
		if m is StandardMaterial3D:
			sm = (m as StandardMaterial3D).duplicate()
			if mat_adjust.is_valid():
				mat_adjust.call(sm)
		if sm == null or sm.albedo_texture != null or sm.normal_enabled or sm.roughness_texture != null:
			extra_surfs.append([arrays, sm if sm else m])
			continue
		var bkey := "matte"
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			bkey = "glass"
		elif sm.emission_enabled and sm.emission_energy_multiplier > 0.25:
			bkey = "emissive"
		elif sm.metallic >= 0.45:
			bkey = "metal"
		if not buckets.has(bkey):
			buckets[bkey] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "m": sm}
		var b: Dictionary = buckets[bkey]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms = arrays[Mesh.ARRAY_NORMAL]
		var vcols = arrays[Mesh.ARRAY_COLOR]
		var idxs = arrays[Mesh.ARRAY_INDEX]
		var off := (b["v"] as PackedVector3Array).size()
		var col := (sm.emission if bkey == "emissive" else sm.albedo_color)
		if bkey == "glass":
			col = Color(sm.albedo_color.r, sm.albedo_color.g, sm.albedo_color.b, sm.albedo_color.a)
		else:
			col = Color(col.r, col.g, col.b, 1.0)
		var bv: PackedVector3Array = b["v"]
		var bn: PackedVector3Array = b["n"]
		var bc: PackedColorArray = b["c"]
		var bi: PackedInt32Array = b["i"]
		for vi in verts.size():
			bv.append(verts[vi])
			bn.append(norms[vi] if (norms != null and vi < norms.size()) else Vector3.UP)
			var vc := col
			if vcols != null and vi < vcols.size():
				var sc: Color = vcols[vi]
				vc = Color(col.r * sc.r, col.g * sc.g, col.b * sc.b, col.a * sc.a)
			bc.append(vc)
		if idxs != null and idxs.size() > 0:
			for ii in idxs:
				bi.append(int(ii) + off)
		else:
			for vi in verts.size():
				bi.append(vi + off)
		b["v"] = bv; b["n"] = bn; b["c"] = bc; b["i"] = bi
	for bkey in ["matte", "metal", "emissive", "glass"]:
		if not buckets.has(bkey): continue
		var b: Dictionary = buckets[bkey]
		var bv: PackedVector3Array = b["v"]
		if bv.is_empty(): continue
		var surf_arr := []
		surf_arr.resize(Mesh.ARRAY_MAX)
		surf_arr[Mesh.ARRAY_VERTEX] = bv
		surf_arr[Mesh.ARRAY_NORMAL] = b["n"]
		surf_arr[Mesh.ARRAY_COLOR] = b["c"]
		surf_arr[Mesh.ARRAY_INDEX] = b["i"]
		var si := out.get_surface_count()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
		var bm := StandardMaterial3D.new()
		bm.vertex_color_use_as_albedo = true
		bm.vertex_color_is_srgb = true
		bm.albedo_color = Color.WHITE
		if bkey == "metal":
			bm.metallic = 0.78
			bm.roughness = 0.25
		elif bkey == "emissive":
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm.albedo_color = Color(2.4, 2.4, 2.4)
		elif bkey == "glass":
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.roughness = 0.04
			bm.metallic = 0.42
			bm.clearcoat_enabled = true
			bm.clearcoat = 0.98
			bm.clearcoat_roughness = 0.03
		else:
			var ref_m: StandardMaterial3D = b["m"]
			bm.roughness = clampf(ref_m.roughness, 0.52, 0.88)
			bm.metallic = minf(ref_m.metallic, 0.14)
		out.surface_set_material(si, bm)
	for ex in extra_surfs:
		var si := out.get_surface_count()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ex[0])
		if ex[1]: out.surface_set_material(si, ex[1])
	return out

const _MOBILE_NO_SHADOW_KEYS := ["tree_hero", "tree_lod", "tree_b", "tree_b_lod", "tree_c", "tree_c_lod", "palm", "palm_lod", "pine", "maple", "maple_lod", "blossom", "snow_pine", "dry_tree", "boulder", "rock_moss", "rock_crag", "rock_face", "rock_face_b", "coastal_cliff", "coastal_cliff_b", "coast_rocks", "fern", "tropical_plant", "shrub_a", "shrub_b", "streetlamp_pro"]

func stamp_glb(key: String, at: Vector3, size: Vector3, rot := Vector3.ZERO, fade_dist := 650., cast_shadows := true):
	if not batch_enabled or not glb_meshes.has(key): return
	var is_gles3 := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var use_shadow := cast_shadows and not (key in ["shrub_a", "shrub_b", "fern", "tropical_plant", "streetlamp_pro"]) and not (is_gles3 and key in _MOBILE_NO_SHADOW_KEYS)
	var transform := Transform3D(Basis.from_euler(rot).scaled_local(size), at)
	# Keep shadow-casting cells tight for directional shadow cascade culling; coalesce non-shadow batches & keep small foliage cells tight!
	var cell_sz := clampf(fade_dist * 0.72, 160.0, 320.0) if (not use_shadow and fade_dist <= 280.0) else (clampf(fade_dist * 0.96, 680.0, 2100.0) if not use_shadow else clampf(fade_dist * 0.36, 185.0, 560.0))
	var id := str(key,"/",int(use_shadow),"/",roundi(at.x/cell_sz),"/",roundi(at.z/cell_sz))
	if not glb_batches.has(id): glb_batches[id] = [key, [], fade_dist, use_shadow]
	else: glb_batches[id][2] = maxf(float(glb_batches[id][2]), fade_dist)
	glb_batches[id][1].append(transform)

func flush(parent: Node):
	for b in batches.values():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = shapes[b[0]]
		multi.instance_count = b[3].size()
		for i in multi.instance_count:
			multi.set_instance_transform(i,b[3][i])
			multi.set_instance_color(i,b[4][i])
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = multi
		patch.material_override = paint(Color.WHITE,b[2],b[1])
		patch.visibility_range_end = 1350. + patch.get_aabb().size.length() * 0.5
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(patch)
	batches.clear()
	for gb in glb_batches.values():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = glb_meshes[gb[0]]
		multi.instance_count = gb[1].size()
		for i in multi.instance_count:
			multi.set_instance_transform(i, gb[1][i])
		var patch := MultiMeshInstance3D.new()
		patch.multimesh = multi
		# Add exact AABB half-diagonal so NO rock/cliff/prop inside the batch can EVER be culled before its true fade_dist!
		var half_diag := patch.get_aabb().size.length() * 0.5
		patch.visibility_range_end = minf(float(gb[2]) + half_diag, float(gb[2]) * 1.25 + 180.0)
		patch.set_meta("_glb_key", String(gb[0]))
		patch.set_meta("_base_vis", patch.visibility_range_end)
		if not gb[3]: patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(patch)
	glb_batches.clear()


func clear() -> void:
	for m in paints.values():
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("albedo_tex", null)
			(m as ShaderMaterial).set_shader_parameter("normal_tex", null)
	for gm in glb_meshes.values():
		if gm is Mesh:
			var mesh_r := gm as Mesh
			for si in mesh_r.get_surface_count():
				var sm := mesh_r.surface_get_material(si)
				if sm is ShaderMaterial:
					(sm as ShaderMaterial).set_shader_parameter("albedo_tex", null)
					(sm as ShaderMaterial).set_shader_parameter("normal_tex", null)
	paints.clear()
	fused_meshes.clear()
	batches.clear()
	glb_meshes.clear()
	glb_batches.clear()
	arco_glass_mats.clear()
	shapes.clear()
