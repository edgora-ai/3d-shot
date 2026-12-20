extends Skeleton3D

var joints: Array[Node3D] = []
var binds := Skin.new()

func joint(node: Node3D):
	var id := joints.size()
	var parent := joints.find(node.get_parent())
	add_bone("joint_%d" % id)
	if parent>=0: set_bone_parent(id,parent)
	set_bone_rest(id,node.transform)
	joints.append(node)
	binds.add_bind(id,get_bone_global_rest(id).affine_inverse())

func dress(mesh: MeshInstance3D, upper: Node3D, lower: Node3D, width: float):
	var a := joints.find(upper)
	var b := joints.find(lower)
	var rest := get_bone_global_rest(a)
	var weighted := ArrayMesh.new()
	for surf in mesh.mesh.get_surface_count():
		var arrays := mesh.mesh.surface_get_arrays(surf)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(vertices.size()*4)
		weights.resize(vertices.size()*4)
		var sgn := signf(lower.position.y)
		var span := absf(lower.position.y)
		for i in vertices.size():
			var along := vertices[i].y*sgn-span
			var w := smoothstep(-width,width,along)
			var k := i*4
			bones[k] = a
			bones[k+1] = b
			bones[k+2] = 0
			bones[k+3] = 0
			weights[k] = 1.-w
			weights[k+1] = w
			weights[k+2] = 0.
			weights[k+3] = 0.
			vertices[i] = rest*vertices[i]
			normals[i] = rest.basis*normals[i]
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		weighted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat := mesh.get_surface_override_material(surf)
		if mat==null: mat = mesh.mesh.surface_get_material(surf)
		if mat!=null: weighted.surface_set_material(surf,mat)
	mesh.mesh = weighted
	mesh.skeleton = NodePath("..")
	mesh.skin = binds

func sync():
	for i in joints.size():
		set_bone_pose_position(i,joints[i].position)
		set_bone_pose_rotation(i,joints[i].quaternion)
