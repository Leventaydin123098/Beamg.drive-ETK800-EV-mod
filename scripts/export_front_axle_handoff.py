import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_ev_3d_assets as base3d

OUT_DIR = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\assets\blender\front_axle_handoff"

FRONT_REF_NAMES = [
    "etk800_subframe_F",
    "etk800_subframe_F_wide",
    "etk800_halfshaft_F",
    "etk800_halfshaft_F_wide",
    "etk800_diff_F",
    "etk800_steeringbox",
    "etk800_swaybar_F",
    "etk800_lowerarm_F_a",
    "etk800_lowerarm_F_b",
    "etk800_strut_F",
    "etk800_radiator",
    "etk800_underbody_cladding",
    "etk800_body_sedan",
]


def make_principled_material(name, rgba, metallic=0.25, roughness=0.45, alpha=1.0):
    """Create a Blender 5.2 Principled BSDF material without deprecation warnings."""
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None and hasattr(mat, "use_nodes"):
        mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF") if nt else None
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (rgba[0], rgba[1], rgba[2], 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
        if "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 0.999 and hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def get_or_create_collection(name):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(col)
    return col


def build_vanilla_obj(name, pts, by_mat, mat, collection, y_max=None):
    """Reconstruct a vanilla mesh object from world-space vertices and indexed tris."""
    used_indices = {}
    new_verts = []
    new_faces = []

    for _mname, tris in by_mat.items():
        for i0, i1, i2 in tris:
            if y_max is not None:
                cy = (pts[i0][1] + pts[i1][1] + pts[i2][1]) / 3.0
                if cy > y_max:
                    continue
            mapped = []
            for idx in (i0, i1, i2):
                if idx not in used_indices:
                    used_indices[idx] = len(new_verts)
                    new_verts.append(pts[idx])
                mapped.append(used_indices[idx])
            if mapped[0] != mapped[1] and mapped[1] != mapped[2] and mapped[0] != mapped[2]:
                new_faces.append(tuple(mapped))

    me = bpy.data.meshes.new(name)
    me.from_pydata(new_verts, [], new_faces)
    uv_layer = me.uv_layers.new(name="UVMap")
    # Simple planar UV so COLLADA/OBJ/GLB exporters never see empty UV arrays.
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            uv_layer.data[li].uv = (v.x * 0.5 + 0.5, v.y * 0.5 + 0.5)
    me.materials.append(mat)
    me.validate(clean_customdata=False)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    return obj


def make_wire_box_object(name, x0, x1, y0, y1, z0, z1, radius, mat, collection):
    """Build a crisp tubular wireframe cage (non-occluding in all CAD/render viewers)."""
    bm = bmesh.new()
    corners = [
        (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
        (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1),
    ]
    edges = [
        (0, 1), (1, 2), (2, 3), (3, 0),
        (4, 5), (5, 6), (6, 7), (7, 4),
        (0, 4), (1, 5), (2, 6), (3, 7),
    ]
    for a, b in edges:
        base3d.bm_add_tube(bm, [corners[a], corners[b]], radius, segs=8, mat_idx=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    uv_layer = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            uv_layer.data[li].uv = (0.5, 0.5)
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    return obj


def make_cv_anchor_object(name, side_sign, mat, collection):
    """Create a visible flange ring + center stub at exact inner CV coordinates."""
    cx = side_sign * 0.3551
    cy = -1.4000
    cz = 0.3200
    bm = bmesh.new()
    # Flange plate perpendicular to X at the inner CV cup face
    x_in = cx - side_sign * 0.012
    x_out = cx + side_sign * 0.004
    base3d.bm_add_cylinder_x(bm, min(x_in, x_out), max(x_in, x_out), cy, cz, 0.036, segs=28, mat_idx=0)
    # Small protruding centerline pin pointing inward toward the e-axle diff output
    pin_in = cx - side_sign * 0.042
    base3d.bm_add_cylinder_x(bm, min(pin_in, cx), max(pin_in, cx), cy, cz, 0.011, segs=16, mat_idx=0)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    uv_layer = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            uv_layer.data[li].uv = (0.5, 0.5)
    me.materials.append(mat)
    obj = bpy.data.objects.new(name, me)
    collection.objects.link(obj)
    return obj


def setup_handoff_studio():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 800
    sc.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("HandoffStudioWorld")
    if world.node_tree is None and hasattr(world, "use_nodes"):
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background") if world.node_tree else None
    if bg:
        bg.inputs["Color"].default_value = (0.14, 0.16, 0.19, 1.0)
        bg.inputs["Strength"].default_value = 1.4
    sc.world = world

    lights = [
        ("Key_FrontTop", (-1.4, -2.8, 1.8), 420),
        ("Fill_RightTop", (1.6, -0.6, 1.6), 340),
        ("Rim_Bottom", (0.0, -1.4, -0.9), 260),
    ]
    for lname, loc, energy in lights:
        ld = bpy.data.lights.new(lname, type="POINT")
        ld.energy = energy
        lo = bpy.data.objects.new(lname, ld)
        lo.location = loc
        sc.collection.objects.link(lo)


def render_view(out_png, cam_pos, target_pos, visible_objs, ortho=False, ortho_scale=1.35):
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.hide_render = obj not in visible_objs

    cam_data = bpy.data.cameras.new("_handoff_cam")
    if ortho:
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = ortho_scale
    else:
        cam_data.lens = 38.0
    cam_obj = bpy.data.objects.new("_handoff_cam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(cam_pos)
    direction = Vector(target_pos) - Vector(cam_pos)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(cam_obj, do_unlink=True)
    bpy.data.cameras.remove(cam_data)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    base3d.clear_scene()

    vanilla = base3d.load_vanilla_meshes(FRONT_REF_NAMES)

    col_sub = get_or_create_collection("Ref_Subframe_and_Suspension")
    col_aero = get_or_create_collection("Ref_Cooling_and_Aero")
    col_body = get_or_create_collection("Ref_Body_Shell")
    col_diff = get_or_create_collection("Ref_Legacy_Diff")
    col_guides = get_or_create_collection("Ref_Clearance_Guides")

    mats = {
        "subframe": make_principled_material("ref_subframe", (0.24, 0.27, 0.31, 1.0), 0.70, 0.42),
        "halfshaft": make_principled_material("ref_halfshaft", (0.14, 0.48, 0.82, 1.0), 0.75, 0.30),
        "steering": make_principled_material("ref_steering", (0.86, 0.68, 0.16, 1.0), 0.65, 0.35),
        "swaybar": make_principled_material("ref_swaybar", (0.92, 0.36, 0.10, 1.0), 0.55, 0.32),
        "susp": make_principled_material("ref_arms_struts", (0.40, 0.43, 0.47, 1.0), 0.70, 0.40),
        "radiator": make_principled_material("ref_radiator", (0.15, 0.20, 0.22, 1.0), 0.60, 0.48),
        "underbody": make_principled_material("ref_underbody", (0.08, 0.09, 0.11, 1.0), 0.08, 0.72),
        "legacy_diff": make_principled_material("ref_legacy_diff", (0.62, 0.24, 0.68, 1.0), 0.55, 0.42),
        "body": make_principled_material("ref_body_ghost", (0.62, 0.66, 0.72, 1.0), 0.25, 0.35, alpha=0.20),
        "cv_anchor": make_principled_material("ref_anchor_cv", (0.06, 0.92, 0.38, 1.0), 0.25, 0.25),
        "frunk_red": make_principled_material("ref_guide_frunk_red", (0.92, 0.14, 0.14, 1.0), 0.15, 0.35),
        "safe_green": make_principled_material("ref_guide_safe_green", (0.14, 0.88, 0.48, 1.0), 0.15, 0.35),
    }

    # Register diffuse colors in base3d.MATERIALS_SPEC so COLLADA export writes accurate tint colors.
    base3d.MATERIALS_SPEC.update({
        "ref_subframe": (0.24, 0.27, 0.31, 1.0),
        "ref_halfshaft": (0.14, 0.48, 0.82, 1.0),
        "ref_steering": (0.86, 0.68, 0.16, 1.0),
        "ref_swaybar": (0.92, 0.36, 0.10, 1.0),
        "ref_arms_struts": (0.40, 0.43, 0.47, 1.0),
        "ref_radiator": (0.15, 0.20, 0.22, 1.0),
        "ref_underbody": (0.08, 0.09, 0.11, 1.0),
        "ref_legacy_diff": (0.62, 0.24, 0.68, 1.0),
        "ref_body_ghost": (0.62, 0.66, 0.72, 0.25),
        "ref_anchor_cv": (0.06, 0.92, 0.38, 1.0),
        "ref_guide_frunk_red": (0.92, 0.14, 0.14, 1.0),
        "ref_guide_safe_green": (0.14, 0.88, 0.48, 1.0),
    })

    spec = [
        ("etk800_subframe_F", "subframe", col_sub, None),
        ("etk800_subframe_F_wide", "subframe", col_sub, None),
        ("etk800_halfshaft_F", "halfshaft", col_sub, None),
        ("etk800_halfshaft_F_wide", "halfshaft", col_sub, None),
        ("etk800_steeringbox", "steering", col_sub, None),
        ("etk800_swaybar_F", "swaybar", col_sub, None),
        ("etk800_lowerarm_F_a", "susp", col_sub, None),
        ("etk800_lowerarm_F_b", "susp", col_sub, None),
        ("etk800_strut_F", "susp", col_sub, None),
        ("etk800_radiator", "radiator", col_aero, None),
        ("etk800_underbody_cladding", "underbody", col_aero, -0.78),
        ("etk800_body_sedan", "body", col_body, -0.78),
        ("etk800_diff_F", "legacy_diff", col_diff, None),
    ]

    objs = {}
    for mname, mkey, col, y_max in spec:
        if mname not in vanilla:
            raise KeyError(f"Missing vanilla mesh: {mname}")
        pts, by_mat = vanilla[mname]
        objs[mname] = build_vanilla_obj(mname, pts, by_mat, mats[mkey], col, y_max=y_max)

    objs["_anchor_CV_inner_FL"] = make_cv_anchor_object("_anchor_CV_inner_FL", -1.0, mats["cv_anchor"], col_guides)
    objs["_anchor_CV_inner_FR"] = make_cv_anchor_object("_anchor_CV_inner_FR", 1.0, mats["cv_anchor"], col_guides)
    objs["_clearance_frunk_ceiling"] = make_wire_box_object(
        "_clearance_frunk_ceiling", -0.36, 0.36, -1.76, -1.14, 0.515, 0.525, 0.003, mats["frunk_red"], col_guides
    )
    objs["_clearance_front_axle_safe_zone"] = make_wire_box_object(
        "_clearance_front_axle_safe_zone", -0.352, 0.352, -1.50, -1.12, 0.275, 0.495, 0.0028, mats["safe_green"], col_guides
    )

    # Save native .blend
    blend_path = os.path.join(OUT_DIR, "etk800_front_bay_reference.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    # Export .glb (glTF 2.0 binary; standard glTF +Y up)
    glb_path = os.path.join(OUT_DIR, "etk800_front_bay_reference.glb")
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )

    # Export .obj + .mtl (exact Z-up BeamNG axes)
    obj_path = os.path.join(OUT_DIR, "etk800_front_bay_reference.obj")
    bpy.ops.wm.obj_export(
        filepath=obj_path,
        forward_axis="Y",
        up_axis="Z",
        apply_modifiers=True,
        export_materials=True,
        export_uv=True,
        export_normals=True,
    )

    # Export COLLADA 1.4.1 (2005/11)
    dae_path = os.path.join(OUT_DIR, "etk800_front_bay_reference.dae")
    export_list = list(objs.values())
    base3d.export_objects_collada_141(export_list, dae_path)

    # Render 3 crisp unobstructed engineering views (hide wide duplicate & opaque cladding/body obstruction in iso/top/side)
    setup_handoff_studio()

    bay_core = {
        objs["etk800_subframe_F"],
        objs["etk800_halfshaft_F"],
        objs["etk800_steeringbox"],
        objs["etk800_swaybar_F"],
        objs["etk800_lowerarm_F_a"],
        objs["etk800_lowerarm_F_b"],
        objs["etk800_strut_F"],
        objs["etk800_radiator"],
        objs["_anchor_CV_inner_FL"],
        objs["_anchor_CV_inner_FR"],
        objs["_clearance_frunk_ceiling"],
        objs["_clearance_front_axle_safe_zone"],
    }
    iso_set = set(bay_core) | {objs["etk800_body_sedan"], objs["etk800_diff_F"]}
    render_view(
        os.path.join(OUT_DIR, "ref_front_bay_iso.png"),
        cam_pos=(-1.05, -2.25, 0.98),
        target_pos=(0.0, -1.40, 0.34),
        visible_objs=iso_set,
        ortho=False,
    )
    render_view(
        os.path.join(OUT_DIR, "ref_front_bay_top.png"),
        cam_pos=(0.0, -1.40, 1.55),
        target_pos=(0.0, -1.40, 0.32),
        visible_objs=bay_core,
        ortho=True,
        ortho_scale=1.45,
    )
    side_set = set(bay_core) | {objs["etk800_underbody_cladding"]}
    render_view(
        os.path.join(OUT_DIR, "ref_front_bay_side.png"),
        cam_pos=(-1.40, -1.40, 0.38),
        target_pos=(0.0, -1.40, 0.36),
        visible_objs=side_set,
        ortho=True,
        ortho_scale=1.18,
    )

    print(f"HANDOFF_DONE: exported {len(export_list)} objects to {OUT_DIR}")


if __name__ == "__main__":
    main()
