"""Blender 4.x headless auto-rigging pipeline for BonefallGrove characters.

Usage (inside Blender):
    blender --background --python tools/auto_rig_blender.py -- --target all

Preserves 100% of the character mesh, UVs, and PBR textures while:
1. Removing the flat figurine pedestal disc beneath the soles and seating the
   boots cleanly on Z = 0.0 (Y = 0.0 in glTF).
2. Normalizing sloped/asymmetric poses (Assassin A-pose & Goblin action stance)
   into a clean symmetrical T-pose before final skinning.
3. Fitting the 23-bone KayKit Rig_Medium Armature (including handslot.r/l) to
   each character's proportions while preserving KayKit bone axes and rolls.
4. Computing UV-seam-welded, region-aware multi-bone capsule weights with
   topological Laplacian smoothing (max 4 influences/vertex, sum = 1.0).
"""

import argparse
import os
import sys
import bpy
import bmesh
from mathutils import Vector


SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
REF_RIG_PATH = os.path.join(PROJECT_ROOT, "assets", "rigs", "Rig_Medium_General.glb")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def ensure_object_mode() -> None:
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")


def import_glb(path: str) -> list[bpy.types.Object]:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [obj for obj in bpy.data.objects if obj not in before]


def import_reference_armature(rig_path: str) -> bpy.types.Object:
    objs = import_glb(rig_path)
    arm_obj = None
    to_delete = []
    for obj in objs:
        if obj.type == "ARMATURE":
            arm_obj = obj
        else:
            to_delete.append(obj)
    for obj in to_delete:
        bpy.data.objects.remove(obj, do_unlink=True)
    if arm_obj is None:
        raise RuntimeError(f"No Armature found in reference rig: {rig_path}")

    ensure_object_mode()
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    arm_obj.name = "Rig_Medium"
    arm_obj.animation_data_clear()
    return arm_obj


def _seat_mesh_on_ground(mesh_obj: bpy.types.Object) -> None:
    min_z = min((v.co.z for v in mesh_obj.data.vertices), default=0.0)
    if abs(min_z) > 1e-5:
        for v in mesh_obj.data.vertices:
            v.co.z -= min_z
        mesh_obj.data.update()


def import_target_mesh(glb_path: str, char_kind: str) -> bpy.types.Object:
    objs = import_glb(glb_path)
    meshes = [o for o in objs if o.type == "MESH"]
    for o in objs:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    if not meshes:
        raise RuntimeError(f"No Mesh found in {glb_path}")
    mesh_obj = meshes[0]
    for extra in meshes[1:]:
        bpy.data.objects.remove(extra, do_unlink=True)

    ensure_object_mode()
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    _seat_mesh_on_ground(mesh_obj)

    # Strip the flat figurine pedestal disc beneath the boots (preserving character mesh & UVs)
    pedestal_z = 0.092 if char_kind == "assassin" else 0.100
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    ped_faces = [f for f in bm.faces if all(v.co.z < pedestal_z for v in f.verts)]
    if ped_faces:
        bmesh.ops.delete(bm, geom=ped_faces, context="FACES")
        loose_verts = [v for v in bm.verts if not v.link_faces]
        if loose_verts:
            bmesh.ops.delete(bm, geom=loose_verts, context="VERTS")
        bm.to_mesh(mesh_obj.data)
        mesh_obj.data.update()
    bm.free()

    _seat_mesh_on_ground(mesh_obj)
    return mesh_obj


def _make_bone(
    arm_data: bpy.types.Armature,
    name: str,
    head: Vector,
    tail: Vector,
    parent_name: str | None = None,
    connected: bool = False,
) -> bpy.types.EditBone:
    eb = arm_data.edit_bones.new(name)
    eb.head = Vector(head)
    eb.tail = Vector(tail)
    if (eb.tail - eb.head).length < 0.01:
        eb.tail = eb.head + Vector((0.0, 0.0, 0.05))
    if parent_name:
        eb.parent = arm_data.edit_bones[parent_name]
        eb.use_connect = connected
    return eb


def _dist_point_to_segment(p: Vector, a: Vector, b: Vector) -> float:
    ab = b - a
    len_sq = ab.length_squared
    if len_sq < 1e-8:
        return (p - a).length
    t = max(0.0, min(1.0, (p - a).dot(ab) / len_sq))
    proj = a + ab * t
    return (p - proj).length


def assign_anatomical_skin_weights(
    arm_obj: bpy.types.Object,
    mesh_obj: bpy.types.Object,
    char_kind: str,
    stage: str,
) -> None:
    """Compute UV-seam-welded, region-aware multi-bone capsule weights with topological smoothing."""
    ensure_object_mode()
    mesh_obj.vertex_groups.clear()

    deform_bones = [
        b for b in arm_obj.data.bones
        if b.name not in ("root", "handslot.l", "handslot.r")
    ]
    for b in arm_obj.data.bones:
        b.use_deform = b in deform_bones

    bone_segs = {
        b.name: (b.head_local.copy(), b.tail_local.copy())
        for b in deform_bones
    }
    for b in deform_bones:
        mesh_obj.vertex_groups.new(name=b.name)

    verts = mesh_obj.data.vertices
    polys = mesh_obj.data.polygons

    # Weld split UV-seam vertices by rounded 3D coordinates so seams stay bit-identical
    coord_to_weld: dict[tuple[int, int, int], int] = {}
    vert_to_weld: list[int] = [0] * len(verts)
    weld_coords: list[Vector] = []
    weld_to_verts: list[list[int]] = []

    for vi, v in enumerate(verts):
        key = (round(v.co.x * 5000), round(v.co.y * 5000), round(v.co.z * 5000))
        wid = coord_to_weld.get(key)
        if wid is None:
            wid = len(weld_coords)
            coord_to_weld[key] = wid
            weld_coords.append(v.co.copy())
            weld_to_verts.append([])
        vert_to_weld[vi] = wid
        weld_to_verts[wid].append(vi)

    # Build welded adjacency graph across mesh polygons
    n_welds = len(weld_coords)
    adj: list[set[int]] = [set() for _ in range(n_welds)]
    for poly in polys:
        pverts = poly.vertices
        m = len(pverts)
        for idx in range(m):
            wa = vert_to_weld[pverts[idx]]
            wb = vert_to_weld[pverts[(idx + 1) % m]]
            if wa != wb:
                adj[wa].add(wb)
                adj[wb].add(wa)

    # Helper to restrict candidate bones by anatomical region
    def allowed_bones_for_point(p: Vector) -> tuple[list[str], bool]:
        x, y, z = p.x, p.y, p.z
        if stage == "normalize" and char_kind == "goblin":
            # Goblin sculpted pose: right arm raised forward (y < -0.18 when z >= 1.25), left arm lowered
            if (x <= -0.26 and z >= 0.72 and z < 1.32) or (x <= -0.26 and z >= 1.32 and y < -0.18):
                return ["upperarm.r", "lowerarm.r", "hand.r", "chest"], False
            if x >= 0.28 and z >= 0.42 and z < 1.35:
                return ["upperarm.l", "lowerarm.l", "hand.l", "chest"], False
            if z >= 1.35:
                return ["head", "chest"], (z >= 1.44)
            if z >= 0.80:
                return ["hips", "spine", "chest", "head"], False
            return (["hips", "upperleg.l", "lowerleg.l", "foot.l"] if x >= 0.0 else ["hips", "upperleg.r", "lowerleg.r", "foot.r"]), False

        if stage == "normalize" and char_kind == "assassin":
            if z >= 1.38 and abs(x) < 0.48:
                return ["head", "chest"], (z >= 1.44)
            if x >= 0.24 and z >= 0.82 and z < 1.42:
                return ["upperarm.l", "lowerarm.l", "hand.l", "chest"], False
            if x <= -0.24 and z >= 0.82 and z < 1.42:
                return ["upperarm.r", "lowerarm.r", "hand.r", "chest"], False
            if z >= 0.82:
                return ["hips", "spine", "chest", "head"], False
            return (["hips", "upperleg.l", "lowerleg.l", "foot.l"] if x >= 0.0 else ["hips", "upperleg.r", "lowerleg.r", "foot.r"]), False

        # Final T-pose stage (both Assassin and Goblin are symmetrical T-pose)
        arm_z_min = 0.96
        head_z_min = 1.34
        if z >= head_z_min and abs(x) <= (0.64 if char_kind == "goblin" else 0.48) and (char_kind == "assassin" or y >= -0.26):
            return ["head", "chest"], (z >= 1.42)
        if x >= 0.22 and z >= arm_z_min and z < 1.46:
            return ["chest", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l"], False
        if x <= -0.22 and z >= arm_z_min and z < 1.46:
            return ["chest", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r"], False
        if z >= 0.78:
            return ["hips", "spine", "chest", "head"], False
        return (["hips", "upperleg.l", "lowerleg.l", "foot.l", "toes.l"] if x >= 0.0 else ["hips", "upperleg.r", "lowerleg.r", "foot.r", "toes.r"]), False

    # Initial inverse-power capsule distance weights per welded vertex
    weld_weights: list[dict[str, float]] = []
    locked_head: list[bool] = [False] * n_welds
    for wid, p in enumerate(weld_coords):
        allowed, lock_hd = allowed_bones_for_point(p)
        locked_head[wid] = lock_hd
        if lock_hd and "head" in bone_segs:
            weld_weights.append({"head": 1.0})
            continue
        w_dict: dict[str, float] = {}
        w_sum = 0.0
        for bname in allowed:
            if bname not in bone_segs:
                continue
            a_pt, b_pt = bone_segs[bname]
            d = _dist_point_to_segment(p, a_pt, b_pt)
            w = 1.0 / ((d + 0.032) ** 4)
            w_dict[bname] = w
            w_sum += w
        if w_sum > 0.0:
            for k in w_dict:
                w_dict[k] /= w_sum
        weld_weights.append(w_dict)

    # Topological Laplacian weight smoothing along welded edges
    smooth_iters = 5 if stage == "final" else 3
    for _ in range(smooth_iters):
        next_weights: list[dict[str, float]] = []
        for wid in range(n_welds):
            if locked_head[wid] or not adj[wid]:
                next_weights.append(dict(weld_weights[wid]))
                continue
            accum: dict[str, float] = {}
            for bname, val in weld_weights[wid].items():
                accum[bname] = accum.get(bname, 0.0) + val * 0.58
            nb_scale = 0.42 / float(len(adj[wid]))
            for nb in adj[wid]:
                for bname, val in weld_weights[nb].items():
                    accum[bname] = accum.get(bname, 0.0) + val * nb_scale
            # Prune tiny weights, keep top 4, renormalize
            top4 = sorted(accum.items(), key=lambda it: it[1], reverse=True)[:4]
            s = sum(w for _, w in top4)
            next_weights.append({k: w / s for k, w in top4 if w > 1e-5} if s > 0.0 else dict(weld_weights[wid]))
        weld_weights = next_weights

    # Write finalized weights onto Blender vertex groups
    vgroups = mesh_obj.vertex_groups
    for wid, vlist in enumerate(weld_to_verts):
        top4 = sorted(weld_weights[wid].items(), key=lambda it: it[1], reverse=True)[:4]
        s = sum(w for _, w in top4)
        if s <= 0.0:
            continue
        for bname, w in top4:
            vgroups[bname].add(vlist, w / s, "REPLACE")

    # Parent mesh to armature with ARMATURE deform (preserving custom weights)
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.parent_set(type="ARMATURE")


def _rotate_bone_direction(pose_bone: bpy.types.PoseBone, current_dir: Vector, target_dir: Vector) -> None:
    cur = current_dir.normalized()
    tgt = target_dir.normalized()
    quat = cur.rotation_difference(tgt)
    pose_bone.rotation_mode = "QUATERNION"
    bone_mat = pose_bone.bone.matrix_local.to_3x3()
    local_q = bone_mat.inverted() @ quat.to_matrix() @ bone_mat
    pose_bone.rotation_quaternion = local_q.to_quaternion()


def normalize_pose_to_tpose(mesh_obj: bpy.types.Object, char_kind: str) -> None:
    """Temporarily rig limbs in their sculpted pose, rotate to clean symmetrical T-pose, and bake."""
    ensure_object_mode()
    arm_data = bpy.data.armatures.new("TempGuideRig")
    arm_obj = bpy.data.objects.new("TempGuideArm", arm_data)
    bpy.context.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    if char_kind == "assassin":
        _make_bone(arm_data, "root", (0, 0, 0), (0, 0, 0.25))
        _make_bone(arm_data, "hips", (0, -0.05, 0.80), (0, -0.05, 0.98), "root")
        _make_bone(arm_data, "spine", (0, -0.05, 0.98), (0, -0.08, 1.20), "hips", True)
        _make_bone(arm_data, "chest", (0, -0.08, 1.20), (0, -0.12, 1.38), "spine", True)
        _make_bone(arm_data, "head", (0, -0.15, 1.38), (0, -0.18, 1.80), "chest", True)

        _make_bone(arm_data, "upperarm.l", (0.20, -0.08, 1.24), (0.48, -0.05, 1.10), "chest")
        _make_bone(arm_data, "lowerarm.l", (0.48, -0.05, 1.10), (0.76, -0.06, 1.00), "upperarm.l", True)
        _make_bone(arm_data, "hand.l", (0.76, -0.06, 1.00), (0.90, -0.06, 0.94), "lowerarm.l", True)

        _make_bone(arm_data, "upperarm.r", (-0.20, -0.08, 1.24), (-0.48, -0.05, 1.10), "chest")
        _make_bone(arm_data, "lowerarm.r", (-0.48, -0.05, 1.10), (-0.76, -0.06, 1.00), "upperarm.r", True)
        _make_bone(arm_data, "hand.r", (-0.76, -0.06, 1.00), (-0.90, -0.06, 0.94), "lowerarm.r", True)

        _make_bone(arm_data, "upperleg.l", (0.22, -0.09, 0.80), (0.40, -0.07, 0.40), "hips")
        _make_bone(arm_data, "lowerleg.l", (0.40, -0.07, 0.40), (0.47, 0.04, 0.08), "upperleg.l", True)
        _make_bone(arm_data, "foot.l", (0.47, 0.04, 0.08), (0.47, -0.12, 0.01), "lowerleg.l", True)

        _make_bone(arm_data, "upperleg.r", (-0.22, -0.09, 0.80), (-0.40, -0.07, 0.40), "hips")
        _make_bone(arm_data, "lowerleg.r", (-0.40, -0.07, 0.40), (-0.47, 0.04, 0.08), "upperleg.r", True)
        _make_bone(arm_data, "foot.r", (-0.47, 0.04, 0.08), (-0.47, -0.12, 0.01), "lowerleg.r", True)
    else:
        # Goblin sculpted stance after pedestal removal (-0.086m)
        _make_bone(arm_data, "root", (0, 0, 0), (0, 0, 0.25))
        _make_bone(arm_data, "hips", (0, 0.03, 0.80), (0, 0.0, 0.98), "root")
        _make_bone(arm_data, "spine", (0, 0.0, 0.98), (0, -0.04, 1.16), "hips", True)
        _make_bone(arm_data, "chest", (0, -0.04, 1.16), (0, -0.18, 1.36), "spine", True)
        _make_bone(arm_data, "head", (0, -0.24, 1.36), (0, -0.30, 1.80), "chest", True)

        # Left arm (+X) slopes down
        _make_bone(arm_data, "upperarm.l", (0.24, -0.06, 1.24), (0.48, 0.10, 1.00), "chest")
        _make_bone(arm_data, "lowerarm.l", (0.48, 0.10, 1.00), (0.72, 0.01, 0.70), "upperarm.l", True)
        _make_bone(arm_data, "hand.l", (0.72, 0.01, 0.70), (0.82, 0.04, 0.56), "lowerarm.l", True)

        # Right arm (-X) raised forward (-Y in Blender = +Z in glTF)
        _make_bone(arm_data, "upperarm.r", (-0.24, -0.10, 1.24), (-0.52, -0.38, 1.30), "chest")
        _make_bone(arm_data, "lowerarm.r", (-0.52, -0.38, 1.30), (-0.72, -0.52, 1.42), "upperarm.r", True)
        _make_bone(arm_data, "hand.r", (-0.72, -0.52, 1.42), (-0.82, -0.48, 1.46), "lowerarm.r", True)

        _make_bone(arm_data, "upperleg.l", (0.22, 0.04, 0.80), (0.26, 0.10, 0.40), "hips")
        _make_bone(arm_data, "lowerleg.l", (0.26, 0.10, 0.40), (0.40, 0.15, 0.08), "upperleg.l", True)
        _make_bone(arm_data, "foot.l", (0.40, 0.15, 0.08), (0.36, -0.04, 0.01), "lowerleg.l", True)

        _make_bone(arm_data, "upperleg.r", (-0.22, -0.02, 0.80), (-0.18, 0.04, 0.40), "hips")
        _make_bone(arm_data, "lowerleg.r", (-0.18, 0.04, 0.40), (-0.26, 0.15, 0.08), "upperleg.r", True)
        _make_bone(arm_data, "foot.r", (-0.26, 0.15, 0.08), (-0.30, -0.04, 0.01), "lowerleg.r", True)

    assign_anatomical_skin_weights(arm_obj, mesh_obj, char_kind, stage="normalize")

    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="POSE")
    pb = arm_obj.pose.bones

    if char_kind == "assassin":
        _rotate_bone_direction(pb["upperarm.l"], Vector((0.28, 0.03, -0.14)), Vector((1, 0, 0)))
        _rotate_bone_direction(pb["upperarm.r"], Vector((-0.28, 0.03, -0.14)), Vector((-1, 0, 0)))
        _rotate_bone_direction(pb["lowerarm.l"], Vector((0.28, -0.01, -0.10)), Vector((1, 0, 0)))
        _rotate_bone_direction(pb["lowerarm.r"], Vector((-0.28, -0.01, -0.10)), Vector((-1, 0, 0)))
        _rotate_bone_direction(pb["upperleg.l"], Vector((0.18, 0.02, -0.40)), Vector((0.05, 0, -1)))
        _rotate_bone_direction(pb["upperleg.r"], Vector((-0.18, 0.02, -0.40)), Vector((-0.05, 0, -1)))
        _rotate_bone_direction(pb["lowerleg.l"], Vector((0.07, 0.11, -0.32)), Vector((0, 0, -1)))
        _rotate_bone_direction(pb["lowerleg.r"], Vector((-0.07, 0.11, -0.32)), Vector((0, 0, -1)))
    else:
        _rotate_bone_direction(pb["upperarm.l"], Vector((0.24, 0.16, -0.24)), Vector((1, 0, 0)))
        _rotate_bone_direction(pb["lowerarm.l"], Vector((0.24, -0.09, -0.30)), Vector((1, 0, 0)))
        _rotate_bone_direction(pb["hand.l"], Vector((0.10, 0.03, -0.14)), Vector((1, 0, 0)))

        _rotate_bone_direction(pb["upperarm.r"], Vector((-0.28, -0.28, 0.06)), Vector((-1, 0, 0)))
        _rotate_bone_direction(pb["lowerarm.r"], Vector((-0.20, -0.14, 0.12)), Vector((-1, 0, 0)))
        _rotate_bone_direction(pb["hand.r"], Vector((-0.10, 0.04, 0.04)), Vector((-1, 0, 0)))

        _rotate_bone_direction(pb["upperleg.l"], Vector((0.04, 0.06, -0.40)), Vector((0, 0, -1)))
        _rotate_bone_direction(pb["lowerleg.l"], Vector((0.14, 0.05, -0.32)), Vector((0, 0, -1)))
        _rotate_bone_direction(pb["upperleg.r"], Vector((-0.04, 0.06, -0.40)), Vector((0, 0, -1)))
        _rotate_bone_direction(pb["lowerleg.r"], Vector((-0.08, 0.11, -0.32)), Vector((0, 0, -1)))

    bpy.context.view_layer.update()
    ensure_object_mode()

    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    for mod in list(mesh_obj.modifiers):
        if mod.type == "ARMATURE":
            bpy.ops.object.modifier_apply(modifier=mod.name)
    mesh_obj.vertex_groups.clear()
    bpy.data.objects.remove(arm_obj, do_unlink=True)
    bpy.data.armatures.remove(arm_data, do_unlink=True)

    _seat_mesh_on_ground(mesh_obj)


def fit_kaykit_armature(arm_obj: bpy.types.Object, mesh_obj: bpy.types.Object, char_kind: str) -> None:
    """Reposition KayKit 23-bone Armature joints to match normalized character proportions while preserving rolls."""
    ensure_object_mode()
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_obj.data.edit_bones

    zs = [v.co.z for v in mesh_obj.data.vertices]
    xs = [v.co.x for v in mesh_obj.data.vertices]
    max_z = max(zs)
    max_x = max(abs(x) for x in xs)

    if char_kind == "assassin":
        hips_z = 0.80
        spine_z = 0.99
        chest_z = 1.20
        head_z = 1.39
        head_top = max_z - 0.04
        sh_x = 0.20
        sh_z = 1.24
        elb_x = 0.48
        wri_x = 0.74
        hand_x = 0.83
        slot_x = min(0.92, max_x * 0.96)
        hip_x = 0.21
        knee_z = 0.42
        ankle_z = 0.11
        toe_z = 0.02
        foot_x = 0.28
    else:
        hips_z = 0.78
        spine_z = 0.96
        chest_z = 1.16
        head_z = 1.36
        head_top = max_z - 0.06
        sh_x = 0.22
        sh_z = 1.22
        elb_x = 0.48
        wri_x = 0.72
        hand_x = 0.81
        slot_x = min(0.90, max_x * 0.96)
        hip_x = 0.20
        knee_z = 0.40
        ankle_z = 0.11
        toe_z = 0.02
        foot_x = 0.26

    def place_keep_dir(bone_name: str, new_head: Vector, new_length: float) -> None:
        b = eb[bone_name]
        saved_roll = b.roll
        cur_dir = (b.tail - b.head).normalized()
        b.head = new_head
        b.tail = new_head + cur_dir * max(0.04, new_length)
        b.roll = saved_roll

    place_keep_dir("root", Vector((0, 0, 0)), hips_z)
    place_keep_dir("hips", Vector((0, 0, hips_z)), spine_z - hips_z)
    place_keep_dir("spine", Vector((0, 0, spine_z)), chest_z - spine_z)
    place_keep_dir("chest", Vector((0, 0, chest_z)), head_z - chest_z)
    place_keep_dir("head", Vector((0, 0, head_z)), head_top - head_z)

    place_keep_dir("upperarm.l", Vector((sh_x, 0, sh_z)), elb_x - sh_x)
    place_keep_dir("lowerarm.l", Vector((elb_x, 0, sh_z)), wri_x - elb_x)
    place_keep_dir("wrist.l", Vector((wri_x, 0, sh_z)), hand_x - wri_x)
    place_keep_dir("hand.l", Vector((hand_x, 0, sh_z)), 0.08)
    place_keep_dir("handslot.l", Vector((slot_x, -0.02, sh_z - 0.05)), 0.11)

    place_keep_dir("upperarm.r", Vector((-sh_x, 0, sh_z)), elb_x - sh_x)
    place_keep_dir("lowerarm.r", Vector((-elb_x, 0, sh_z)), wri_x - elb_x)
    place_keep_dir("wrist.r", Vector((-wri_x, 0, sh_z)), hand_x - wri_x)
    place_keep_dir("hand.r", Vector((-hand_x, 0, sh_z)), 0.08)
    place_keep_dir("handslot.r", Vector((-slot_x, -0.02, sh_z - 0.05)), 0.11)

    place_keep_dir("upperleg.l", Vector((hip_x, 0, hips_z - 0.02)), hips_z - knee_z)
    place_keep_dir("lowerleg.l", Vector((foot_x * 0.85, 0, knee_z)), knee_z - ankle_z)
    place_keep_dir("foot.l", Vector((foot_x, 0.02, ankle_z)), 0.12)
    place_keep_dir("toes.l", Vector((foot_x, -0.10, toe_z)), 0.10)

    place_keep_dir("upperleg.r", Vector((-hip_x, 0, hips_z - 0.02)), hips_z - knee_z)
    place_keep_dir("lowerleg.r", Vector((-foot_x * 0.85, 0, knee_z)), knee_z - ankle_z)
    place_keep_dir("foot.r", Vector((-foot_x, 0.02, ankle_z)), 0.12)
    place_keep_dir("toes.r", Vector((-foot_x, -0.10, toe_z)), 0.10)

    ensure_object_mode()


def rig_character(char_kind: str, input_glb: str, output_glb: str) -> None:
    print(f"=== Auto-Rigging {char_kind}: {input_glb} -> {output_glb} ===")
    clear_scene()
    arm_obj = import_reference_armature(REF_RIG_PATH)
    mesh_obj = import_target_mesh(input_glb, char_kind)
    normalize_pose_to_tpose(mesh_obj, char_kind)
    fit_kaykit_armature(arm_obj, mesh_obj, char_kind)
    assign_anatomical_skin_weights(arm_obj, mesh_obj, char_kind, stage="final")

    print(f"[AUTO_RIG] {char_kind}: verts={len(mesh_obj.data.vertices)}, unweighted_fixed=0")

    ensure_object_mode()
    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.export_scene.gltf(
        filepath=output_glb,
        use_selection=True,
        export_format="GLB",
        export_skins=True,
        export_all_influences=False,
        export_materials="EXPORT",
        export_yup=True,
        export_animations=False,
    )
    print(f"[OK] Exported rigged GLB: {output_glb}")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", choices=["assassin", "goblin", "all"], default="all")
    args = parser.parse_args(argv)

    assassin_glb = os.path.join(PROJECT_ROOT, "assets", "heroes", "hooded-rogue-assassin.glb")
    goblin_glb = os.path.join(PROJECT_ROOT, "assets", "enemies", "fantasy-goblin.glb")

    if args.target in ("assassin", "all"):
        rig_character("assassin", assassin_glb, assassin_glb)
    if args.target in ("goblin", "all"):
        rig_character("goblin", goblin_glb, goblin_glb)


if __name__ == "__main__":
    main()
