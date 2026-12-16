extends RefCounted

const TOON = preload("res://shaders/toon.gdshader")
const INK = preload("res://shaders/outline.gdshader")
var shapes: Dictionary = {}
var paints: Dictionary = {}
var fused_meshes := {}
var palette := {}
var batches: Dictionary = {}
var batch_enabled := true
var ink := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var shadow := ShaderMaterial.new()
var outline := false

func _init():
	ink.shader = INK
	glass.shader = TOON
	glass.set_shader_parameter("windows", true)
	shadow.shader = Shader.new()
	shadow.shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
instance uniform bool chassis = false;
void fragment() {
 vec2 offset = abs(UV-.5);
 if (chassis) {
  ALBEDO = vec3(.003,.006,.018);
  ALPHA = .76*(1.-smoothstep(.035,.244,length(max(offset-vec2(.19,.245),0.))));
 } else {
  ALBEDO = vec3(.014,.028,.072);
  ALPHA = (1.-smoothstep(.06,.49,length(offset)))*.53;
 }
}"""
	shapes.box = BoxMesh.new()
	shapes.flat = PlaneMesh.new()
	shapes.flat.size = Vector2.ONE
	for key in ["orb", "rock", "fruit", "gem"]:
		var mesh := SphereMesh.new()
		mesh.radial_segments = {"orb":16, "rock":8, "fruit":10, "gem":5}[key]
		mesh.rings = {"orb":10, "rock":4, "fruit":6, "gem":1}[key]
		shapes[key] = mesh
	var boulder := SphereMesh.new()
	boulder.radial_segments = 12
	boulder.rings = 7
	shapes.boulder = boulder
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
	var id := str(key,"/",kind,"/",glow,"/",roundi(at.x/250.),"/",roundi(at.z/250.))
	if not batches.has(id): batches[id] = [key,kind,glow,[],PackedColorArray()]
	var batch: Array = batches[id]
	batch[3].append(transform)
	var color: Color = Color(c) if c is String else c
	batch[4].append(color.srgb_to_linear())

func beam(key: String, a: Vector3, b: Vector3, w: float, c, glow := 0.0):
	stamp(key,(a+b)*.5,Vector3(w,a.distance_to(b),w),c,from_y(b-a).get_euler(),"",glow)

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
		if b[2]>0.: patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(patch)
	batches.clear()
