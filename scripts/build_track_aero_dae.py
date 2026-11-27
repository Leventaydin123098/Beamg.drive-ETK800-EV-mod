"""Build 3D motorsport track aerodynamics & carbon S-Duct front bay for ETK 800 Kurzschluss 500.

Exports 6 watertight meshes into src/vehicles/etk800/etk800_ev_track_aero.dae (COLLADA 1.4.1),
saves assets/blender/track_aero_hq/etk800_ev_track_aero.blend, and renders 4 Cycles preview PNGs.

Run headless via Blender 5.2+:
  blender.exe --background --python-exit-code 1 --python scripts/build_track_aero_dae.py
"""

import json
import math
import os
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
OUT_DAE = os.path.join(SRC_ETK800, "etk800_ev_track_aero.dae")
BLEND_DIR = os.path.join(PROJECT_ROOT, "assets", "blender", "track_aero_hq")
OUT_BLEND = os.path.join(BLEND_DIR, "etk800_ev_track_aero.blend")
PREVIEW_DIR = os.path.join(PROJECT_ROOT, "docs", "validation", "previews")

TRACK_WING_FLAP_PIVOT = Vector((0.0, 2.265, 1.332))


def make_track_materials(tex_paths):
    """Create Cycles & COLLADA materials mapped in etk800_ev_parts.materials.json."""
    mats = front_aero.make_aero_materials(tex_paths)

    extra_specs = {
        "etk800_ev_hv_orange": ((0.950, 0.280, 0.020, 1.0), 0.05, 0.36, 0.0, 0.0),
        "etk800_ev_rain_light": ((0.550, 0.040, 0.040, 1.0), 0.15, 0.08, 1.0, 2.5),
    }
    for mname, (rgba, metallic, rough, cc, emit_s) in extra_specs.items():
        base3d.MATERIALS_SPEC[mname] = rgba
        mat = bpy.data.materials.new(mname)
        if mat.node_tree is None and hasattr(mat, "use_nodes"):
            mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = rough
        if "Coat Weight" in bsdf.inputs and cc > 0.0:
            bsdf.inputs["Coat Weight"].default_value = cc
            bsdf.inputs["Coat Roughness"].default_value = 0.05
        if emit_s > 0.0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (1.0, 0.06, 0.04, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emit_s
        mats[mname] = mat

    return mats


def add_lofted_grid_solid(bm, top_grid, bot_grid, mat_top=0, mat_bot=0, mat_side=0, mat_le=0, mat_te=1):
    """Create a closed watertight manifold solid from aligned top/bot (nx+1 x ny+1) vertex grids."""
    nx = len(top_grid) - 1
    ny = len(top_grid[0]) - 1
    for ix in range(nx):
        for iy in range(ny):
            bm.faces.new((
                top_grid[ix][iy], top_grid[ix + 1][iy],
                top_grid[ix + 1][iy + 1], top_grid[ix][iy + 1],
            )).material_index = mat_top
            bm.faces.new((
                bot_grid[ix][iy], bot_grid[ix][iy + 1],
                bot_grid[ix + 1][iy + 1], bot_grid[ix + 1][iy],
            )).material_index = mat_bot
    for ix in range(nx):
        bm.faces.new((
            top_grid[ix][0], bot_grid[ix][0],
            bot_grid[ix + 1][0], top_grid[ix + 1][0],
        )).material_index = mat_le
        bm.faces.new((
            top_grid[ix][ny], top_grid[ix + 1][ny],
            bot_grid[ix + 1][ny], bot_grid[ix][ny],
        )).material_index = mat_te
    for iy in range(ny):
        bm.faces.new((
            top_grid[0][iy], top_grid[0][iy + 1],
            bot_grid[0][iy + 1], bot_grid[0][iy],
        )).material_index = mat_side
        bm.faces.new((
            top_grid[nx][iy], bot_grid[nx][iy],
            bot_grid[nx][iy + 1], top_grid[nx][iy + 1],
        )).material_index = mat_side


def naca_camber_section(u, chord_len, max_camber=-0.022, thick=0.024, aoa_deg=8.0):
    """Return local (dy, dz_top, dz_bot) for an inverted cambered Track Cup downforce airfoil."""
    u_c = max(0.0, min(1.0, u))
    # Inverted camber line: suction belly curves downward in mid-chord, trailing edge kicks up
    zc = max_camber * math.sin(math.pi * (u_c ** 0.85))
    # Smooth airfoil thickness with non-zero LE/TE allowance so loft never degenerates
    ht_raw = 5.0 * thick * (
        0.2969 * math.sqrt(max(u_c, 1e-4))
        - 0.1260 * u_c
        - 0.3516 * (u_c ** 2)
        + 0.2843 * (u_c ** 3)
        - 0.1015 * (u_c ** 4)
    )
    ht = max(0.0020, ht_raw)
    if u_c < 0.02:
        ht = max(0.0020, ht)
    rad = math.radians(aoa_deg)
    cy = u_c * chord_len
    # Nose-down positive aoa_deg lifts trailing edge (+Z) and drops leading edge (-Z)
    y_rot = cy * math.cos(rad)
    z_off = cy * math.sin(rad)
    return y_rot, z_off + zc + ht, z_off + zc - ht


# ---------------------------------------------------------------------------
# 1. Static Swan-Neck Track Cup Rear Wing Base + Mainplane + Tall Endplates
# ---------------------------------------------------------------------------

def build_track_wing_base(sample_z, mats):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_aluminum_dark", # 2
        "etk800_ev_satin_chrome",  # 3
        "etk800_ev_rubber_seal",   # 4
        "etk800_ev_perf_red",      # 5
    ]
    bm = bmesh.new()

    def wing_span_coords(x, u):
        t = min(1.0, abs(x) / 0.870)
        y_le = 2.075 + 0.018 * (t ** 1.8)
        chord = 0.185 - 0.012 * (t ** 1.6)
        z_ref = 1.298 + 0.010 * (1.0 - t * t)
        dy, dzt, dzb = naca_camber_section(u, chord, max_camber=-0.020, thick=0.024, aoa_deg=6.5)
        return y_le + dy, z_ref + dzt, z_ref + dzb

    # A. Cambered Carbon Mainplane (X in [-0.870, +0.870], 26 span x 20 chord segments)
    nx_w, ny_w = 26, 20
    top_g, bot_g = [], []
    for ix in range(nx_w + 1):
        xw = -0.870 + (1.740 * ix / float(nx_w))
        rt, rb = [], []
        for iy in range(ny_w + 1):
            u = iy / float(ny_w)
            yw, zt, zb = wing_span_coords(xw, u)
            rt.append(bm.verts.new((xw, yw, zt)))
            rb.append(bm.verts.new((xw, yw, zb)))
        top_g.append(rt)
        bot_g.append(rb)
    add_lofted_grid_solid(bm, top_g, bot_g, mat_top=0, mat_bot=0, mat_side=1, mat_le=0, mat_te=1)

    # B. Contoured Trunk Mounting Plinths + Twin Swan-Neck CNC Billet Pylons (X = +-0.355)
    for sx in (-1.0, 1.0):
        px = sx * 0.355

        # B1. Rubber base seal + carbon plinth sampled directly onto vanilla trunk surface
        nx_p, ny_p = 4, 8
        p_bot, p_top = [], []
        s_bot, s_top = [], []
        for ix in range(nx_p + 1):
            tx = -1.0 + 2.0 * (ix / float(nx_p))
            xw = px + tx * 0.026
            xs = px + tx * 0.030
            rb, rt, rsb, rst = [], [], [], []
            for iy in range(ny_p + 1):
                ty = iy / float(ny_p)
                yw = 1.985 + 0.215 * ty
                zt0 = sample_z(xw, yw)
                z_crown = 0.018 * math.sin(ty * math.pi) ** 0.65
                rb.append(bm.verts.new((xw, yw, zt0 - 0.004)))
                rt.append(bm.verts.new((xw, yw, zt0 + 0.006 + z_crown)))
                zts = sample_z(xs, yw)
                rsb.append(bm.verts.new((xs, yw, zts - 0.005)))
                rst.append(bm.verts.new((xs, yw, zts + 0.004)))
            p_bot.append(rb)
            p_top.append(rt)
            s_bot.append(rsb)
            s_top.append(rst)
        add_lofted_grid_solid(bm, p_top, p_bot, mat_top=0, mat_bot=0, mat_side=1, mat_le=1, mat_te=1)
        add_lofted_grid_solid(bm, s_top, s_bot, mat_top=4, mat_bot=4, mat_side=4, mat_le=4, mat_te=4)

        for bx_off in (-0.019, 0.019):
            for by in (2.025, 2.155):
                bz = sample_z(px + bx_off, by) + 0.015
                rear_aero.add_hex_bolt(bm, (px + bx_off, by, bz), (0, 0, 1), r_head=0.0032, h_head=0.0024, mat_idx=3)

        # B2. Sculpted CNC Swan-Neck Pylon curving from plinth up & over mainplane top surface!
        z_base = sample_z(px, 2.09) + 0.010
        _, zt_attach, _ = wing_span_coords(px, 0.36)  # ~Y=2.14, upper skin of mainplane
        spine = [
            (2.090, z_base,         0.056, 0.013),
            (2.145, z_base + 0.095, 0.048, 0.011),
            (2.205, z_base + 0.215, 0.042, 0.010),
            (2.248, 1.335,          0.038, 0.010),
            (2.245, 1.384,          0.034, 0.010),
            (2.200, 1.388,          0.032, 0.010),
            (2.155, 1.355,          0.030, 0.011),
            (2.138, zt_attach - 0.004, 0.032, 0.013),
        ]
        rings = []
        for idx_s, (sy, sz, ch_y, hx) in enumerate(spine):
            # Build rounded airfoil-like pylon cross-section ring at each station
            y_f = sy - ch_y * 0.55
            y_b = sy + ch_y * 0.45
            pts_ring = [
                (px - hx * 0.55, y_f, sz),
                (px - hx,        sy - ch_y * 0.15, sz),
                (px - hx * 0.72, y_b, sz),
                (px + hx * 0.72, y_b, sz),
                (px + hx,        sy - ch_y * 0.15, sz),
                (px + hx * 0.55, y_f, sz),
            ]
            rings.append([bm.verts.new(p) for p in pts_ring])
        nr = len(rings[0])
        for is_idx in range(len(rings) - 1):
            r0, r1 = rings[is_idx], rings[is_idx + 1]
            for k in range(nr):
                kn = (k + 1) % nr
                bm.faces.new((r0[k], r0[kn], r1[kn], r1[k])).material_index = 2
        bm.faces.new(list(reversed(rings[0]))).material_index = 2
        bm.faces.new(rings[-1]).material_index = 2

        # Top mainplane CNC saddle block + twin satin-chrome clevis bolts
        base3d.bm_add_box(bm, px, 2.148, zt_attach + 0.008, 0.032, 0.068, 0.022, mat_idx=2)
        for by_bolt in (2.128, 2.168):
            rear_aero.add_hex_bolt(bm, (px + sx * 0.017, by_bolt, zt_attach + 0.009), (sx, 0, 0), r_head=0.0032, h_head=0.0025, mat_idx=3)

        # Rear DRS actuator barrel mounted inside upper swan-neck spine toward flap horn
        front_aero.add_hydraulic_cylinder(
            bm, (px, 2.212, 1.340), (px, 2.268, 1.335),
            r_barrel=0.0085, r_rod=0.0046, barrel_frac=0.56, mat_barrel=2, mat_collar=1, mat_rod=3,
        )

    # C. Tall Sculpted Track Cup Carbon Endplates (X_inner = +-0.867, X_outer = +-0.877)
    for sx in (-1.0, 1.0):
        xi = sx * 0.867
        xo = sx * 0.877
        x_lo, x_hi = min(xi, xo), max(xi, xo)
        nu_z, nv_y = 10, 12
        g_l, g_r = [], []
        for iz in range(nu_z + 1):
            uz = iz / float(nu_z)
            zv = 1.155 + 0.290 * uz
            # Multi-faceted motorsport outline: swept lower front + tapered upper rear
            yf_z = 2.020 + 0.095 * ((1.0 - uz) ** 1.6) + 0.035 * (uz ** 2)
            yb_z = 2.430 - 0.055 * (uz ** 1.8) - 0.020 * ((1.0 - uz) ** 2)
            rl, rr = [], []
            for iy in range(nv_y + 1):
                vy = iy / float(nv_y)
                yv = yf_z + (yb_z - yf_z) * vy
                rl.append(bm.verts.new((x_lo, yv, zv)))
                rr.append(bm.verts.new((x_hi, yv, zv)))
            g_l.append(rl)
            g_r.append(rr)
        add_lofted_grid_solid(bm, g_r, g_l, mat_top=0, mat_bot=0, mat_side=1, mat_le=0, mat_te=1)

        # Performance Red top edge accent stripe flush along exact upper endplate contour (Z=1.444..1.450)
        yf_top = 2.020 + 0.035  # yf_z at uz=1.0
        yb_top = 2.430 - 0.055  # yb_z at uz=1.0
        y_mid_top = 0.5 * (yf_top + yb_top)
        base3d.bm_add_box(bm, sx * 0.872, y_mid_top, 1.4475, 0.0102, (yb_top - yf_top) - 0.008, 0.0055, mat_idx=5)

        # Twin gloss-black vortex-relief louvers on lower rear endplate face
        for lz in (1.205, 1.240):
            base3d.bm_add_box(bm, sx * 0.872, 2.330, lz, 0.012, 0.075, 0.008, mat_idx=1)

    return front_aero.finalize_mesh_obj("etk800_ev_track_wing_base_mesh", bm, mat_list, mats, sharp_deg=34.0)


# ---------------------------------------------------------------------------
# 2. Articulated DRS + Airbrake Upper Wing Flap (Pivoted at (0, 2.265, 1.332))
# ---------------------------------------------------------------------------

def build_track_wing_flap(mats):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_aluminum_dark", # 2
        "etk800_ev_satin_chrome",  # 3
    ]
    bm = bmesh.new()

    # Built in neutral 0° flat horizontal DRS-open pose (11 mm inside endplates: X in [-0.856, +0.856])
    nx_f, ny_f = 24, 16
    top_g, bot_g = [], []
    for ix in range(nx_f + 1):
        xf = -0.856 + (1.712 * ix / float(nx_f))
        t = min(1.0, abs(xf) / 0.856)
        y_le = 2.235 + 0.008 * (t ** 1.8)
        chord = 0.160 - 0.008 * (t ** 1.6)
        z_ref = 1.334 + 0.006 * (1.0 - t * t)
        rt, rb = [], []
        for iy in range(ny_f + 1):
            u = iy / float(ny_f)
            dy, dzt, dzb = naca_camber_section(u, chord, max_camber=-0.012, thick=0.018, aoa_deg=2.0)
            rt.append(bm.verts.new((xf, y_le + dy, z_ref + dzt)))
            rb.append(bm.verts.new((xf, y_le + dy, z_ref + dzb)))
        top_g.append(rt)
        bot_g.append(rb)
    add_lofted_grid_solid(bm, top_g, bot_g, mat_top=0, mat_bot=0, mat_side=1, mat_le=0, mat_te=1)

    # Trailing-edge 12 mm carbon Gurney wickerbill
    gw_pts_x = [-0.848 + (1.696 * i / 16.0) for i in range(17)]
    base3d.bm_add_swept_ribbon(
        bm,
        lambda x: (1.339 + 0.005 * (1.0 - (x / 0.856) ** 2), 1.352 + 0.005 * (1.0 - (x / 0.856) ** 2)),
        gw_pts_x,
        lambda x, z: 2.388 + 0.004 * ((x / 0.856) ** 2),
        depth_y=0.007,
        mat_idx=1,
    )

    # Twin central DRS linkage horns & pivot brackets at X = +-0.355
    for sx in (-1.0, 1.0):
        px = sx * 0.355
        base3d.bm_add_box(bm, px, 2.275, 1.338, 0.018, 0.048, 0.022, mat_idx=2)
        rear_aero.add_hex_bolt(bm, (px + sx * 0.010, 2.265, 1.332), (sx, 0, 0), r_head=0.0034, h_head=0.0025, mat_idx=3)

    obj = front_aero.finalize_mesh_obj("etk800_ev_track_wing_flap_mesh", bm, mat_list, mats, sharp_deg=34.0)
    for v in obj.data.vertices:
        v.co -= TRACK_WING_FLAP_PIVOT
    obj.location = (0.0, 0.0, 0.0)
    return obj


# ---------------------------------------------------------------------------
# 3. Extended Track Carbon Splitter + 4 Billet Rods + Dual-Tier Canards
# ---------------------------------------------------------------------------

def _y_track_splitter_lead(ax):
    table = [
        (0.00, -2.535),
        (0.22, -2.515),
        (0.42, -2.460),
        (0.60, -2.390),
        (0.76, -2.310),
        (0.88, -2.230),
        (0.945, -2.170),
    ]
    return front_aero._interp_curve(ax, table)


def _y_track_splitter_trail(ax):
    table = [
        (0.00, -1.860),
        (0.50, -1.860),
        (0.72, -1.850),
        (0.86, -1.825),
        (0.945, -1.805),
    ]
    return front_aero._interp_curve(ax, table)


def _add_canard_winglet(bm, sx, bumper_bvh, z_base, y_front_c, y_rear_c, out_proj, rake_rise, winglet_h, mat_carbon=0, mat_edge=1):
    """Build a sculpted canard/diveplane raycasted 4 mm into etk800_bumper_F_sport with zero floating gap."""
    nu_y, nv_x = 10, 6
    top_g, bot_g = [], []
    # Build grid as (ny x nx) so u=Y (front->back), v=X (inner root -> outer tip)
    for iy in range(nu_y + 1):
        ty = iy / float(nu_y)
        yv = y_front_c + (y_rear_c - y_front_c) * ty
        zv = z_base + rake_rise * (ty ** 1.15)
        # Raycast bumper outer surface along X at (yv, zv)
        ax_bmp = front_aero._ray_bumper_ax_out(bumper_bvh, sx, yv, zv, fallback_ax=0.84)
        # Taper outward projection cleanly toward leading & trailing tips
        span_env = math.sin(math.pi * (0.12 + 0.78 * ty)) ** 0.72
        proj_cur = out_proj * span_env
        x_in = sx * max(0.55, ax_bmp - 0.0045)
        x_out = sx * (ax_bmp + proj_cur)

        rt, rb = [], []
        for ix in range(nv_x + 1):
            vx = ix / float(nv_x)
            xv = x_in + (x_out - x_in) * vx
            # Subtle upturned outer vortex winglet curve in outer 30%
            w_rise = winglet_h * (max(0.0, (vx - 0.68) / 0.32) ** 1.6)
            thick = 0.0065 * (1.0 - 0.25 * vx)
            zt = zv + w_rise + thick * 0.5
            zb = zv + w_rise - thick * 0.5
            rt.append(bm.verts.new((xv, yv, zt)))
            rb.append(bm.verts.new((xv, yv, zb)))
        top_g.append(rt)
        bot_g.append(rb)

    # Connect ensuring outward normals regardless of side sign
    g_a = top_g if sx > 0 else bot_g
    g_b = bot_g if sx > 0 else top_g
    add_lofted_grid_solid(bm, g_a, g_b, mat_top=mat_carbon, mat_bot=mat_carbon, mat_side=mat_edge, mat_le=mat_edge, mat_te=mat_edge)


def build_track_splitter(bumper_bvh, mats):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_aluminum_dark", # 2
        "etk800_ev_satin_chrome",  # 3
        "etk800_ev_perf_red",      # 4
    ]
    bm = bmesh.new()

    # A. Extended Carbon Splitter Blade (X in [-0.945, +0.945]) cleanly clearing below bumper chin lip
    nx_s, ny_s = 34, 10
    top_g, bot_g = [], []
    for ix in range(nx_s + 1):
        xs = -0.945 + (1.890 * ix / float(nx_s))
        ax = abs(xs)
        y_f = _y_track_splitter_lead(ax)
        y_b = _y_track_splitter_trail(ax)
        rt, rb = [], []
        for iy in range(ny_s + 1):
            ty = iy / float(ny_s)
            yv = y_f + (y_b - y_f) * ty
            # Underside kick-up diffuser ramp behind front outer corners (|X| in [0.56, 0.89])
            in_tunnel = max(0.0, 1.0 - abs(ax - 0.725) / 0.175)
            tunnel_kick = 0.028 * in_tunnel * (max(0.0, (ty - 0.48) / 0.52) ** 1.4)
            crown = 0.0015 * math.sin(math.pi * min(1.0, ty / 0.35)) * (1.0 - 0.45 * (ax / 0.945) ** 2)
            zb = 0.156 + tunnel_kick
            zt = 0.171 + tunnel_kick * 0.70 + (0.0015 * (1.0 - ty)) + crown
            rt.append(bm.verts.new((xs, yv, zt)))
            rb.append(bm.verts.new((xs, yv, zb)))
        top_g.append(rt)
        bot_g.append(rb)
    add_lofted_grid_solid(bm, top_g, bot_g, mat_top=0, mat_bot=1, mat_side=4, mat_le=1, mat_te=1)

    # Gloss-black sacrificial front under-skid plate & center aero strakes
    base3d.bm_add_box(bm, 0.0, -2.26, 0.1535, 0.76, 0.48, 0.004, mat_idx=1)
    for sx_strake in (-0.54, -0.30, 0.30, 0.54):
        base3d.bm_add_box(bm, sx_strake, -2.02, 0.162, 0.012, 0.30, 0.014, mat_idx=1)

    # B. 4 Exposed CNC Billet Turnbuckle Support Rods (X = +-0.265, +-0.555)
    rod_specs = [
        (0.265, -2.445, 0.171, -2.185, 0.305),
        (0.555, -2.365, 0.171, -2.125, 0.295),
    ]
    for sx in (-1.0, 1.0):
        for rx, y0, z0, y1, z1 in rod_specs:
            xw = sx * rx
            front_aero.add_hydraulic_cylinder(
                bm, (xw, y0, z0), (xw, y1, z1),
                r_barrel=0.0054, r_rod=0.0036, barrel_frac=0.50,
                mat_barrel=2, mat_collar=1, mat_rod=3,
            )
            base3d.bm_add_box(bm, xw, y0, z0 + 0.004, 0.016, 0.020, 0.010, mat_idx=2)
            base3d.bm_add_box(bm, xw, y1, z1, 0.018, 0.022, 0.014, mat_idx=2)

    # C. Vertical Carbon Splitter Endplates (X = +-0.945, Y = -2.175..-1.795, Z = 0.156..0.372)
    for sx in (-1.0, 1.0):
        xi = sx * 0.940
        xo = sx * 0.950
        x_lo, x_hi = min(xi, xo), max(xi, xo)
        nu_z, nv_y = 6, 8
        gl, gr = [], []
        for iz in range(nu_z + 1):
            uz = iz / float(nu_z)
            zv = 0.156 + 0.216 * uz
            yf_z = -2.175 + 0.155 * (uz ** 1.15)
            yb_z = -1.795 - 0.020 * uz
            rl, rr = [], []
            for iy in range(nv_y + 1):
                vy = iy / float(nv_y)
                yv = yf_z + (yb_z - yf_z) * vy
                rl.append(bm.verts.new((x_lo, yv, zv)))
                rr.append(bm.verts.new((x_hi, yv, zv)))
            gl.append(rl)
            gr.append(rr)
        add_lofted_grid_solid(bm, gr, gl, mat_top=0, mat_bot=0, mat_side=1, mat_le=0, mat_te=1)
        # Flush red top accent stripe matching exact upper endplate span (-2.020..-1.815)
        base3d.bm_add_box(bm, sx * 0.945, -1.9175, 0.3745, 0.0102, 0.200, 0.005, mat_idx=4)

    # D. Dual-Tier Sculpted Carbon Canards / Diveplanes on BOTH L & R Bumper Cheeks
    for sx in (-1.0, 1.0):
        # Lower Canard: Z ~ 0.285..0.345, Y = -2.14..-1.84, +58 mm outward projection
        _add_canard_winglet(
            bm, sx, bumper_bvh,
            z_base=0.285, y_front_c=-2.14, y_rear_c=-1.84,
            out_proj=0.058, rake_rise=0.058, winglet_h=0.022,
            mat_carbon=0, mat_edge=1,
        )
        # Upper Canard: Z ~ 0.405..0.460, Y = -2.08..-1.83, +52 mm outward projection
        _add_canard_winglet(
            bm, sx, bumper_bvh,
            z_base=0.405, y_front_c=-2.08, y_rear_c=-1.83,
            out_proj=0.052, rake_rise=0.054, winglet_h=0.020,
            mat_carbon=0, mat_edge=1,
        )

    uv0 = bm.loops.layers.uv.get("UVChannel_1") or bm.loops.layers.uv.new("UVChannel_1")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    for f in bm.faces:
        if f.material_index == 0 and abs(f.normal.z) >= 0.45:
            for lp in f.loops:
                co = lp.vert.co
                lp[uv0].uv = ((co.x + 1.2) * 5.0, (co.y + 2.8) * 5.0)

    return front_aero.finalize_mesh_obj("etk800_ev_track_splitter_mesh", bm, mat_list, mats, sharp_deg=34.0)


# ---------------------------------------------------------------------------
# 4 & 5. 5-Channel Ground-Effect Venturi Diffuser + Central Race Rain LED Light
# ---------------------------------------------------------------------------

def _build_track_diffuser(name, is_wide, mats):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_matte_plastic", # 2
        "etk800_ev_aluminum_dark", # 3
        "etk800_ev_perf_red",      # 4
        "etk800_ev_rain_light",    # 5
    ]
    bm = bmesh.new()

    half_w = 0.680 if is_wide else 0.615
    strakes_x = (
        [-0.635, -0.415, -0.155, 0.155, 0.415, 0.635]
        if is_wide
        else [-0.575, -0.370, -0.145, 0.145, 0.370, 0.575]
    )

    def y_outer_line(x):
        return (2.352 if is_wide else 2.360) - 0.22 * (x * x)

    # 1. Zero-gap upper valance + exhaust-delete corner pods sealing against vanilla bumper
    if is_wide:
        def y_pod_line(x):
            return 2.352 - 0.31 * (x * x) - 0.004

        for side in (-1.0, 1.0):
            pxs = sorted([side * u for u in [0.505, 0.545, 0.585, 0.625, 0.662, 0.695]])
            base3d.bm_add_swept_ribbon(
                bm,
                lambda x: (0.255, 0.490 - 0.012 * ((abs(x) - 0.600) / 0.095) ** 2),
                pxs,
                lambda x, z: y_pod_line(x),
                depth_y=-0.095,
                mat_idx=0,
            )
            for z_louver in (0.352, 0.412):
                base3d.bm_add_swept_ribbon(
                    bm,
                    lambda x, zl=z_louver: (zl - 0.007, zl + 0.007),
                    sorted([side * u for u in [0.545, 0.610, 0.672]]),
                    lambda x, z: y_pod_line(x) + 0.005,
                    depth_y=-0.016,
                    mat_idx=1,
                )

        xs_val = [-0.515 + i * (1.030 / 28.0) for i in range(29)]
        base3d.bm_add_swept_ribbon(bm, lambda x: (0.275, 0.365), xs_val, lambda x, z: y_outer_line(x) - 0.004, depth_y=-0.070, mat_idx=0)
        base3d.bm_add_swept_ribbon(bm, lambda x: (0.353, 0.371), xs_val, lambda x, z: y_outer_line(x) - 0.002, depth_y=-0.075, mat_idx=1)
    else:
        xs_std = [-0.710 + (1.420 * i / 32.0) for i in range(33)]
        base3d.bm_add_swept_ribbon(
            bm,
            lambda x: (0.275, 0.466 if abs(x) < 0.56 else 0.466 - 0.022 * ((abs(x) - 0.56) / 0.155) ** 1.5),
            xs_std,
            lambda x, z: y_outer_line(x) - 0.004,
            depth_y=-0.068,
            mat_idx=0,
        )
        base3d.bm_add_swept_ribbon(
            bm,
            lambda x: (0.448, 0.464 if abs(x) < 0.58 else 0.452),
            xs_std,
            lambda x, z: y_outer_line(x) + 0.001,
            depth_y=-0.020,
            mat_idx=1,
        )

    # 2. Deep 5-Channel Ground-Effect Venturi Ceiling (Y = 1.92..2.418, exiting cleanly behind bumper lip)
    nx_u, ny_u = 30, 8
    xs_u = [-half_w + (2.0 * half_w * i / float(nx_u)) for i in range(nx_u + 1)]
    top_u, bot_u = [], []
    for x in xs_u:
        rt, rb = [], []
        y_back_x = 2.418 - 0.21 * (x * x)
        for iy in range(ny_u + 1):
            ty = iy / float(ny_u)
            y_pos = 1.920 + (y_back_x - 1.920) * ty
            z_bot = 0.232 + 0.058 * (ty ** 1.40)
            z_top = z_bot + 0.018
            rt.append(bm.verts.new((x, y_pos, z_top)))
            rb.append(bm.verts.new((x, y_pos, z_bot)))
        top_u.append(rt)
        bot_u.append(rb)
    add_lofted_grid_solid(bm, top_u, bot_u, mat_top=2, mat_bot=0, mat_side=0, mat_le=2, mat_te=1)

    # Rear carbon sealing apron joining tunnel exit (Z=0.290) smoothly up behind bumper lower lip (Z=0.338)
    base3d.bm_add_swept_ribbon(
        bm,
        lambda x: (0.285, 0.338),
        [-half_w + (2.0 * half_w * i / 28.0) for i in range(29)],
        lambda x, z: 2.416 - 0.21 * (x * x),
        depth_y=-0.036,
        mat_idx=0,
    )

    # Outer side closing spats
    for sx in (-1.0, 1.0):
        x0, x1 = sorted([sx * (half_w - 0.20), sx * half_w])
        sxs = [x0 + (x1 - x0) * (i / 6.0) for i in range(7)]
        base3d.bm_add_swept_ribbon(bm, lambda x: (0.220, 0.238), sxs, lambda x, z: 2.345 - 0.24 * (x * x), depth_y=-0.34, mat_idx=0)

    # 3. 6 Full-Depth Carbon Venturi Strakes creating 5 Ground-Effect Channels (Z_bot = 0.198)
    for fx in strakes_x:
        yb_back = 2.432 - 0.20 * (fx * fx)
        # Loft strake wall following rising ceiling while keeping sharp 198 mm ground-effect floor line
        nu_f = 6
        l_grid, r_grid = [], []
        for iz in range(2):
            rl, rr = [], []
            for iy in range(nu_f + 1):
                ty = iy / float(nu_f)
                yv = 1.940 + (yb_back - 1.940) * ty
                z_roof = 0.238 + 0.062 * (ty ** 1.40)
                zv = 0.198 if iz == 0 else z_roof
                rl.append(bm.verts.new((fx - 0.0085, yv, zv)))
                rr.append(bm.verts.new((fx + 0.0085, yv, zv)))
            l_grid.append(rl)
            r_grid.append(rr)
        add_lofted_grid_solid(bm, r_grid, l_grid, mat_top=0, mat_bot=0, mat_side=0, mat_le=0, mat_te=1)
        # Gloss-black lower wear skid runner along strake bottom
        base3d.bm_add_box(bm, fx, 0.5 * (1.96 + yb_back), 0.196, 0.011, (yb_back - 1.96), 0.006, mat_idx=1)

    # 4. Central Motorsport Rain / Brake / Pit-Limiter LED Light Housing (proud rear bezel Y=2.408..2.435, Z=0.256..0.332)
    base3d.bm_add_box(bm, 0.0, 2.412, 0.294, 0.062, 0.036, 0.078, mat_idx=3)
    base3d.bm_add_box(bm, 0.0, 2.429, 0.294, 0.050, 0.008, 0.066, mat_idx=1)
    # Recessed planar LED lens matrix facing cleanly +Y (rearward)
    base3d.bm_add_box(bm, 0.0, 2.434, 0.294, 0.040, 0.005, 0.054, mat_idx=5)

    return front_aero.finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)


# ---------------------------------------------------------------------------
# 6. Frunk-Delete Carbon Fiber S-Duct Thermal Extraction Bay & HV PDU
# ---------------------------------------------------------------------------

def build_track_sduct_frontbay(mats):
    """Build Carbon S-Duct plenum, side closeouts & shielded HV PDU inside strict frontbay envelope."""
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_aluminum_dark", # 2
        "etk800_ev_satin_chrome",  # 3
        "etk800_ev_rubber_seal",   # 4
        "etk800_ev_hv_orange",     # 5
        "etk800_ev_perf_red",      # 6
    ]
    bm = bmesh.new()

    # Envelope: |X| <= 0.414, Y in [-1.762, -0.995], Z in [0.470, 0.808]
    # A. Swept Carbon Fiber S-Duct Thermal Extraction Plenum (X in [-0.34, +0.34], Y = -1.762..-1.190)
    # 1. Lower floor chute sweeping upward from behind radiator (Y=-1.762, Z=0.480) to rear throat (Z=0.700)
    nx_d, ny_d = 14, 12
    f_top, f_bot = [], []
    for ix in range(nx_d + 1):
        xd = -0.34 + (0.68 * ix / float(nx_d))
        rt, rb = [], []
        for iy in range(ny_d + 1):
            ty = iy / float(ny_d)
            yd = -1.762 + 0.572 * ty
            # S-curve upward scoop profile
            s_curve = ty * ty * (3.0 - 2.0 * ty)
            zc = 0.480 + 0.220 * s_curve
            rt.append(bm.verts.new((xd, yd, zc + 0.008)))
            rb.append(bm.verts.new((xd, yd, zc - 0.008)))
        f_top.append(rt)
        f_bot.append(rb)
    add_lofted_grid_solid(bm, f_top, f_bot, mat_top=0, mat_bot=2, mat_side=0, mat_le=1, mat_te=0)

    # 2. Upper shroud curving from inlet arch (Y=-1.762, Z=0.662) back to extraction mouth (Y=-1.360, Z=0.792)
    u_top, u_bot = [], []
    for ix in range(nx_d + 1):
        xd = -0.34 + (0.68 * ix / float(nx_d))
        rt, rb = [], []
        for iy in range(ny_d + 1):
            ty = iy / float(ny_d)
            yd = -1.762 + 0.402 * ty
            s_curve = ty * ty * (3.0 - 2.0 * ty)
            zc = 0.662 + 0.130 * s_curve
            rt.append(bm.verts.new((xd, yd, zc + 0.008)))
            rb.append(bm.verts.new((xd, yd, zc - 0.008)))
        u_top.append(rt)
        u_bot.append(rb)
    add_lofted_grid_solid(bm, u_top, u_bot, mat_top=0, mat_bot=1, mat_side=0, mat_le=1, mat_te=1)

    # 3. Left & Right Duct Side Walls + 3 Internal Flow Vanes (X = -0.17, 0.0, +0.17)
    for vx in (-0.340, -0.170, 0.000, 0.170, 0.340):
        is_wall = abs(vx) > 0.30
        half_t = 0.008 if is_wall else 0.0045
        wl, wr = [], []
        for iz in range(2):
            rl, rr = [], []
            for iy in range(ny_d + 1):
                ty = iy / float(ny_d)
                yd = -1.758 + 0.568 * ty
                s_curve = ty * ty * (3.0 - 2.0 * ty)
                z_lo = 0.480 + 0.220 * s_curve
                if yd <= -1.360:
                    ty_u = (yd + 1.762) / 0.402
                    su = ty_u * ty_u * (3.0 - 2.0 * ty_u)
                    z_hi = 0.662 + 0.130 * su
                else:
                    z_hi = 0.792 + 0.008 * ((yd + 1.360) / 0.170)
                zv = z_lo if iz == 0 else z_hi
                rl.append(bm.verts.new((vx - half_t, yd, zv)))
                rr.append(bm.verts.new((vx + half_t, yd, zv)))
            wl.append(rl)
            wr.append(rr)
        add_lofted_grid_solid(bm, wr, wl, mat_top=0, mat_bot=0, mat_side=0, mat_le=1, mat_te=1)

    # 4. Top Extraction Outlet Collar, Rear Extraction Ramp & Rubber Hood Perimeter Seal (Y = -1.36..-1.18)
    base3d.bm_add_box(bm, 0.0, -1.185, 0.748, 0.688, 0.018, 0.106, mat_idx=0)
    # Recessed angled gloss-black extractor grille vanes across outlet mouth
    for gy in (-1.345, -1.310, -1.275, -1.240, -1.205):
        base3d.bm_add_box(bm, 0.0, gy, 0.790, 0.668, 0.010, 0.020, mat_idx=1)
    # Rubber hood perimeter seal surrounding S-Duct extraction outlet (Z <= 0.806)
    base3d.bm_add_box(bm, 0.0, -1.368, 0.798, 0.710, 0.022, 0.016, mat_idx=4)
    base3d.bm_add_box(bm, 0.0, -1.178, 0.798, 0.710, 0.022, 0.016, mat_idx=4)
    for sx in (-1.0, 1.0):
        base3d.bm_add_box(bm, sx * 0.348, -1.273, 0.798, 0.022, 0.210, 0.016, mat_idx=4)

    # B. Carbon Side Closeout Shrouds (|X| in [0.350, 0.414], Z = 0.728..0.760) + Side Cheek Seals + Fasteners
    for sx in (-1.0, 1.0):
        xc = sx * 0.382
        base3d.bm_add_prism_x(bm, xc - 0.032, xc + 0.032, -1.750, -1.150, 0.728, 0.742, 0.746, 0.760, mat_idx=0)
        # Vertical inner cheek seal bridging sloped S-duct walls down to side shroud inner rail
        base3d.bm_add_prism_x(bm, sx * 0.348 - 0.008, sx * 0.348 + 0.008, -1.755, -1.170, 0.486, 0.742, 0.690, 0.760, mat_idx=0)
        for fy in (-1.68, -1.46, -1.22):
            fz = 0.742 + 0.018 * ((fy + 1.750) / 0.600) + 0.002
            rear_aero.add_hex_bolt(bm, (xc, fy, fz), (0, 0, 1), r_head=0.0036, h_head=0.0024, mat_idx=3)

    # C. Motorsport Carbon-Shielded HV PDU & Dual-SiC Harness (Y = -1.14..-0.995, Z = 0.48..0.63)
    base3d.bm_add_box(bm, 0.0, -1.06, 0.525, 0.56, 0.145, 0.090, mat_idx=2)
    base3d.bm_add_box(bm, 0.0, -1.06, 0.580, 0.52, 0.130, 0.018, mat_idx=0)
    # Performance Red HV emergency disconnect pull loop + carbon rear firewall bridge
    base3d.bm_add_box(bm, 0.0, -1.10, 0.602, 0.12, 0.026, 0.018, mat_idx=6)
    base3d.bm_add_box(bm, 0.0, -1.06, 0.758, 0.82, 0.13, 0.014, mat_idx=0)
    base3d.bm_add_box(bm, 0.0, -1.06, 0.768, 0.36, 0.020, 0.008, mat_idx=6)

    # Braided orange HV bus leads routing down toward front e-axle & rear floor tunnel (Z >= 0.473, Y <= -0.995)
    for sx in (-0.085, 0.085):
        base3d.bm_add_tube(bm, [(sx, -1.12, 0.50), (sx, -1.148, 0.488), (sx, -1.162, 0.484)], 0.011, 10, mat_idx=5)
    for sx in (-0.045, 0.045):
        base3d.bm_add_tube(bm, [(sx, -1.005, 0.495), (sx, -0.998, 0.484)], 0.011, 10, mat_idx=5)

    return front_aero.finalize_mesh_obj("etk800_ev_track_sduct_mesh", bm, mat_list, mats, sharp_deg=34.0)


def main():
    os.makedirs(BLEND_DIR, exist_ok=True)
    os.makedirs(PREVIEW_DIR, exist_ok=True)

    base3d.clear_scene()
    tex_paths = front_aero.ensure_carbon_pbr_textures()
    mats = make_track_materials(tex_paths)

    van_uv = base3d.load_vanilla_meshes_with_uvs(["etk800_trunk_sedan"])
    trunk_pts, trunk_by_mat_uvs = van_uv["etk800_trunk_sedan"]
    _ot, _it, sample_z, _sample_inner_z, _sample_uvs = rear_aero.make_trunk_surface_and_uv_samplers(
        trunk_pts, trunk_by_mat_uvs
    )

    van_refs = base3d.load_vanilla_meshes([
        "etk800_trunk_sedan",
        "etk800_bumper_F_sport",
        "etk800_bumper_R_sport",
    ])
    bumper_bvh = front_aero.build_bumper_bvh(van_refs)

    wing_base = build_track_wing_base(sample_z, mats)
    wing_flap = build_track_wing_flap(mats)
    splitter = build_track_splitter(bumper_bvh, mats)
    diff_wide = _build_track_diffuser("etk800_ev_track_diffuser_wide_mesh", True, mats)
    diff_std = _build_track_diffuser("etk800_ev_track_diffuser_std_mesh", False, mats)
    sduct_bay = build_track_sduct_frontbay(mats)

    export_objs = [wing_base, wing_flap, splitter, diff_wide, diff_std, sduct_bay]
    for o in export_objs:
        o.location = (0.0, 0.0, 0.0)

    base3d.export_objects_collada_141(export_objs, OUT_DAE)

    # World-space BVHTree zero-clip gate for S-Duct vs vanilla frontbay + EV drivetrain, and splitter normal/UV check
    deps = bpy.context.evaluated_depsgraph_get()
    eo_sd = sduct_bay.evaluated_get(deps)
    me_sd = eo_sd.to_mesh()
    bm_sd = bmesh.new()
    bm_sd.from_mesh(me_sd)
    sduct_tree = BVHTree.FromBMesh(bm_sd)
    bm_sd.free()
    eo_sd.to_mesh_clear()

    van_bay_names = [
        "etk800_radiator",
        "etk800_radsupport",
        "etk800_body",
        "etk800_body_sedan",
        "etk800_hood",
        "etk800_hood_sport",
        "etk800_hood_race",
        "etk800_strutbrace_F",
        "etk800_strutbrace_F_extra",
        "etk800_subframe_F",
        "etk800_subframe_F_wide",
        "etk800_steeringbox",
    ]
    van_bay_refs = base3d.load_vanilla_meshes(van_bay_names)

    ref_trees = {}
    for rname, (rpts, rbm) in van_bay_refs.items():
        bm_r = bmesh.new()
        rv = [bm_r.verts.new(p) for p in rpts]
        bm_r.verts.ensure_lookup_table()
        is_body = rname in ("etk800_body", "etk800_body_sedan")
        for tris in rbm.values():
            for i0, i1, i2 in tris:
                if is_body and (rpts[i0][1] + rpts[i1][1] + rpts[i2][1]) / 3.0 >= -0.75:
                    continue
                try:
                    bm_r.faces.new((rv[i0], rv[i1], rv[i2]))
                except ValueError:
                    pass
        ref_trees[rname] = BVHTree.FromBMesh(bm_r)
        bm_r.free()

    dt_dae = os.path.join(SRC_ETK800, "etk800_ev_drivetrain.dae")
    dt_names = [
        "etk800_ev_eaxle_F_single_mesh",
        "etk800_ev_eaxle_F_dual_mesh",
        "etk800_ev_motor_F_100_mesh",
        "etk800_ev_motor_F_250_mesh",
        "etk800_ev_motor_F_dual_200_mesh",
        "etk800_ev_motor_F_dual_500_mesh",
        "etk800_ev_battery_40_mesh",
        "etk800_ev_battery_65_mesh",
        "etk800_ev_battery_85_mesh",
        "etk800_ev_battery_105_mesh",
    ]
    dt_refs = front_aero.load_collada_meshes(dt_dae, dt_names)
    for dname, (dpts, dbm) in dt_refs.items():
        bm_d = bmesh.new()
        dv = [bm_d.verts.new(p) for p in dpts]
        bm_d.verts.ensure_lookup_table()
        for tris in dbm.values():
            for i0, i1, i2 in tris:
                try:
                    bm_d.faces.new((dv[i0], dv[i1], dv[i2]))
                except ValueError:
                    pass
        ref_trees[dname] = BVHTree.FromBMesh(bm_d)
        bm_d.free()

    overlaps = {}
    total_overlaps = 0
    for rname, rtree in sorted(ref_trees.items()):
        ov = sduct_tree.overlap(rtree)
        if ov:
            overlaps[rname] = len(ov)
            total_overlaps += len(ov)

    # Verify splitter top-face normals & strictly positive UVs
    eo_sp = splitter.evaluated_get(deps)
    me_sp = eo_sp.to_mesh()
    bm_sp = bmesh.new()
    bm_sp.from_mesh(me_sp)
    bm_sp.normal_update()
    uv0_sp = bm_sp.loops.layers.uv.get("UVChannel_1")
    splitter_normal_mismatch = 0
    for f in bm_sp.faces:
        if f.material_index == 0:
            c = f.calc_center_median()
            if 0.168 < c.z < 0.22 and abs(f.normal.z) > 0.7:
                if f.normal.z <= 0.0:
                    splitter_normal_mismatch += 1
                elif uv0_sp is not None and any(lp[uv0_sp].uv.x < 0.0 or lp[uv0_sp].uv.y < 0.0 for lp in f.loops):
                    splitter_normal_mismatch += 1
    bm_sp.free()
    eo_sp.to_mesh_clear()

    bvh_report_path = os.path.join(PROJECT_ROOT, "docs", "validation", "bvh_track_aero_report.json")
    os.makedirs(os.path.dirname(bvh_report_path), exist_ok=True)
    with open(bvh_report_path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(
            {
                "status": "PASSED" if (total_overlaps == 0 and splitter_normal_mismatch == 0) else "FAILED",
                "meshCount": len(export_objs),
                "totalOverlaps": total_overlaps,
                "splitterNormalMismatch": splitter_normal_mismatch,
                "checkedRefs": sorted(ref_trees.keys()),
                "overlaps": overlaps,
            },
            fh,
            indent=2,
        )
        fh.write("\n")

    # Save Blender file with flap posed at clean 18 deg visual stance for inspection
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    # Render 4 Cycles previews with vanilla reference bodywork
    base3d.setup_render_studio()
    preview_ref_names = ["etk800_trunk_sedan", "etk800_bumper_F_sport", "etk800_bumper_R_sport"]
    if "etk800_radiator" in van_bay_refs:
        van_refs["etk800_radiator"] = van_bay_refs["etk800_radiator"]
        preview_ref_names.append("etk800_radiator")
    if "etk800_radsupport" in van_bay_refs:
        van_refs["etk800_radsupport"] = van_bay_refs["etk800_radsupport"]
        preview_ref_names.append("etk800_radsupport")
    ref_objs = base3d.import_vanilla_preview_meshes(van_refs, preview_ref_names, mats)
    ref_map = {o.name: o for o in ref_objs}

    # Position flap at world pivot for preview rendering only (already exported at origin!)
    wing_flap.location = TRACK_WING_FLAP_PIVOT
    wing_flap.rotation_euler = (math.radians(18.0), 0.0, 0.0)

    base3d.render_preview(
        os.path.join(PREVIEW_DIR, "preview_track_wing_cup.png"),
        (1.45, 3.25, 1.62),
        (0.0, 2.18, 1.24),
        {ref_map["_ref_etk800_trunk_sedan"], wing_base, wing_flap},
    )
    base3d.render_preview(
        os.path.join(PREVIEW_DIR, "preview_track_splitter_canards.png"),
        (1.65, -3.15, 0.64),
        (0.0, -2.14, 0.28),
        {ref_map["_ref_etk800_bumper_F_sport"], splitter},
    )
    base3d.render_preview(
        os.path.join(PREVIEW_DIR, "preview_track_diffuser_rain_light.png"),
        (0.85, 3.35, 0.44),
        (0.0, 2.28, 0.28),
        {ref_map["_ref_etk800_bumper_R_sport"], diff_wide},
    )
    sduct_preview_objs = {sduct_bay}
    if "_ref_etk800_radiator" in ref_map:
        sduct_preview_objs.add(ref_map["_ref_etk800_radiator"])
    if "_ref_etk800_radsupport" in ref_map:
        sduct_preview_objs.add(ref_map["_ref_etk800_radsupport"])
    base3d.render_preview(
        os.path.join(PREVIEW_DIR, "preview_track_sduct_bay.png"),
        (0.95, -2.28, 1.38),
        (0.0, -1.42, 0.64),
        sduct_preview_objs,
    )

    root = ET.parse(OUT_DAE).getroot()
    ns = {"c": base3d.COLLADA_NS}
    geoms = [g.attrib.get("name", "") for g in root.findall(".//c:geometry", ns)]
    dae_mats = [m.attrib.get("name", "") for m in root.findall(".//c:material", ns)]
    print(
        f"TRACK_AERO_DAE_OK: objects={len(export_objs)} geoms={geoms} "
        f"sductOverlaps={total_overlaps} splitterNormalMismatch={splitter_normal_mismatch} materials={dae_mats}"
    )
    if total_overlaps > 0 or splitter_normal_mismatch > 0:
        raise RuntimeError(
            f"Track Aero BVHTree/Normal check failed: total_overlaps={total_overlaps}, "
            f"splitter_normal_mismatch={splitter_normal_mismatch}, overlaps={overlaps}"
        )


if __name__ == "__main__":
    main()
