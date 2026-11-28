"""Assemble HQ Active Rear + Front Aero meshes & carbon PBR textures into src/vehicles/etk800/etk800_ev_active_aero.dae.

Run headless via Blender 5.2+:
  blender.exe --background --python-exit-code 1 --python scripts/assemble_active_aero_dae.py
"""

import json
import math
import os
import shutil
import sys
import xml.etree.ElementTree as ET

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_ev_3d_assets as base3d
import build_active_rear_aero_hq as rear_aero
import build_active_front_aero_hq as front_aero

PROJECT_ROOT = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
SRC_ETK800 = os.path.join(PROJECT_ROOT, "src", "vehicles", "etk800")
SRC_TEX_DIR = os.path.join(SRC_ETK800, "textures")
OUT_DAE = os.path.join(SRC_ETK800, "etk800_ev_active_aero.dae")

REAR_WING_PIVOT = rear_aero.REAR_WING_PIVOT
REAR_DIFF_PIVOT = rear_aero.REAR_DIFF_PIVOT
FRONT_SPLIT_PIVOT = front_aero.FRONT_SPLIT_PIVOT
FRONT_RODS_PIVOT = front_aero.FRONT_RODS_PIVOT


def recenter_obj_to_pivot(obj, pivot_vec):
    """Shift vertices into local pivot coordinates and zero world transform for clean COLLADA 1.4.1 prop export."""
    pv = Vector(pivot_vec)
    for v in obj.data.vertices:
        v.co -= pv
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return tuple(round(c, 5) for c in pv)


def copy_carbon_textures_to_src():
    tex_paths = rear_aero.generate_carbon_pbr_textures()
    os.makedirs(SRC_TEX_DIR, exist_ok=True)
    for key in ("carbon_b", "carbon_n", "carbon_r"):
        src_f = tex_paths[key]
        dst_f = os.path.join(SRC_TEX_DIR, os.path.basename(src_f))
        shutil.copy2(src_f, dst_f)
    return tex_paths


def build_rear_4bar_arm_pair(sample_z, sample_inner_z, mats):
    """Build articulated parallel 4-bar swing-arms moving the rear wing UPWARD & REARWARD."""
    mat_list = [
        "etk800_ev_aluminum_dark",  # 0
        "etk800_ev_satin_chrome",   # 1
        "etk800_ev_gloss_black",    # 2
    ]

    z_floor, z_car, dz0, theta0, dy0 = rear_aero.get_rear_4bar_kinematics(sample_z, sample_inner_z)
    y_front_pin = rear_aero.REAR_ARM_Y_FRONT
    y_rear_pin = rear_aero.REAR_ARM_Y_REAR
    y_c_front = y_front_pin - dy0
    y_c_rear = y_rear_pin - dy0

    objs = {}
    pivots = {}

    for sx, side_lbl in [(-1.0, "L"), (1.0, "R")]:
        ax = sx * rear_aero.REAR_ARM_X
        hx = sx * (rear_aero.REAR_ARM_X - 0.038)

        # 1. Front 4-bar twin forged arms pivoted at (ax, y_front_pin, z_floor)
        # Terminate cleanly 4.0 mm below z_car so head clevis walls & carriage never overlap in BVH
        bm_f = bmesh.new()
        for ox in (-0.0075, 0.0075):
            rear_aero.add_beam_strut(
                bm_f,
                (ax + ox, y_front_pin, z_floor),
                (ax + ox, y_c_front, z_car - 0.0040),
                0.0038,
                0.0040,
                mat_idx=0,
            )
        rear_aero.add_beam_strut(bm_f, (ax - 0.013, y_c_front, z_car - 0.0040), (ax + 0.013, y_c_front, z_car - 0.0040), 0.0022, 0.0022, mat_idx=1)

        arm_obj = rear_aero.finalize_mesh_obj(f"etk800_ev_wing_arm_{side_lbl}_mesh", bm_f, mat_list, mats, sharp_deg=36.0)
        piv_f = (ax, y_front_pin, z_floor)
        pivots[arm_obj.name] = recenter_obj_to_pivot(arm_obj, piv_f)
        objs[arm_obj.name] = arm_obj

        # 2. Rear 4-bar forged box arm + companion hydraulic strut pivoted at (ax, y_rear_pin, z_floor)
        # Terminate strictly at z_car - 0.0040 (zero rod protrusion!)
        bm_r = bmesh.new()
        rear_aero.add_beam_strut(
            bm_r,
            (ax, y_rear_pin, z_floor),
            (ax, y_c_rear, z_car - 0.0040),
            0.0056,
            0.0040,
            mat_idx=0,
        )
        rear_aero.add_beam_strut(bm_r, (ax - 0.013, y_c_rear, z_car - 0.0040), (ax + 0.013, y_c_rear, z_car - 0.0040), 0.0022, 0.0022, mat_idx=1)
        p_h0 = Vector((hx, y_rear_pin, z_floor))
        p_h1 = Vector((hx, y_c_rear, z_car - 0.0080))
        dh = p_h1 - p_h0
        rear_aero.add_beam_strut(bm_r, p_h0, p_h0 + dh * 0.48, 0.0058, 0.0058, mat_idx=0)
        rear_aero.add_beam_strut(bm_r, p_h0 + dh * 0.48, p_h0 + dh * 0.54, 0.0066, 0.0066, mat_idx=2)
        rear_aero.add_beam_strut(bm_r, p_h0 + dh * 0.54, p_h1, 0.0038, 0.0038, mat_idx=1)

        strut_obj = rear_aero.finalize_mesh_obj(f"etk800_ev_wing_strut_{side_lbl}_mesh", bm_r, mat_list, mats, sharp_deg=36.0)
        piv_r = (ax, y_rear_pin, z_floor)
        pivots[strut_obj.name] = recenter_obj_to_pivot(strut_obj, piv_r)
        objs[strut_obj.name] = strut_obj

    return objs, pivots, (z_floor, z_car, dz0, math.degrees(theta0), dy0, y_front_pin, y_rear_pin)


def build_front_rods_prop(mats):
    """Build twin exposed upper front hydraulic tie-rod stabilizer struts at Stage 3 geometry."""
    mat_list = [
        "etk800_ev_aluminum_dark",  # 0
        "etk800_ev_satin_chrome",   # 1
        "etk800_ev_gloss_black",    # 2
    ]
    bm = bmesh.new()
    for sx in (-1.0, 1.0):
        ux = sx * 0.265
        p_upper = Vector((ux, -2.172, 0.302))
        p_lower = Vector((ux, -2.445, 0.182))
        front_aero.add_hydraulic_cylinder(
            bm, p_upper, p_lower,
            r_barrel=0.0056, r_rod=0.0035, barrel_frac=0.45,
            mat_barrel=0, mat_collar=2, mat_rod=1,
        )
    obj = front_aero.finalize_mesh_obj("etk800_ev_splitter_F_rods_mesh", bm, mat_list, mats, sharp_deg=36.0)
    piv = recenter_obj_to_pivot(obj, FRONT_RODS_PIVOT)
    return obj, piv


def build_front_louver_prop(name, x_lo, x_hi, y_mid, curve_dy, z_center, chord_h, thick_t, mats, side_trunnion_dir=0, center_link=False):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_satin_chrome",  # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm = bmesh.new()
    nx = 14 if abs(x_hi - x_lo) > 0.30 else 8
    half_span = max(1e-4, 0.5 * (x_hi - x_lo))
    x_mid = 0.5 * (x_lo + x_hi)
    y_fn = lambda x: y_mid + curve_dy * (((x - x_mid) / half_span) ** 2)

    front_aero._add_curved_louver_blade(
        bm, x_lo, x_hi, y_fn, z_center,
        chord_h=chord_h, thick_t=thick_t, tilt_rad=0.0,
        mat_blade=0, mat_accent=1, nx=nx,
    )
    if side_trunnion_dir != 0:
        for sx in (-1.0, 1.0):
            px = x_hi if sx > 0 else x_lo
            rear_aero.add_beam_strut(
                bm,
                (px - sx * 0.006, y_fn(px), z_center),
                (px + sx * 0.006, y_fn(px), z_center),
                0.0036, 0.0036, mat_idx=3,
            )
    if center_link:
        base3d.bm_add_box(bm, x_mid, y_fn(x_mid) - 0.004, z_center + 0.018, 0.012, 0.010, 0.036, mat_idx=3)

    obj = front_aero.finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)
    piv = recenter_obj_to_pivot(obj, (x_mid, y_mid, z_center))
    return obj, piv


def main():
    base3d.clear_scene()
    tex_paths = copy_carbon_textures_to_src()
    mats = front_aero.make_aero_materials(tex_paths)

    pivots = {}
    export_objs = []

    # ------------------------------------------------------------------
    # 1. Rear Active Aero Meshes
    # ------------------------------------------------------------------
    van_r = base3d.load_vanilla_meshes_with_uvs(["etk800_trunk_sedan"])
    trunk_pts, trunk_by_mat_uvs = van_r["etk800_trunk_sedan"]
    _ot, _it, sample_z, sample_inner_z, sample_trunk_uvs = rear_aero.make_trunk_surface_and_uv_samplers(
        trunk_pts, trunk_by_mat_uvs
    )

    trunk_obj = rear_aero.build_recessed_trunk_obj(trunk_pts, trunk_by_mat_uvs, sample_z, sample_inner_z, mats)
    trunk_obj.location = (0.0, 0.0, 0.0)
    export_objs.append(trunk_obj)

    wing_C = rear_aero.build_unified_wing_section(
        "etk800_ev_wing_C_mesh",
        -rear_aero.WING_C_HALF_W, rear_aero.WING_C_HALF_W,
        sample_z, sample_trunk_uvs, True, mats, nx=14, ny=10,
    )

    wing_L = rear_aero.build_unified_wing_section(
        "etk800_ev_wing_L_mesh",
        -(rear_aero.BAY_HALF_W - 0.0018), -0.0006,
        sample_z, sample_trunk_uvs, False, mats, nx=22, ny=10, tip_cap_side=-1.0,
    )
    wing_R = rear_aero.build_unified_wing_section(
        "etk800_ev_wing_R_mesh",
        0.0006, rear_aero.BAY_HALF_W - 0.0018,
        sample_z, sample_trunk_uvs, False, mats, nx=22, ny=10, tip_cap_side=+1.0,
    )
    head = rear_aero.build_wing_head_obj(sample_z, sample_inner_z, mats)
    carriage = rear_aero.build_wing_carriage_obj(sample_z, sample_inner_z, mats)

    rear_wing_pivot = rear_aero.get_rear_wing_pivot(sample_z, sample_inner_z)
    rear_aero.REAR_WING_PIVOT = rear_wing_pivot
    global REAR_WING_PIVOT
    REAR_WING_PIVOT = rear_wing_pivot

    for wobj in (wing_C, wing_L, wing_R, head, carriage):
        pivots[wobj.name] = recenter_obj_to_pivot(wobj, rear_wing_pivot)
        export_objs.append(wobj)

    # Fins are built already upright (+Z) around rest_pivot; zero obj.location so COLLADA origin = pivot!
    for sgn, lbl in [(-1.0, "L"), (1.0, "R")]:
        fin = rear_aero.build_wing_fin_obj(f"etk800_ev_wing_fin_{lbl}_mesh", sgn, sample_z, mats)
        rp = Vector(fin["rest_pivot"])
        fin.location = (0.0, 0.0, 0.0)
        pivots[fin.name] = tuple(round(c, 5) for c in rp)
        export_objs.append(fin)

    arm_objs, arm_pivs, bar_dims = build_rear_4bar_arm_pair(sample_z, sample_inner_z, mats)
    for k, o in arm_objs.items():
        export_objs.append(o)
        pivots[k] = arm_pivs[k]

    diff_wide, diff_wide_cut, diff_std, diff_flaps = rear_aero.build_active_rear_diffuser_suite(mats)
    for d_obj in (diff_wide, diff_wide_cut, diff_std):
        d_obj.location = (0.0, 0.0, 0.0)
        export_objs.append(d_obj)
    diff_rp = Vector(diff_flaps["rest_pivot"])
    diff_flaps.location = (0.0, 0.0, 0.0)
    pivots[diff_flaps.name] = tuple(round(c, 5) for c in diff_rp)
    export_objs.append(diff_flaps)

    # ------------------------------------------------------------------
    # 2. Front Active Aero Meshes
    # ------------------------------------------------------------------
    van_f = base3d.load_vanilla_meshes(["etk800_bumper_F_sport"])
    bumper_bvh = front_aero.build_bumper_bvh(van_f)
    front_tray = front_aero.build_front_aero_tray(mats, bumper_bvh=bumper_bvh)
    front_tray.location = (0.0, 0.0, 0.0)
    export_objs.append(front_tray)

    sp_C = front_aero.build_splitter_blade("etk800_ev_splitter_F_C_mesh", -front_aero.SPLITTER_C_HALF_W, front_aero.SPLITTER_C_HALF_W, True, mats, side_sign=0.0)
    sp_L = front_aero.build_splitter_blade("etk800_ev_splitter_F_L_mesh", -front_aero.SPLITTER_LR_MAX_DEP_X, -front_aero.SPLITTER_LR_MIN_DEP_X, False, mats, side_sign=-1.0)
    sp_R = front_aero.build_splitter_blade("etk800_ev_splitter_F_R_mesh", front_aero.SPLITTER_LR_MIN_DEP_X, front_aero.SPLITTER_LR_MAX_DEP_X, False, mats, side_sign=+1.0)
    for sobj in (sp_C, sp_L, sp_R):
        pivots[sobj.name] = recenter_obj_to_pivot(sobj, FRONT_SPLIT_PIVOT)
        export_objs.append(sobj)

    for sgn, lbl in [(-1.0, "L"), (1.0, "R")]:
        sfin = front_aero.build_splitter_corner_fin(f"etk800_ev_splitter_fin_F_{lbl}_mesh", sgn, mats)
        rp = Vector(sfin["rest_pivot"])
        sfin.location = (0.0, 0.0, 0.0)
        pivots[sfin.name] = tuple(round(c, 5) for c in rp)
        export_objs.append(sfin)

    for sgn, lbl in [(-1.0, "L"), (1.0, "R")]:
        uflap = front_aero.build_front_upper_wing_flap(f"etk800_ev_front_wing_flap_{lbl}_mesh", sgn, mats)
        rp = Vector(uflap["rest_pivot"])
        uflap.location = (0.0, 0.0, 0.0)
        pivots[uflap.name] = tuple(round(c, 5) for c in rp)
        export_objs.append(uflap)

    bm_mech = bmesh.new()
    y_car = -1.870
    z_car = 0.188
    base3d.bm_add_box(bm_mech, 0.0, y_car, z_car, 0.72, 0.032, 0.014, mat_idx=0)
    for sx in (-1.0, 1.0):
        front_aero.add_beam_strut(bm_mech, (sx * 0.145, -1.960, 0.218), (sx * 0.145, y_car - 0.010, z_car), 0.0050, 0.0050, mat_idx=1)
        front_aero.add_hydraulic_cylinder(
            bm_mech, (sx * 0.085, -1.960, 0.218), (sx * 0.085, y_car + 0.005, z_car),
            r_barrel=0.0090, r_rod=0.0054, barrel_frac=0.48, mat_barrel=0, mat_collar=2, mat_rod=1,
        )
        front_aero.add_beam_strut(bm_mech, (sx * 0.14, y_car + 0.012, z_car - 0.002), (sx * 0.365, y_car + 0.012, z_car - 0.002), 0.0042, 0.0042, mat_idx=1)
        front_aero.add_hydraulic_cylinder(
            bm_mech, (sx * 0.205, y_car - 0.012, z_car - 0.002), (sx * 0.365, y_car - 0.012, z_car - 0.002),
            r_barrel=0.0074, r_rod=0.0042, barrel_frac=0.46, mat_barrel=0, mat_collar=2, mat_rod=1,
        )
    sp_mech = front_aero.finalize_mesh_obj(
        "etk800_ev_splitter_F_mech_mesh", bm_mech,
        ["etk800_ev_aluminum_dark", "etk800_ev_satin_chrome", "etk800_ev_gloss_black"],
        mats, sharp_deg=36.0,
    )
    pivots[sp_mech.name] = recenter_obj_to_pivot(sp_mech, FRONT_SPLIT_PIVOT)
    export_objs.append(sp_mech)

    sp_rods, rods_piv = build_front_rods_prop(mats)
    pivots[sp_rods.name] = rods_piv
    export_objs.append(sp_rods)

    louver_specs = [
        ("etk800_ev_front_flaps_C_hi_mesh", -0.228, 0.228, -2.212, 0.032, 0.362, 0.035, 0.0095, 1, False),
        ("etk800_ev_front_flaps_C_lo_mesh", -0.228, 0.228, -2.192, 0.030, 0.323, 0.035, 0.0095, 1, True),
        ("etk800_ev_front_flaps_L_hi_mesh", -0.742, -0.624, -1.948, 0.022, 0.440, 0.032, 0.0090, 0, True),
        ("etk800_ev_front_flaps_L_lo_mesh", -0.742, -0.624, -1.934, 0.022, 0.402, 0.030, 0.0090, 0, False),
        ("etk800_ev_front_flaps_R_hi_mesh", 0.624, 0.742, -1.948, 0.022, 0.440, 0.032, 0.0090, 0, True),
        ("etk800_ev_front_flaps_R_lo_mesh", 0.624, 0.742, -1.934, 0.022, 0.402, 0.030, 0.0090, 0, False),
    ]
    for lname, x0, x1, ym, cdy, zc, ch, th, st, cl in louver_specs:
        if abs(x0) > 0.5:
            mat_list = ["etk800_ev_carbon", "etk800_ev_gloss_black", "etk800_ev_satin_chrome", "etk800_ev_aluminum_dark"]
            bm_s = bmesh.new()
            y_fn = lambda x, base_y=(-1.970 if zc > 0.42 else -1.956): base_y + 0.044 * ((abs(x) - 0.624) / 0.118)
            front_aero._add_curved_louver_blade(bm_s, x0, x1, y_fn, zc, chord_h=ch, thick_t=th, tilt_rad=0.0, mat_blade=0, mat_accent=1, nx=8)
            xm = 0.5 * (x0 + x1)
            ym_pivot = y_fn(xm)
            base3d.bm_add_box(bm_s, xm, ym_pivot + 0.005, zc, 0.011, 0.010, 0.028, mat_idx=3)
            lobj = front_aero.finalize_mesh_obj(lname, bm_s, mat_list, mats, sharp_deg=34.0)
            lpiv = recenter_obj_to_pivot(lobj, (xm, ym_pivot, zc))
        else:
            lobj, lpiv = build_front_louver_prop(lname, x0, x1, ym, cdy, zc, ch, th, mats, side_trunnion_dir=st, center_link=cl)
        export_objs.append(lobj)
        pivots[lname] = lpiv

    base3d.export_objects_collada_141(export_objs, OUT_DAE)

    fin_L_obj = [o for o in export_objs if o.name == "etk800_ev_wing_fin_L_mesh"][0]
    fin_R_obj = [o for o in export_objs if o.name == "etk800_ev_wing_fin_R_mesh"][0]
    fin_h = max(v.co.z for v in fin_L_obj.data.vertices)

    # BVHTree check in stowed pose vs etk800_body_sedan and etk800_ev_trunk_aero_mesh
    van_body = base3d.load_vanilla_meshes(["etk800_body_sedan"])
    bm_body = bmesh.new()
    bpts, bbm = van_body["etk800_body_sedan"]
    bvl = [bm_body.verts.new(p) for p in bpts]
    bm_body.verts.ensure_lookup_table()
    for tris in bbm.values():
        for i0, i1, i2 in tris:
            if (bpts[i0][1] + bpts[i1][1] + bpts[i2][1]) / 3.0 > 1.45:
                try:
                    bm_body.faces.new((bvl[i0], bvl[i1], bvl[i2]))
                except ValueError:
                    pass
    body_tree = BVHTree.FromBMesh(bm_body)
    bm_body.free()

    deps = bpy.context.evaluated_depsgraph_get()
    eo_trunk = trunk_obj.evaluated_get(deps)
    me_trunk = eo_trunk.to_mesh()
    bm_tr = bmesh.new()
    bm_tr.from_mesh(me_trunk)
    trunk_tree = BVHTree.FromBMesh(bm_tr)
    bm_tr.free()
    eo_trunk.to_mesh_clear()

    bvh_hits = {}
    total_ov = 0
    from mathutils import Matrix

    def make_bvh(obj_ref, xform_mat):
        eo = obj_ref.evaluated_get(deps)
        me = eo.to_mesh()
        me.transform(xform_mat)
        bm_c = bmesh.new()
        bm_c.from_mesh(me)
        tree = BVHTree.FromBMesh(bm_c)
        bm_c.free()
        eo.to_mesh_clear()
        return tree

    theta0_rad = math.radians(bar_dims[3])
    arm_len = rear_aero.REAR_ARM_LEN
    fin_l_rest = Vector(fin_L_obj["rest_pivot"])
    fin_r_rest = Vector(fin_R_obj["rest_pivot"])
    arm_l_piv = Vector(pivots["etk800_ev_wing_arm_L_mesh"])
    arm_r_piv = Vector(pivots["etk800_ev_wing_arm_R_mesh"])
    strut_l_piv = Vector(pivots["etk800_ev_wing_strut_L_mesh"])
    strut_r_piv = Vector(pivots["etk800_ev_wing_strut_R_mesh"])

    def compute_pose_xforms(arm_deg, spread_frac, center_frac, fin_fold_deg, pitch_deg):
        alpha = theta0_rad + math.radians(arm_deg)
        dy_r = arm_len * (math.cos(theta0_rad) - math.cos(alpha))
        dz_r = arm_len * (math.sin(alpha) - math.sin(theta0_rad))
        sp_m = spread_frac * rear_aero.SPREAD_M
        c_dz = -(1.0 - center_frac) * rear_aero.CENTER_STOW_DROP
        p_rad = math.radians(pitch_deg)
        r_pitch = Matrix.Rotation(p_rad, 4, "X")
        r_arm = Matrix.Rotation(-math.radians(arm_deg), 4, "X")
        cp, sp = math.cos(p_rad), math.sin(p_rad)

        dy_c = -c_dz * sp
        dz_c = c_dz * cp

        xf = {
            "wing_C": Matrix.Translation(REAR_WING_PIVOT + Vector((0.0, dy_r + dy_c, dz_r + dz_c))) @ r_pitch,
            "wing_L": Matrix.Translation(REAR_WING_PIVOT + Vector((-sp_m, dy_r, dz_r))) @ r_pitch,
            "wing_R": Matrix.Translation(REAR_WING_PIVOT + Vector((sp_m, dy_r, dz_r))) @ r_pitch,
            "carriage": Matrix.Translation(REAR_WING_PIVOT + Vector((0.0, dy_r, dz_r))) @ r_pitch,
            "head": Matrix.Translation(REAR_WING_PIVOT + Vector((0.0, dy_r, dz_r))),
            "arm_L": Matrix.Translation(arm_l_piv) @ r_arm,
            "arm_R": Matrix.Translation(arm_r_piv) @ r_arm,
            "strut_L": Matrix.Translation(strut_l_piv) @ r_arm,
            "strut_R": Matrix.Translation(strut_r_piv) @ r_arm,
        }
        for key, rest_p, sx in [("fin_L", fin_l_rest, -1.0), ("fin_R", fin_r_rest, +1.0)]:
            if fin_fold_deg >= 269.5 and abs(pitch_deg) > 0.5:
                vy = rest_p.y - REAR_WING_PIVOT.y
                vz = rest_p.z - REAR_WING_PIVOT.z
                py_rot = REAR_WING_PIVOT.y + (vy * cp - vz * sp)
                pz_rot = REAR_WING_PIVOT.z + (vy * sp + vz * cp)
                xf[key] = (
                    Matrix.Translation(Vector((rest_p.x + sx * sp_m, py_rot + dy_r, pz_rot + dz_r)))
                    @ r_pitch
                    @ Matrix.Rotation(math.radians(sx * fin_fold_deg), 4, "Y")
                )
            elif fin_fold_deg > 0.5:
                xf[key] = (
                    Matrix.Translation(rest_p + Vector((sx * sp_m, dy_r, dz_r)))
                    @ Matrix.Rotation(math.radians(sx * fin_fold_deg), 4, "Y")
                )
            else:
                vy = rest_p.y - REAR_WING_PIVOT.y
                vz = rest_p.z - REAR_WING_PIVOT.z
                py_rot = REAR_WING_PIVOT.y + (vy * cp - vz * sp)
                pz_rot = REAR_WING_PIVOT.z + (vy * sp + vz * cp)
                xf[key] = (
                    Matrix.Translation(Vector((rest_p.x + sx * sp_m, py_rot + dy_r, pz_rot + dz_r)))
                    @ r_pitch
                )
        return xf

    pose_objs = {
        "wing_C": wing_C,
        "wing_L": wing_L,
        "wing_R": wing_R,
        "carriage": carriage,
        "head": head,
        "arm_L": arm_objs["etk800_ev_wing_arm_L_mesh"],
        "arm_R": arm_objs["etk800_ev_wing_arm_R_mesh"],
        "strut_L": arm_objs["etk800_ev_wing_strut_L_mesh"],
        "strut_R": arm_objs["etk800_ev_wing_strut_R_mesh"],
        "fin_L": fin_L_obj,
        "fin_R": fin_R_obj,
    }
    self_pairs = [
        ("wing_C", "wing_L"),
        ("wing_C", "wing_R"),
        ("wing_L", "wing_R"),
        ("carriage", "wing_C"),
        ("carriage", "wing_L"),
        ("carriage", "wing_R"),
        ("fin_L", "wing_L"),
        ("fin_R", "wing_R"),
        ("fin_L", "carriage"),
        ("fin_R", "carriage"),
        ("head", "wing_C"),
        ("head", "wing_L"),
        ("head", "wing_R"),
        ("head", "carriage"),
        ("head", "fin_L"),
        ("head", "fin_R"),
        ("head", "arm_L"),
        ("head", "arm_R"),
        ("head", "strut_L"),
        ("head", "strut_R"),
        ("arm_L", "wing_C"), ("arm_L", "wing_L"), ("arm_L", "carriage"), ("arm_L", "fin_L"),
        ("arm_R", "wing_C"), ("arm_R", "wing_R"), ("arm_R", "carriage"), ("arm_R", "fin_R"),
        ("strut_L", "wing_C"), ("strut_L", "wing_L"), ("strut_L", "carriage"), ("strut_L", "fin_L"),
        ("strut_R", "wing_C"), ("strut_R", "wing_R"), ("strut_R", "carriage"), ("strut_R", "fin_R"),
    ]
    poses = [
        ("stowed", 0.0, 0.0, 0.0, 270.0, 0.0, True, True),
        ("stage1_cruise", 66.0, 0.0, 0.0, 270.0, 0.0, False, True),
        ("stage1_airbrake_46deg", 66.0, 0.0, 0.0, 270.0, 46.0, False, True),
        ("stage2_widen", 78.0, 1.0, 1.0, 270.0, 0.0, False, True),
        ("fin_225", 78.0, 1.0, 1.0, 225.0, 0.0, False, True),
        ("fin_180", 78.0, 1.0, 1.0, 180.0, 0.0, False, True),
        ("fin_135", 78.0, 1.0, 1.0, 135.0, 0.0, False, True),
        ("fin_090", 78.0, 1.0, 1.0, 90.0, 0.0, False, True),
        ("fin_045", 78.0, 1.0, 1.0, 45.0, 0.0, False, True),
        ("fin_000", 78.0, 1.0, 1.0, 0.0, 0.0, False, True),
        ("stage2_airbrake_46deg", 78.0, 1.0, 1.0, 0.0, 46.0, False, True),
        ("stage3_22deg", 86.0, 1.0, 1.0, 0.0, 22.0, False, True),
        ("stage3_airbrake_46deg", 88.0, 1.0, 1.0, 0.0, 46.0, False, True),
    ]

    for pose_name, arm_d, sp_f, c_f, fin_d, pitch_d, chk_body, chk_trunk in poses:
        xfs = compute_pose_xforms(arm_d, sp_f, c_f, fin_d, pitch_d)
        trees = {k: make_bvh(pose_objs[k], xfs[k]) for k in pose_objs}
        if chk_body or chk_trunk:
            for k in ("wing_C", "wing_L", "wing_R", "fin_L", "fin_R", "carriage", "head"):
                ov_b = trees[k].overlap(body_tree) if chk_body else []
                ov_t = trees[k].overlap(trunk_tree) if chk_trunk else []
                if ov_b or ov_t:
                    bvh_hits[f"{pose_name}:{k}_vs_body_trunk"] = {"body": len(ov_b), "trunk": len(ov_t)}
                    total_ov += len(ov_b) + len(ov_t)
        for a, b in self_pairs:
            ov_ab = trees[a].overlap(trees[b])
            if ov_ab:
                bvh_hits[f"{pose_name}:{a}_vs_{b}"] = len(ov_ab)
                total_ov += len(ov_ab)

    report_path = os.path.join(PROJECT_ROOT, "docs", "validation", "bvh_active_aero_report.json")
    os.makedirs(os.path.dirname(report_path), exist_ok=True)
    with open(report_path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(
            {
                "status": "PASSED" if total_ov == 0 else "FAILED",
                "meshCount": len(export_objs),
                "posesChecked": len(poses),
                "totalOverlaps": total_ov,
                "finHeightM": round(fin_h, 5),
                "overlaps": bvh_hits,
            },
            fh,
            indent=2,
        )
        fh.write("\n")

    root = ET.parse(OUT_DAE).getroot()
    ns = {"c": base3d.COLLADA_NS}
    geoms = [g.attrib.get("name", "") for g in root.findall(".//c:geometry", ns)]
    dae_mats = [m.attrib.get("name", "") for m in root.findall(".//c:material", ns)]
    print(f"ACTIVE_AERO_DAE_OK: objects={len(export_objs)} geoms={len(geoms)} finHeightM={fin_h:.4f} overlaps={total_ov} materials={dae_mats}")
    print(
        f"REAR_4BAR_DIMS: z_floor={bar_dims[0]:.5f} z_car={bar_dims[1]:.5f} "
        f"dz0={bar_dims[2]:.5f} theta0_deg={bar_dims[3]:.4f} dy0={bar_dims[4]:.5f} "
        f"y_front={bar_dims[5]:.5f} y_rear={bar_dims[6]:.5f}"
    )
    for nm in sorted(pivots.keys()):
        print(f"  PIVOT {nm}: {pivots[nm]}")
    if total_ov > 0:
        raise RuntimeError(f"Active Aero BVHTree check failed with {total_ov} overlaps: {bvh_hits}")


if __name__ == "__main__":
    main()
