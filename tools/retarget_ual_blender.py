"""Blender 4.x animation retargeter: Quaternius UAL (CC0) -> KayKit Rig_Medium.

Usage:
    blender --background --python tools/retarget_ual_blender.py

Reads:
    assets/animations/AnimationLibrary_Godot_Standard.gltf (Quaternius CC0 1.0)
    assets/rigs/Rig_Medium_General.glb (23-bone KayKit Medium reference rig)

Exports:
    assets/rigs/Rig_Medium_QuaterniusUAL.glb
Containing retargeted clips:
    Dodge_Roll (from Roll)
    UAL_Walk (from Walk_Loop)
    UAL_Sprint (from Sprint_Loop)
    UAL_Sword_Attack (from Sword_Attack)
    UAL_Sword_Idle (from Sword_Idle)
    UAL_Hit_Chest (from Hit_Chest)
    UAL_Death (from Death01)
    UAL_Spell_Shoot (from Spell_Simple_Shoot)
    UAL_Punch (from Punch_Jab)
"""

import os
import bpy
from mathutils import Matrix, Vector


SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
UAL_GLTF = os.path.join(PROJECT_ROOT, "assets", "animations", "AnimationLibrary_Godot_Standard.gltf")
REF_RIG = os.path.join(PROJECT_ROOT, "assets", "rigs", "Rig_Medium_General.glb")
OUT_RIG = os.path.join(PROJECT_ROOT, "assets", "rigs", "Rig_Medium_QuaterniusUAL.glb")

# Topological order (parent before child) mapping KayKit bone <- Quaternius DEF bone
BONE_MAP: list[tuple[str, str]] = [
    ("hips", "DEF-hips"),
    ("spine", "DEF-spine.002"),
    ("chest", "DEF-spine.003"),
    ("head", "DEF-head"),
    ("upperarm.l", "DEF-upper_arm.L"),
    ("lowerarm.l", "DEF-forearm.L"),
    ("hand.l", "DEF-hand.L"),
    ("upperarm.r", "DEF-upper_arm.R"),
    ("lowerarm.r", "DEF-forearm.R"),
    ("hand.r", "DEF-hand.R"),
    ("upperleg.l", "DEF-thigh.L"),
    ("lowerleg.l", "DEF-shin.L"),
    ("foot.l", "DEF-foot.L"),
    ("toes.l", "DEF-toe.L"),
    ("upperleg.r", "DEF-thigh.R"),
    ("lowerleg.r", "DEF-shin.R"),
    ("foot.r", "DEF-foot.R"),
    ("toes.r", "DEF-toe.R"),
]

CLIPS_TO_EXPORT: dict[str, str] = {
    "Roll": "Dodge_Roll",
    "Walk_Loop": "UAL_Walk",
    "Sprint_Loop": "UAL_Sprint",
    "Sword_Attack": "UAL_Sword_Attack",
    "Sword_Idle": "UAL_Sword_Idle",
    "Hit_Chest": "UAL_Hit_Chest",
    "Death01": "UAL_Death",
    "Spell_Simple_Shoot": "UAL_Spell_Shoot",
    "Punch_Jab": "UAL_Punch",
}


def import_armature(path: str, tag: str) -> tuple[bpy.types.Object, list[bpy.types.Object]]:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    added = [o for o in bpy.data.objects if o not in before]
    arm = next((o for o in added if o.type == "ARMATURE"), None)
    meshes = [o for o in added if o.type == "MESH"]
    for o in added:
        if o != arm and o not in meshes:
            bpy.data.objects.remove(o, do_unlink=True)
    if arm is None:
        raise RuntimeError(f"No Armature in {path}")
    arm.name = tag
    return arm, meshes


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    src_arm, src_meshes = import_armature(UAL_GLTF, "UAL_Src")
    for m in src_meshes:
        bpy.data.objects.remove(m, do_unlink=True)

    dst_arm, dst_meshes = import_armature(REF_RIG, "Rig_Medium")
    # Keep tiny dummy mesh or delete — anim_bridge only needs Skeleton3D + AnimationPlayer,
    # keeping Rig_Medium_General's meshes ensures glTF exporter writes a valid skin!
    dst_arm.animation_data_clear()
    dst_arm.animation_data_create()

    # Record rest rotations in armature space
    src_rest = {
        b.name: b.matrix_local.to_3x3().copy()
        for b in src_arm.data.bones
    }
    dst_rest = {
        b.name: b.matrix_local.to_3x3().copy()
        for b in dst_arm.data.bones
    }

    src_hips_z = max(0.1, src_arm.data.bones["DEF-hips"].head_local.z)
    dst_hips_z = max(0.1, dst_arm.data.bones["hips"].head_local.z)
    hips_scale = dst_hips_z / src_hips_z

    # Ensure destination pose bones use quaternion rotation mode
    for pb in dst_arm.pose.bones:
        pb.rotation_mode = "QUATERNION"

    # Match source actions by prefix/exact name (Blender glTF import sometimes appends suffix or keeps exact)
    actions_by_name = {act.name: act for act in bpy.data.actions}
    print("Available UAL actions:", sorted(actions_by_name.keys()))

    baked_actions: list[bpy.types.Action] = []
    scene = bpy.context.scene

    for src_name, dst_name in CLIPS_TO_EXPORT.items():
        src_act = actions_by_name.get(src_name) or actions_by_name.get(src_name + "_Rig")
        if src_act is None:
            print(f"[WARN] Missing source action {src_name}")
            continue

        if src_arm.animation_data is None:
            src_arm.animation_data_create()
        src_arm.animation_data.action = src_act

        f_start = int(round(src_act.frame_range[0]))
        f_end = int(round(src_act.frame_range[1]))

        dst_act = bpy.data.actions.new(name=dst_name)
        dst_act.use_fake_user = True
        dst_arm.animation_data.action = dst_act

        for frame in range(f_start, f_end + 1):
            scene.frame_set(frame)

            # Hips vertical/local delta scaled by hip height ratio
            src_hips_pb = src_arm.pose.bones["DEF-hips"]
            dst_hips_pb = dst_arm.pose.bones["hips"]
            src_hips_delta = (src_hips_pb.matrix.translation - src_hips_pb.bone.head_local) * hips_scale
            dst_hips_pb.location = dst_rest["hips"].inverted() @ src_hips_delta

            # Compute bone-local quaternions analytically in topological parent-to-child order
            posed_world: dict[str, Matrix] = {"root": dst_rest["root"].copy()}
            for dst_bname, src_bname in BONE_MAP:
                if dst_bname not in dst_arm.pose.bones or src_bname not in src_arm.pose.bones:
                    continue
                spb = src_arm.pose.bones[src_bname]
                dpb = dst_arm.pose.bones[dst_bname]

                m_src_anim = spb.matrix.to_3x3()
                delta_arm = m_src_anim @ src_rest[src_bname].inverted()
                m_dst_target = delta_arm @ dst_rest[dst_bname]

                parent_name = dpb.parent.name if dpb.parent else "root"
                m_parent_posed = posed_world.get(parent_name, dst_rest.get(parent_name, Matrix.Identity(3)))
                m_parent_rest = dst_rest.get(parent_name, Matrix.Identity(3))
                m_rel_rest = m_parent_rest.inverted() @ dst_rest[dst_bname]
                m_pose_local = m_rel_rest.inverted() @ m_parent_posed.inverted() @ m_dst_target

                dpb.rotation_quaternion = m_pose_local.to_quaternion()
                posed_world[dst_bname] = m_dst_target

            dst_hips_pb.keyframe_insert(data_path="location", frame=frame)
            for dst_bname, _ in BONE_MAP:
                if dst_bname in dst_arm.pose.bones:
                    dst_arm.pose.bones[dst_bname].keyframe_insert(data_path="rotation_quaternion", frame=frame)

        # Push action to NLA track so glTF exporter exports all actions cleanly
        track = dst_arm.animation_data.nla_tracks.new()
        track.name = dst_name
        strip = track.strips.new(dst_name, f_start, dst_act)
        strip.name = dst_name
        baked_actions.append(dst_act)
        print(f"[OK] Retargeted {src_name} -> {dst_name} (frames {f_start}..{f_end})")

    # Clear active action & remove source rig + unbaked actions so only our 9 retargeted clips export
    dst_arm.animation_data.action = None
    bpy.data.objects.remove(src_arm, do_unlink=True)
    baked_set = set(baked_actions)
    for act in list(bpy.data.actions):
        if act not in baked_set:
            bpy.data.actions.remove(act, do_unlink=True)

    bpy.ops.object.select_all(action="DESELECT")
    dst_arm.select_set(True)
    for m in dst_meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = dst_arm

    bpy.ops.export_scene.gltf(
        filepath=OUT_RIG,
        use_selection=True,
        export_format="GLB",
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_nla_strips=True,
        export_nla_strips_merged_animation_name="",
        export_skins=True,
        export_yup=True,
    )
    print(f"[OK] Exported {len(baked_actions)} retargeted clips to {OUT_RIG}")


if __name__ == "__main__":
    main()
