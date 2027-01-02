#!/usr/bin/env python3
"""
Blender 5.2 World-Space Analytical 2-Bone IK + Smooth Bezier Idol Dance Authoring.
Generates organic, anatomically natural, expressive dance animation NLA tracks directly
into `arm_obj` so Godot's AnimationPlayer crossfades smoothly between clips with ZERO
stiff Euler bone hacks.

Run standalone verify or via build_dressup_chars.py!
"""
import math
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

FPS = 24


def _rest_dir(arm_obj, bone_a: str, bone_b: str, fallback: Vector) -> Vector:
    ba = arm_obj.data.bones.get(bone_a)
    bb = arm_obj.data.bones.get(bone_b)
    if ba and bb:
        d = bb.head_local - ba.head_local
        if d.length > 1e-4:
            return d.normalized()
    return fallback.normalized()


def _reset_pose(arm_obj) -> None:
    for pb in arm_obj.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.rotation_quaternion = Quaternion((1.0, 0.0, 0.0, 0.0))
        pb.location = Vector((0.0, 0.0, 0.0))
        pb.scale = Vector((1.0, 1.0, 1.0))
    bpy.context.view_layer.update()


def _aim_bone(pb, bone_local_axis: Vector, target_world_dir: Vector, roll_deg: float = 0.0) -> None:
    t_dir = target_world_dir.normalized()
    m_cur = pb.matrix.to_3x3()
    cur_dir = (m_cur @ bone_local_axis).normalized()
    q_fix = cur_dir.rotation_difference(t_dir)
    r_new = q_fix.to_matrix() @ m_cur
    if abs(roll_deg) > 1e-3:
        r_new = Quaternion(t_dir, math.radians(roll_deg)).to_matrix() @ r_new
    pb.matrix = Matrix.Translation(pb.head) @ r_new.to_4x4()
    bpy.context.view_layer.update()


def _rotate_bone_world(pb, euler_world: Vector) -> None:
    q_w = Euler(euler_world, "XYZ").to_quaternion()
    r_new = q_w.to_matrix() @ pb.matrix.to_3x3()
    pb.matrix = Matrix.Translation(pb.head) @ r_new.to_4x4()
    bpy.context.view_layer.update()


def _solve_2bone(root_p: Vector, target_p: Vector, l1: float, l2: float, pole_dir: Vector) -> Vector:
    """Analytical Law-of-Cosines 2-bone IK returning world midpoint (Elbow / Knee)."""
    to_t = target_p - root_p
    max_d = (l1 + l2) * 0.985
    min_d = abs(l1 - l2) + 0.02
    d = max(min_d, min(max_d, to_t.length))
    fwd = to_t.normalized() if to_t.length > 1e-5 else Vector((0.0, 1.0, 0.0))
    cos_a = max(-0.99, min(0.99, (l1 * l1 + d * d - l2 * l2) / max(1e-5, 2.0 * l1 * d)))
    sin_a = math.sqrt(max(0.0, 1.0 - cos_a * cos_a))
    bend = (pole_dir - fwd * pole_dir.dot(fwd))
    if bend.length < 1e-4:
        bend = Vector((0.0, 1.0, 0.0)).cross(fwd)
        if bend.length < 1e-4:
            bend = Vector((1.0, 0.0, 0.0))
    bend.normalize()
    return root_p + fwd * (l1 * cos_a) + bend * (l1 * sin_a)


def _rotate_bone_local(pb, euler_local: Vector) -> None:
    pb.rotation_mode = "QUATERNION"
    q_l = Euler(euler_local, "XYZ").to_quaternion()
    pb.rotation_quaternion = pb.rotation_quaternion @ q_l
    bpy.context.view_layer.update()


def _apply_relaxed_fingers(arm_obj, curl_scale: float = 1.0, wave_open: bool = False) -> None:
    # VRM rig uses J_Bip_{L,R}_{Index,Middle,Ring,Little,Thumb}{1,2,3} with local_Z curling inward!
    profiles = [
        ("Index",  0.14 if wave_open else 0.34, 0.18 if wave_open else 0.42, 0.12 if wave_open else 0.28, -0.10),
        ("Middle", 0.22 if wave_open else 0.46, 0.26 if wave_open else 0.54, 0.18 if wave_open else 0.36, -0.02),
        ("Ring",   0.30 if wave_open else 0.56, 0.34 if wave_open else 0.64, 0.22 if wave_open else 0.42,  0.07),
        ("Little", 0.38 if wave_open else 0.66, 0.40 if wave_open else 0.72, 0.26 if wave_open else 0.48,  0.16),
    ]
    for side in ("L", "R"):
        s_sign = 1.0 if side == "R" else -1.0
        for fname, a1, a2, a3, add_y in profiles:
            for seg, ang in (("1", a1), ("2", a2), ("3", a3)):
                pb = arm_obj.pose.bones.get(f"J_Bip_{side}_{fname}{seg}")
                if pb:
                    ad = add_y * s_sign if seg == "1" else 0.0
                    _rotate_bone_local(pb, Vector((0.0, ad, -s_sign * ang * curl_scale)))
        th1 = arm_obj.pose.bones.get(f"J_Bip_{side}_Thumb1")
        if th1:
            _rotate_bone_local(th1, Vector((0.18 * curl_scale, -s_sign * 0.38 * curl_scale, -s_sign * 0.18 * curl_scale)))
        th2 = arm_obj.pose.bones.get(f"J_Bip_{side}_Thumb2")
        if th2:
            _rotate_bone_local(th2, Vector((0.08 * curl_scale, -s_sign * 0.24 * curl_scale, -s_sign * 0.24 * curl_scale)))
        th3 = arm_obj.pose.bones.get(f"J_Bip_{side}_Thumb3")
        if th3:
            _rotate_bone_local(th3, Vector((0.0, 0.0, -s_sign * 0.20 * curl_scale)))


def _pose_from_targets(arm_obj, spec: dict, cache: dict) -> None:
    """Solve coherent full-body pose from character-space hips, spine, head, hand & foot targets."""
    _reset_pose(arm_obj)

    # 1. Hips root translation + rotation (in Armature space!)
    hip_pb = arm_obj.pose.bones["J_Bip_C_Hips"]
    hip_off: Vector = spec.get("hip_off", Vector((0.0, 0.0, 0.0)))
    hip_rot: Vector = spec.get("hip_rot", Vector((0.0, 0.0, 0.0)))  # (pitch_fwd, roll_side, yaw_spin)
    # Note: Hips bone local space has (+Y = world +Z, +Z = world -Y, +X = world +X)
    # Setting armature-space matrix handles rotation cleanly; translation converts via rest_rot^T
    inv_hip_rest = hip_pb.bone.matrix_local.to_3x3().inverted()
    hip_pb.location = inv_hip_rest @ hip_off
    bpy.context.view_layer.update()
    # Apply hip rotation (yaw Z, pitch X, roll Y in world space)
    q_hip = Euler((hip_rot.x, hip_rot.y, hip_rot.z), "XYZ").to_quaternion()
    hip_pb.matrix = Matrix.Translation(hip_pb.head) @ (q_hip.to_matrix() @ hip_pb.matrix.to_3x3()).to_4x4()
    bpy.context.view_layer.update()

    # 2. Spine -> Chest -> UpperChest -> Neck -> Head overlapping S-curve!
    sp_rot: Vector = spec.get("spine_rot", Vector((0.0, 0.0, 0.0)))
    ch_rot: Vector = spec.get("chest_rot", Vector((0.0, 0.0, 0.0)))
    hd_rot: Vector = spec.get("head_rot", Vector((0.0, 0.0, 0.0)))
    for bname, rot_v in [
        ("J_Bip_C_Spine", sp_rot * 0.65),
        ("J_Bip_C_Chest", ch_rot * 0.60),
        ("J_Bip_C_UpperChest", ch_rot * 0.45),
        ("J_Bip_C_Neck", hd_rot * 0.35),
        ("J_Bip_C_Head", hd_rot * 0.72),
    ]:
        pb = arm_obj.pose.bones.get(bname)
        if pb:
            _rotate_bone_world(pb, rot_v)

    # Rotate hand/foot targets together with Hips yaw so spins work cleanly!
    yaw_q = Quaternion((0.0, 0.0, 1.0), hip_rot.z)
    hip_w = hip_pb.head.copy()

    # 3. 2-Bone Analytical Legs (Left & Right) keeping knees forward (+Y) & feet glued to stage floor!
    l_leg1, l_leg2 = cache["leg_lens"]
    fz0 = cache["foot_z0"]
    for side in ("L", "R"):
        s = -1.0 if side == "L" else 1.0
        u_leg = arm_obj.pose.bones[f"J_Bip_{side}_UpperLeg"]
        l_leg = arm_obj.pose.bones[f"J_Bip_{side}_LowerLeg"]
        foot = arm_obj.pose.bones[f"J_Bip_{side}_Foot"]
        toe = arm_obj.pose.bones.get(f"J_Bip_{side}_ToeBase")
        f_tgt: Vector = spec.get(f"foot_{side}", Vector((s * 0.09, 0.0, fz0 - 0.008)))
        # Follow hip yaw cleanly about hips pivot XZ
        f_world = Vector((hip_w.x, hip_w.y, 0.0)) + (yaw_q @ Vector((f_tgt.x, f_tgt.y, f_tgt.z)))
        pole = yaw_q @ Vector((s * 0.22, 1.0, -0.05))
        knee_p = _solve_2bone(u_leg.head, f_world, l_leg1, l_leg2, pole)
        _aim_bone(u_leg, cache[f"l_u_{side}"], knee_p - u_leg.head)
        _aim_bone(l_leg, cache[f"l_l_{side}"], f_world - l_leg.head)
        # Keep planted foot matching rest ankle->toe slope so sole touches Y=0 identically to Idle!
        lift_h = max(0.0, f_tgt.z - (fz0 + 0.012))
        if lift_h <= 0.01:
            f_aim = yaw_q @ (cache[f"flat_f_{side}"] + Vector((s * 0.06, 0.0, 0.0))).normalized()
        else:
            toe_drop = -0.78 * min(1.0, lift_h / 0.10)
            f_aim = yaw_q @ Vector((s * 0.08, 0.85, -0.50 + toe_drop)).normalized()
        _aim_bone(foot, cache[f"l_f_{side}"], f_aim)
        if toe and lift_h > 0.03:
            _rotate_bone_world(toe, Vector((-0.26 * min(1.0, lift_h / 0.10), 0.0, 0.0)))

    # 4. 2-Bone Analytical Arms with dynamic clavicle elevation & wrist grace!
    l_arm1, l_arm2 = cache["arm_lens"]
    for side in ("L", "R"):
        s = -1.0 if side == "L" else 1.0
        sh_pb = arm_obj.pose.bones.get(f"J_Bip_{side}_Shoulder")
        u_arm = arm_obj.pose.bones[f"J_Bip_{side}_UpperArm"]
        l_arm = arm_obj.pose.bones[f"J_Bip_{side}_LowerArm"]
        hand = arm_obj.pose.bones[f"J_Bip_{side}_Hand"]
        h_tgt: Vector = spec.get(f"hand_{side}", Vector((s * 0.22, 0.18, 0.92)))
        h_world = Vector((hip_w.x, hip_w.y, 0.0)) + (yaw_q @ h_tgt)
        if sh_pb and h_tgt.z > 1.15:
            lift_sh = min(0.26, (h_tgt.z - 1.15) * 0.62)
            _rotate_bone_world(sh_pb, yaw_q @ Vector((0.0, -s * lift_sh, 0.0)))
        default_pole = Vector((s * 0.48, -0.42, -0.76))
        pole_arm = yaw_q @ spec.get(f"elbow_pole_{side}", default_pole)
        elb_p = _solve_2bone(u_arm.head, h_world, l_arm1, l_arm2, pole_arm)
        _aim_bone(u_arm, cache[f"a_u_{side}"], elb_p - u_arm.head, roll_deg=-s * float(spec.get(f"arm_roll_{side}", 0.0)))
        _aim_bone(l_arm, cache[f"a_l_{side}"], h_world - l_arm.head)
        h_aim = yaw_q @ spec.get(f"hand_dir_{side}", (h_world - elb_p).normalized() + Vector((0.0, 0.22, 0.18)))
        _aim_bone(hand, cache[f"a_h_{side}"], h_aim)

    _apply_relaxed_fingers(arm_obj, float(spec.get("finger_curl", 1.0)), bool(spec.get("wave_open", False)))


def _idol_env(t: float) -> float:
    """Snappy pop-idol envelope: quick 20% anticipation attack, bouncy hold plateau, smooth release."""
    if t < 0.20:
        u = t / 0.20
        return u * u * (3.0 - 2.0 * u)
    elif t < 0.68:
        return 1.0 + 0.04 * math.sin((t - 0.20) * 18.0)
    else:
        u = max(0.0, 1.0 - (t - 0.68) / 0.32)
        return u * u * (3.0 - 2.0 * u)


def _build_cache(arm_obj) -> dict:
    db = arm_obj.data.bones
    cache = {}
    cache["foot_z0"] = float(db["J_Bip_L_Foot"].head_local.z)
    cache["arm_lens"] = (
        (db["J_Bip_L_LowerArm"].head_local - db["J_Bip_L_UpperArm"].head_local).length,
        (db["J_Bip_L_Hand"].head_local - db["J_Bip_L_LowerArm"].head_local).length,
    )
    cache["leg_lens"] = (
        (db["J_Bip_L_LowerLeg"].head_local - db["J_Bip_L_UpperLeg"].head_local).length,
        (db["J_Bip_L_Foot"].head_local - db["J_Bip_L_LowerLeg"].head_local).length,
    )
    for side in ("L", "R"):
        s = -1.0 if side == "L" else 1.0
        cache[f"flat_f_{side}"] = _rest_dir(arm_obj, f"J_Bip_{side}_Foot", f"J_Bip_{side}_ToeBase", Vector((s * 0.04, 0.85, -0.52)))
        for kind, b_a, b_b, fb in [
            ("a_u_", f"J_Bip_{side}_UpperArm", f"J_Bip_{side}_LowerArm", Vector((s, 0.0, 0.0))),
            ("a_l_", f"J_Bip_{side}_LowerArm", f"J_Bip_{side}_Hand", Vector((s, 0.0, 0.0))),
            ("a_h_", f"J_Bip_{side}_Hand", f"J_Bip_{side}_Middle1", Vector((s, 0.0, 0.0))),
            ("l_u_", f"J_Bip_{side}_UpperLeg", f"J_Bip_{side}_LowerLeg", Vector((0.0, 0.0, -1.0))),
            ("l_l_", f"J_Bip_{side}_LowerLeg", f"J_Bip_{side}_Foot", Vector((0.0, 0.0, -1.0))),
            ("l_f_", f"J_Bip_{side}_Foot", f"J_Bip_{side}_ToeBase", Vector((0.0, 1.0, 0.0))),
        ]:
            d_w = _rest_dir(arm_obj, b_a, b_b, fb)
            b_bone = db[b_a]
            cache[kind + side] = (b_bone.matrix_local.to_3x3().inverted() @ d_w).normalized()
    return cache


def _sample_groove(t: float, cache: dict) -> dict:
    """t in [0, 1) = 4 smooth musical beats: grounded plie hip-sway + alternating Idol Star wave."""
    p = t * 2.0 * math.pi
    sw = math.sin(p)
    cs = math.cos(p)
    bounce = -0.5 * (1.0 - math.cos(p * 4.0))
    lag_sw = math.sin(p - 0.55)
    fz0 = cache["foot_z0"] - 0.010

    hip_x = -sw * 0.088
    hip_z = -0.040 + bounce * 0.045
    hip_yaw = -sw * 0.20

    l_lift = max(0.0, math.sin(p - math.pi * 0.5)) ** 1.4
    r_lift = max(0.0, -math.sin(p - math.pi * 0.5)) ** 1.4
    foot_l = Vector((-0.105 - sw * 0.030, -0.03 + l_lift * 0.08, fz0 + l_lift * 0.095))
    foot_r = Vector((0.105 - sw * 0.030, -0.03 + r_lift * 0.08, fz0 + r_lift * 0.095))

    arm_w = 0.5 + 0.5 * math.sin(p)
    l_hi = Vector((-0.34, 0.26, 1.38 + 0.04 * cs))
    l_lo = Vector((-0.26, 0.28, 1.00 + 0.03 * bounce))
    r_hi = Vector((0.42, 0.26, 1.38 - 0.04 * cs))
    r_lo = Vector((0.36, 0.28, 1.04 + 0.03 * bounce))

    return {
        "hip_off": Vector((hip_x, 0.0, hip_z)),
        "hip_rot": Vector((0.05 + 0.03 * abs(bounce), sw * 0.14, hip_yaw)),
        "spine_rot": Vector((-0.03 * bounce, -lag_sw * 0.12, lag_sw * 0.14)),
        "chest_rot": Vector((0.04 * bounce, -lag_sw * 0.10, lag_sw * 0.14)),
        "head_rot": Vector((0.04 + 0.03 * bounce, sw * 0.18, -lag_sw * 0.16)),
        "foot_L": foot_l,
        "foot_R": foot_r,
        "hand_L": l_lo.lerp(l_hi, arm_w),
        "hand_R": r_hi.lerp(r_lo, arm_w),
        "arm_roll_L": 18.0 * arm_w,
        "arm_roll_R": 18.0 * (1.0 - arm_w),
        "elbow_pole_L": Vector((-0.64, -0.28, -0.70)),
        "elbow_pole_R": Vector((0.68, -0.28, -0.68)),
        "wave_open": True,
    }


def _sample_move_left(t: float, cache: dict) -> dict:
    """Big S-hip pop left + cross-toe tap + left cheek heart wave + clean wide right wand sweep (0 skirt clip!)."""
    env = _idol_env(t)
    wave_w = math.sin(t * 4.0 * math.pi) * 0.035 * env
    fz0 = cache["foot_z0"] - 0.010
    return {
        "hip_off": Vector((0.082 * env, 0.0, -0.034 * env - 0.015)),
        "hip_rot": Vector((0.05 * env, -0.12 * env, 0.18 * env)),
        "spine_rot": Vector((0.04 * env, 0.14 * env, -0.10 * env)),
        "chest_rot": Vector((0.04 * env, 0.11 * env, -0.10 * env)),
        "head_rot": Vector((0.06 * env, 0.24 * env, 0.10 * env)),
        "foot_L": Vector((-0.095, 0.01, fz0)),
        "foot_R": Vector((0.065 * env + 0.085, 0.14 * env, fz0 + 0.065 * env)),
        "hand_L": Vector((-0.16 + wave_w, 0.25, 1.44 * env + 0.94 * (1.0 - env))),
        "hand_R": Vector((0.30 + 0.14 * env, 0.18, 1.04 + 0.24 * env)),
        "hand_dir_R": Vector((0.76, 0.22, 0.62)).normalized(),
        "arm_roll_L": 22.0 * env,
        "arm_roll_R": 18.0 * env,
        "elbow_pole_L": Vector((-0.62, -0.25, -0.74)),
        "elbow_pole_R": Vector((0.68, -0.35, -0.62)),
        "wave_open": True,
    }


def _sample_move_down(t: float, cache: dict) -> dict:
    """Deep energetic plie bounce + crisp crisscross chest groove -> wide starburst pop!"""
    env = _idol_env(t)
    pop_out = max(0.0, (t - 0.35) / 0.35) if t < 0.7 else max(0.0, 1.0 - (t - 0.7) / 0.3)
    pop_out = min(1.0, pop_out)
    p2 = math.sin(t * 2.0 * math.pi)
    fz0 = cache["foot_z0"] - 0.010
    return {
        "hip_off": Vector((0.032 * p2, -0.02 * env, -0.115 * env - 0.015)),
        "hip_rot": Vector((0.10 * env, 0.06 * p2, -0.09 * p2)),
        "spine_rot": Vector((0.08 * env, -0.06 * p2, 0.08 * p2)),
        "chest_rot": Vector((0.06 * env, 0.0, 0.06 * p2)),
        "head_rot": Vector((-0.07 * env, -0.12 * p2, 0.0)),
        "foot_L": Vector((-0.125, 0.02, fz0)),
        "foot_R": Vector((0.125, 0.02, fz0)),
        "hand_L": Vector((-0.14 - 0.19 * pop_out, 0.27, 1.06 + 0.16 * pop_out)),
        "hand_R": Vector((0.14 + 0.19 * pop_out, 0.27, 1.06 + 0.16 * pop_out)),
        "arm_roll_L": -14.0 + 30.0 * pop_out,
        "arm_roll_R": -14.0 + 30.0 * pop_out,
        "elbow_pole_L": Vector((-0.74, -0.25, -0.64)),
        "elbow_pole_R": Vector((0.74, -0.25, -0.64)),
        "finger_curl": 0.95,
    }


def _sample_move_up(t: float, cache: dict) -> dict:
    """High V-Star Idol Cheer clear of bangs + outer-diagonal side-pop kick (0 skirt tearing!)."""
    env = _idol_env(t)
    fz0 = cache["foot_z0"] - 0.010
    return {
        "hip_off": Vector((-0.055 * env, 0.0, -0.028 * env - 0.012)),
        "hip_rot": Vector((-0.04 * env, 0.14 * env, -0.16 * env)),
        "spine_rot": Vector((-0.06 * env, -0.12 * env, 0.12 * env)),
        "chest_rot": Vector((-0.06 * env, -0.08 * env, 0.10 * env)),
        "head_rot": Vector((-0.08 * env, 0.20 * env, -0.10 * env)),
        "foot_L": Vector((-0.095, 0.01, fz0)),
        "foot_R": Vector((0.26 * env + 0.08, -0.08 * env, fz0 + 0.14 * env)),
        "knee_pole_R": Vector((0.55, 0.65, -0.45)),
        "hand_L": Vector((-0.34, 0.20, 0.96 + 0.30 * env)),
        "hand_R": Vector((0.30, 0.22, 0.98 + 0.54 * env)),
        "arm_roll_L": 18.0 * env,
        "arm_roll_R": 24.0 * env,
        "elbow_pole_L": Vector((-0.58, -0.28, -0.72)),
        "elbow_pole_R": Vector((0.68, -0.22, -0.70)),
        "wave_open": True,
    }


def _sample_move_right(t: float, cache: dict) -> dict:
    """Crisp 360-deg whip spin (0..0.38) -> deep unmistakable Idol Curtsy + High Victory Star (0.42..0.92)!"""
    fz0 = cache["foot_z0"] - 0.010
    spin_p = min(1.0, t / 0.38)
    s = spin_p * spin_p * (3.0 - 2.0 * spin_p)
    yaw = s * 2.0 * math.pi
    fin = max(0.0, min(1.0, (t - 0.38) / 0.16)) * (1.0 if t < 0.80 else max(0.0, (1.0 - t) / 0.20))
    spin_e = math.sin(spin_p * math.pi)
    return {
        "hip_off": Vector((0.03 * fin, 0.0, -0.018 - 0.078 * fin)),
        "hip_rot": Vector((0.06 * fin, -0.10 * fin, yaw - 0.14 * fin)),
        "spine_rot": Vector((0.05 * fin, 0.10 * fin, -0.14 * spin_e + 0.06 * fin)),
        "chest_rot": Vector((0.06 * fin, 0.08 * fin, -0.15 * spin_e + 0.06 * fin)),
        "head_rot": Vector((0.05 * fin, 0.20 * fin, -0.12 * spin_e + 0.12 * fin)),
        "foot_L": Vector((-0.090, 0.02, fz0)),
        "foot_R": Vector((0.125 + 0.03 * fin, -0.12 * fin - 0.05 * spin_e, fz0 + 0.09 * spin_e)),
        "hand_L": Vector((-0.30 - 0.06 * fin, 0.26, 1.06 + 0.18 * fin + 0.16 * spin_e)),
        "hand_R": Vector((0.28 + 0.06 * fin, 0.24, 1.06 + 0.46 * fin + 0.16 * spin_e)),
        "arm_roll_L": 14.0 * fin,
        "arm_roll_R": 26.0 * fin,
        "elbow_pole_L": Vector((-0.66, -0.25, -0.68)),
        "elbow_pole_R": Vector((0.70, -0.22, -0.68)),
        "wave_open": True,
    }


def _bake_clip(arm_obj, clip_name: str, total_frames: int, sampler, cache: dict, loop: bool = True) -> None:
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    old_act = bpy.data.actions.get(clip_name)
    if old_act:
        bpy.data.actions.remove(old_act)
    act = bpy.data.actions.new(name=clip_name)
    arm_obj.animation_data.action = act

    key_bones = [
        "J_Bip_C_Hips", "J_Bip_C_Spine", "J_Bip_C_Chest", "J_Bip_C_UpperChest",
        "J_Bip_C_Neck", "J_Bip_C_Head",
        "J_Bip_L_Shoulder", "J_Bip_L_UpperArm", "J_Bip_L_LowerArm", "J_Bip_L_Hand",
        "J_Bip_R_Shoulder", "J_Bip_R_UpperArm", "J_Bip_R_LowerArm", "J_Bip_R_Hand",
        "J_Bip_L_UpperLeg", "J_Bip_L_LowerLeg", "J_Bip_L_Foot", "J_Bip_L_ToeBase",
        "J_Bip_R_UpperLeg", "J_Bip_R_LowerLeg", "J_Bip_R_Foot", "J_Bip_R_ToeBase",
    ]
    for side in ("L", "R"):
        for fn in ("Thumb1", "Thumb2", "Thumb3",
                   "Index1", "Index2", "Index3",
                   "Middle1", "Middle2", "Middle3",
                   "Ring1", "Ring2", "Ring3",
                   "Little1", "Little2", "Little3"):
            key_bones.append(f"J_Bip_{side}_{fn}")

    step = 2
    frames = list(range(1, total_frames, step))
    if frames[-1] != total_frames:
        frames.append(total_frames)

    for fr in frames:
        t = (fr - 1) / max(1, total_frames - 1)
        if loop and fr == total_frames:
            t = 0.0
        spec = sampler(t, cache)
        _pose_from_targets(arm_obj, spec, cache)
        for bn in key_bones:
            pb = arm_obj.pose.bones.get(bn)
            if pb:
                pb.keyframe_insert(data_path="rotation_quaternion", frame=fr)
                if bn == "J_Bip_C_Hips":
                    pb.keyframe_insert(data_path="location", frame=fr)

    # Push clean NLA strip so glTF exporter includes ALL dance actions side-by-side cleanly!
    trk = arm_obj.animation_data.nla_tracks.new()
    trk.name = clip_name
    strip = trk.strips.new(clip_name, 1, act)
    strip.name = clip_name
    arm_obj.animation_data.action = None
    _reset_pose(arm_obj)


def bake_all_dance_animations(arm_obj) -> None:
    scene = bpy.context.scene
    scene.render.fps = FPS
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    cache = _build_cache(arm_obj)

    _bake_clip(arm_obj, "DanceGroove", 57, _sample_groove, cache, loop=True)
    _bake_clip(arm_obj, "DanceMoveLeft", 27, _sample_move_left, cache, loop=False)
    _bake_clip(arm_obj, "DanceMoveDown", 27, _sample_move_down, cache, loop=False)
    _bake_clip(arm_obj, "DanceMoveUp", 27, _sample_move_up, cache, loop=False)
    _bake_clip(arm_obj, "DanceMoveRight", 39, _sample_move_right, cache, loop=False)

    bpy.ops.object.mode_set(mode="OBJECT")
    print("BAKED 5 SMOOTH 3D IDOL DANCE CLIPS ONTO ARMATURE")
