class_name CoreSocketContract
extends RefCounted

## Layer 1 Reusable 6-DOF Paired-Socket Contract (Asset <-> Character)
## Zero game-specific dependencies. Works across any 3D humanoid + GLB prop/vehicle/mount.

const GRIP_R := "Socket_GripR"
const GRIP_L := "Socket_GripL"
const MUZZLE := "Socket_Muzzle"
const ARROW_REST := "Socket_ArrowRest"
const STRING_NOCK := "Socket_StringNock"
const SEAT_HIPS := "Socket_SeatHips"
const WHEEL_L := "Socket_WheelL"
const WHEEL_R := "Socket_WheelR"
const EYE_MIN := "Socket_EyeMin"
const HEAD_MAX := "Socket_HeadMax"
const SADDLE := "Socket_Saddle"
const STIRRUP_L := "Socket_StirrupL"
const STIRRUP_R := "Socket_StirrupR"

const CHAR_PALM_R := "Char_PalmGripR"
const CHAR_PALM_L := "Char_PalmGripL"
const CHAR_FOOT_L := "Char_FootSoleL"
const CHAR_FOOT_R := "Char_FootSoleR"
const CHAR_EYE := "Char_EyePoint"
const CHAR_CROWN := "Char_CrownTop"

const HAND_CANDIDATES_R := ["J_Bip_R_Hand", "mixamorig_RightHand", "RightHand", "Hand_R"]
const HAND_CANDIDATES_L := ["J_Bip_L_Hand", "mixamorig_LeftHand", "LeftHand", "Hand_L"]
const MIDDLE_CANDIDATES_R := ["J_Bip_R_Middle1", "mixamorig_RightHandMiddle1", "RightMiddleProximal"]
const MIDDLE_CANDIDATES_L := ["J_Bip_L_Middle1", "mixamorig_LeftHandMiddle1", "LeftMiddleProximal"]


static func find_socket(root: Node, socket_name: String) -> Node3D:
	if root == null or socket_name.is_empty():
		return null
	if root.name == socket_name and root is Node3D:
		return root as Node3D
	var hit := root.find_child(socket_name, true, false)
	if hit is Node3D:
		return hit as Node3D
	return null


static func list_sockets(root: Node, prefix := "Socket_") -> Dictionary:
	var out := {}
	if root == null:
		return out
	for child in root.find_children(prefix + "*", "Node3D", true, false):
		var n3 := child as Node3D
		if n3:
			out[n3.name] = n3
	return out


static func node_transform_in(node: Node3D, ancestor: Node3D) -> Transform3D:
	## Tree-independent relative Transform3D from `node` up to `ancestor` (works before enter_tree).
	if node == null:
		return Transform3D.IDENTITY
	if node == ancestor:
		return Transform3D.IDENTITY
	var chain: Array[Transform3D] = []
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			chain.append((cur as Node3D).transform)
		cur = cur.get_parent()
	var xf := Transform3D.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		xf = xf * chain[i]
	return xf


static func socket_transform_in(root: Node3D, socket_name: String, fallback := Transform3D.IDENTITY) -> Transform3D:
	var sock := find_socket(root, socket_name)
	if sock == null:
		return fallback
	return node_transform_in(sock, root)


static func validate_required_sockets(root: Node, required: PackedStringArray) -> Dictionary:
	var found: Array[String] = []
	var missing: Array[String] = []
	for req in required:
		if find_socket(root, req) != null:
			found.append(req)
		else:
			missing.append(req)
	return {
		"ok": missing.is_empty(),
		"found": found,
		"missing": missing,
	}


static func find_bone_any(skel: Skeleton3D, candidates: Array) -> int:
	if skel == null:
		return -1
	for c in candidates:
		var idx := skel.find_bone(String(c))
		if idx >= 0:
			return idx
	return -1


static func find_hand_bone_idx(skel: Skeleton3D, is_right: bool) -> int:
	return find_bone_any(skel, HAND_CANDIDATES_R if is_right else HAND_CANDIDATES_L)


static func palm_local_axis(skel: Skeleton3D, hand_idx: int, is_right: bool) -> Vector3:
	## Exact local distal vector from wrist joint toward palm grip center (auto-detected from Middle1 rest bone).
	var fallback := Vector3(1.0 if is_right else -1.0, 0.0, 0.0)
	if skel == null or hand_idx < 0:
		return fallback
	var mid_idx := find_bone_any(skel, MIDDLE_CANDIDATES_R if is_right else MIDDLE_CANDIDATES_L)
	if mid_idx >= 0:
		var hand_rest := skel.get_bone_global_rest(hand_idx)
		var mid_rest := skel.get_bone_global_rest(mid_idx)
		var local_v := hand_rest.basis.transposed() * (mid_rest.origin - hand_rest.origin)
		if local_v.length_squared() > 1e-6:
			return local_v.normalized()
	return fallback


static func char_palm_transform_in(
	skel: Skeleton3D,
	skel_in_root: Transform3D,
	is_right: bool,
	palm_offset := 0.068
) -> Transform3D:
	## Returns the actual 6-DOF palm grip transform in `root` space (NOT the wrist pivot).
	## Basis convention: -Z along distal fingers/grip axis, +Y dorsal back-of-hand, +X right.
	var hand_idx := find_hand_bone_idx(skel, is_right)
	if skel == null or hand_idx < 0:
		return Transform3D.IDENTITY
	var hand_xf := skel_in_root * skel.get_bone_global_pose(hand_idx)
	var hand_basis := hand_xf.basis.orthonormalized()
	var distal_local := palm_local_axis(skel, hand_idx, is_right)
	var distal_world := (hand_basis * distal_local).normalized()
	var palm_pos := hand_xf.origin + distal_world * palm_offset
	var dorsal_world := hand_basis.y.normalized()
	var right_world := dorsal_world.cross(-distal_world)
	if right_world.length_squared() < 1e-5:
		right_world = hand_basis.z.normalized()
	else:
		right_world = right_world.normalized()
	dorsal_world = (-distal_world).cross(right_world).normalized()
	var palm_basis := Basis(right_world, dorsal_world, -distal_world).orthonormalized()
	return Transform3D(palm_basis, palm_pos)
