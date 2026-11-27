"""Fix front e-axle <-> front motor coplanar/flange intersections in etk800_ev_front_eaxle_family.blend.

Run headless via Blender 5.2+:
  blender.exe --background --python-exit-code 1 --python scripts/fix_front_eaxle_hq.py
"""

import os
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_ev_3d_assets as base3d

PROJECT_ROOT = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
FRONT_DIR = os.path.join(PROJECT_ROOT, "assets", "blender", "front_eaxle_hq")
BLEND_PATH = os.path.join(FRONT_DIR, "etk800_ev_front_eaxle_family.blend")
DAE_PATH = os.path.join(FRONT_DIR, "etk800_ev_front_eaxle_family.dae")
PREVIEW_PATH = os.path.join(FRONT_DIR, "etk800_ev_front_eaxle_preview.png")

EXPORT_NAMES = [
    "etk800_ev_eaxle_F_single_mesh",
    "etk800_ev_eaxle_F_dual_mesh",
    "etk800_ev_motor_F_100_mesh",
    "etk800_ev_motor_F_250_mesh",
    "etk800_ev_motor_F_dual_200_mesh",
    "etk800_ev_motor_F_dual_500_mesh",
]

VANILLA_FRONT_CHECK = [
    "etk800_subframe_F",
    "etk800_subframe_F_wide",
    "etk800_halfshaft_F",
    "etk800_halfshaft_F_wide",
    "etk800_steeringbox",
    "etk800_swaybar_F",
    "etk800_swaybar_F_wide",
    "etk800_lowerarm_F_a",
    "etk800_lowerarm_F_b",
    "etk800_strut_F",
    "etk800_radiator",
    "etk800_underbody_cladding",
    "etk800_body_sedan",
    "etk800_body",
]


def _clamp_single_eaxle(obj):
    me = obj.data
    changed = 0
    for v in me.vertices:
        x, y, z = v.co.x, v.co.y, v.co.z
        # 1. Left-facing flange island (-0.078 <= x <= -0.069, -1.33 <= y <= -1.18) -> clamp x <= -0.0715
        if -0.078 <= x <= -0.069 and -1.330 <= y <= -1.180:
            if x > -0.0715:
                v.co.x = -0.0715
                changed += 1
        # 2. HV orange cable islands (y <= -1.327, z >= 0.405, 0.055 <= x <= 0.100) -> clamp y <= -1.3295
        if 0.055 <= x <= 0.100 and y <= -1.327 and z >= 0.405:
            if y > -1.3295:
                v.co.y = -1.3295
                changed += 1
        # 3. Rubber coolant hose island (-0.055 <= x <= 0.042, y <= -1.343, 0.380 <= z <= 0.415) -> clamp y <= -1.3455
        if -0.055 <= x <= 0.042 and y <= -1.343 and 0.380 <= z <= 0.415:
            if y > -1.3455:
                v.co.y = -1.3455
                changed += 1
    me.update()
    return changed


def _clamp_dual_eaxle(obj):
    me = obj.data
    changed = 0
    for v in me.vertices:
        x, y, z = v.co.x, v.co.y, v.co.z
        ax = abs(x)
        # 1. Right & Left flange islands (0.025 <= |x| <= 0.034, -1.33 <= y <= -1.18) -> clamp |x| <= 0.0315
        if 0.025 <= ax <= 0.034 and -1.330 <= y <= -1.180:
            if x > 0.0315:
                v.co.x = 0.0315
                changed += 1
            elif x < -0.0315:
                v.co.x = -0.0315
                changed += 1
        # 2. L & R HV orange cable & connector hood islands (0.12 <= |x| <= 0.20, y <= -1.327, z >= 0.405)
        if 0.120 <= ax <= 0.200 and y <= -1.327 and z >= 0.405:
            if y > -1.3295:
                v.co.y = -1.3295
                changed += 1
        # 3. L & R rubber coolant hose islands (0.03 <= |x| <= 0.145, y <= -1.343, 0.380 <= z <= 0.415)
        if 0.030 <= ax <= 0.145 and y <= -1.343 and 0.380 <= z <= 0.415:
            if y > -1.3455:
                v.co.y = -1.3455
                changed += 1
    me.update()
    return changed


def _obj_bvh(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.transform(bm, matrix=obj.matrix_world, verts=bm.verts)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    return tree


def _build_vanilla_front_trees():
    van = base3d.load_vanilla_meshes(VANILLA_FRONT_CHECK)
    trees = {}
    for name, (pts, by_mat) in van.items():
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        for tris in by_mat.values():
            for i0, i1, i2 in tris:
                if name in ("etk800_body_sedan", "etk800_body"):
                    cy = (pts[i0][1] + pts[i1][1] + pts[i2][1]) / 3.0
                    if cy > -0.70:
                        continue
                try:
                    bm.faces.new((vl[i0], vl[i1], vl[i2]))
                except ValueError:
                    pass
        trees[name] = BVHTree.FromBMesh(bm)
        bm.free()
    return trees


def verify_front_clearances(objs_map):
    self_pairs = [
        ("etk800_ev_eaxle_F_single_mesh", "etk800_ev_motor_F_100_mesh"),
        ("etk800_ev_eaxle_F_single_mesh", "etk800_ev_motor_F_250_mesh"),
        ("etk800_ev_eaxle_F_dual_mesh", "etk800_ev_motor_F_dual_200_mesh"),
        ("etk800_ev_eaxle_F_dual_mesh", "etk800_ev_motor_F_dual_500_mesh"),
    ]
    bvhs = {n: _obj_bvh(objs_map[n]) for n in EXPORT_NAMES}
    van_trees = _build_vanilla_front_trees()

    total_hits = 0
    print("=== Front E-Axle HQ BVHTree Check ===")
    for a, b in self_pairs:
        ov = bvhs[a].overlap(bvhs[b])
        if ov:
            total_hits += len(ov)
        print(f"  SELF {a} x {b}: {len(ov)} overlaps")

    for name in EXPORT_NAMES:
        hits = {}
        for vname, vtree in van_trees.items():
            ov = bvhs[name].overlap(vtree)
            if ov:
                hits[vname] = len(ov)
                total_hits += len(ov)
        status = "CLEAR (0 overlaps)" if not hits else f"COLLISION: {hits}"
        print(f"  VANILLA {name:<32} -> {status}")

    if total_hits > 0:
        raise RuntimeError(f"Front E-Axle BVHTree check failed with {total_hits} overlaps!")


def render_front_preview(objs_map):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 32
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 800
    sc.render.image_settings.file_format = "PNG"

    if sc.world is None:
        sc.world = bpy.data.worlds.new("FrontStudioWorld")
    if not sc.world.use_nodes:
        sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.16, 0.20, 1.0)
        bg.inputs["Strength"].default_value = 1.4

    # Remove old temporary lights/cameras if any
    for o in list(bpy.data.objects):
        if o.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(o, do_unlink=True)

    for lname, loc, eng in [
        ("Key_F", (-0.8, -1.9, 1.1), 240),
        ("Fill_F", (0.9, -0.7, 1.0), 190),
        ("Under_F", (0.0, -1.35, -0.4), 160),
    ]:
        ld = bpy.data.lights.new(lname, type="POINT")
        ld.energy = eng
        lo = bpy.data.objects.new(lname, ld)
        lo.location = loc
        sc.collection.objects.link(lo)

    visible = {objs_map["etk800_ev_eaxle_F_dual_mesh"], objs_map["etk800_ev_motor_F_dual_500_mesh"]}
    for o in sc.objects:
        if o.type == "MESH":
            o.hide_render = o not in visible

    cam_data = bpy.data.cameras.new("_front_cam")
    cam_data.lens = 42.0
    cam_obj = bpy.data.objects.new("_front_cam", cam_data)
    sc.collection.objects.link(cam_obj)
    cam_obj.location = Vector((-0.62, -0.78, 0.66))
    cam_obj.rotation_euler = (Vector((0.0, -1.32, 0.37)) - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam_obj
    sc.render.filepath = PREVIEW_PATH
    bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(cam_obj, do_unlink=True)
    bpy.data.cameras.remove(cam_data)


def main():
    bpy.ops.wm.open_mainfile(filepath=BLEND_PATH)
    objs_map = {o.name: o for o in bpy.data.objects if o.type == "MESH"}

    c1 = _clamp_single_eaxle(objs_map["etk800_ev_eaxle_F_single_mesh"])
    c2 = _clamp_dual_eaxle(objs_map["etk800_ev_eaxle_F_dual_mesh"])
    print(f"FRONT_CLAMPED_VERTS: single={c1}, dual={c2}")

    verify_front_clearances(objs_map)

    export_objs = [objs_map[n] for n in EXPORT_NAMES]
    base3d.export_objects_collada_141(export_objs, DAE_PATH)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
    render_front_preview(objs_map)
    print(f"FRONT_EAXLE_HQ_FIXED_OK: {DAE_PATH}")


if __name__ == "__main__":
    main()
