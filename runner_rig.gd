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
	var arrays := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in vertices.size():
		var along := vertices[i].y*signf(lower.position.y)-absf(lower.position.y)
		var weight := smoothstep(-width,width,along)
		bones.append_array([a,b,0,0])
		weights.append_array([1.-weight,weight,0.,0.])
		vertices[i] = rest*vertices[i]
		normals[i] = rest.basis*normals[i]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var weighted := ArrayMesh.new()
	weighted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.mesh = weighted
	mesh.skeleton = NodePath("..")
	mesh.skin = binds

func sync():
	for i in joints.size():
		set_bone_pose_position(i,joints[i].position)
		set_bone_pose_rotation(i,joints[i].quaternion)
