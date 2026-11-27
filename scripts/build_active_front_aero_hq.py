import math
import os
import shutil
import struct
import sys
import xml.etree.ElementTree as ET
import zlib

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_ev_3d_assets as base3d

PROJECT_ROOT = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
REAR_TEX_DIR = os.path.join(PROJECT_ROOT, "assets", "blender", "active_rear_aero_hq", "textures")
OUT_DIR = os.path.join(PROJECT_ROOT, "assets", "blender", "active_front_aero_hq")
TEX_DIR = os.path.join(OUT_DIR, "textures")
EXT_DAE_PATH = os.path.join(PROJECT_ROOT, "src", "vehicles", "etk800", "etk800_ev_exterior.dae")

# Active Front Aero Kinematic Stroke Constants (~3x larger exposed splitter + 185 mm parallel upright fins)
SPREAD_M = 0.100
FWD_STROKE_M = 0.245
DROP_LR_M = 0.008
C_STOW_UP_M = 0.014
SPLITTER_C_HALF_W = 0.3595
SPLITTER_LR_MIN_DEP_X = 0.3600
SPLITTER_LR_MAX_DEP_X = 0.9350
BLADE_THICK_M = 0.0160
FRONT_SPLIT_PIVOT = Vector((0.0, -2.350, 0.171))
FRONT_RODS_PIVOT = Vector((0.0, -2.172, 0.302))

FRONT_UFLAP_X_MIN_DEP = 0.450
FRONT_UFLAP_X_MAX_DEP = 0.730
FRONT_UFLAP_HINGE_X_DEP = 0.590
FRONT_UFLAP_HINGE_Y_DEP = -2.290
FRONT_UFLAP_HINGE_Z_DEP = 0.1755


# ---------------------------------------------------------------------------
# Smooth Bumper Chin Curve & Deployed/Stowed Splitter Profiles
# ---------------------------------------------------------------------------

_CHIN_SAMPLES = [
    (0.00, -2.297),
    (0.15, -2.284),
    (0.30, -2.246),
    (0.45, -2.194),
    (0.55, -2.153),
    (0.65, -2.106),
    (0.75, -2.047),
    (0.80, -2.005),
    (0.84, -1.951),
    (0.87, -1.875),
    (0.92, -1.850),
]

_SPLITTER_LEAD_SAMPLES = [
    (0.00, -2.524),
    (0.20, -2.502),
    (0.36, -2.451),
    (0.50, -2.418),
    (0.65, -2.362),
    (0.75, -2.313),
    (0.83, -2.263),
    (0.90, -2.205),
    (0.935, -2.165),
]


def _interp_curve(x_abs, table):
    if x_abs <= table[0][0]:
        return table[0][1]
    if x_abs >= table[-1][0]:
        return table[-1][1]
    for i in range(len(table) - 1):
        x0, y0 = table[i]
        x1, y1 = table[i + 1]
        if x0 <= x_abs <= x1:
            t = (x_abs - x0) / (x1 - x0)
            s = t * t * (3.0 - 2.0 * t)
            return y0 + (y1 - y0) * s
    return table[-1][1]


def y_dep_splitter_lead(x_dep):
    """Aggressive dual-element front splitter leading edge at deployed world X."""
    ax = min(abs(x_dep), SPLITTER_LR_MAX_DEP_X)
    return _interp_curve(ax, _SPLITTER_LEAD_SAMPLES)


def y_uflap_trail_dep(ax):
    """Trailing edge of deployed active front upper wing flap (straight hinge at Y=-2.290)."""
    u = min(1.0, max(0.0, (ax - 0.470) / 0.120))
    s = u * u * (3.0 - 2.0 * u)
    return -2.238 + (-2.200 - -2.238) * s


_SPLITTER_TRAIL_SAMPLES = [
    (0.00, -2.180),
    (0.36, -2.180),
    (0.45, -2.142),
    (0.55, -2.092),
    (0.65, -2.052),
    (0.75, -2.026),
    (0.85, -2.018),
    (0.935, -2.015),
]


def y_dep_splitter_trail(x_dep):
    """Deployed trailing edge hugging under-chin contour on L/R while clearing undertray_F (-1.930) & keeping fin pivot."""
    ax = min(abs(x_dep), SPLITTER_LR_MAX_DEP_X)
    return _interp_curve(ax, _SPLITTER_TRAIL_SAMPLES)


def tip_round_recess(ax, max_x):
    dx = max(0.0, ax - (max_x - 0.022))
    u = min(1.0, dx / 0.022)
    return 0.012 * (u * u)


# ---------------------------------------------------------------------------
# Textures & Cycles Materials (Cohesive OEM Dark Carbon + Gloss Black)
# ---------------------------------------------------------------------------

def write_png_rgba(path, img_uint8):
    h, w, c = img_uint8.shape
    assert c == 4
    raw_rows = b"".join(b"\x00" + img_uint8[y].tobytes() for y in range(h))
    compressed = zlib.compress(raw_rows, level=6)

    def chunk(ctype, data):
        return struct.pack("!I", len(data)) + ctype + data + struct.pack("!I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    ihdr = struct.pack("!IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png_bytes = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png_bytes)


def ensure_carbon_pbr_textures():
    os.makedirs(TEX_DIR, exist_ok=True)
    names = [
        "etk800_ev_carbon_b.color.png",
        "etk800_ev_carbon_n.normal.png",
        "etk800_ev_carbon_r.data.png",
    ]
    all_exist_rear = all(os.path.isfile(os.path.join(REAR_TEX_DIR, n)) for n in names)
    if all_exist_rear:
        for n in names:
            dst = os.path.join(TEX_DIR, n)
            shutil.copy2(os.path.join(REAR_TEX_DIR, n), dst)
        return {
            "carbon_b": os.path.join(TEX_DIR, names[0]),
            "carbon_n": os.path.join(TEX_DIR, names[1]),
            "carbon_r": os.path.join(TEX_DIR, names[2]),
        }

    size = 1024
    u = np.linspace(0.0, 64.0, size, endpoint=False, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 64.0, size, endpoint=False, dtype=np.float32)[:, None]
    iu = np.floor(u).astype(np.int32)
    iv = np.floor(v).astype(np.int32)
    fu = (u - iu) * math.pi
    fv = (v - iv) * math.pi
    warp_on_top = ((iu + iv) & 3) < 2
    warp_h = np.sin(fu) * (0.35 + 0.65 * np.sin(fv * 0.5 + 0.25 * math.pi))
    weft_h = np.sin(fv) * (0.35 + 0.65 * np.sin(fu * 0.5 + 0.25 * math.pi))
    height = np.where(warp_on_top, 0.55 + 0.45 * warp_h, 0.45 * weft_h)

    base_val = np.where(warp_on_top, 26.0 + 18.0 * warp_h, 14.0 + 11.0 * weft_h)
    col_u8 = np.clip(base_val, 8, 52).astype(np.uint8)
    col_img = np.stack([col_u8, col_u8 + 1, col_u8 + 3, np.full_like(col_u8, 255)], axis=-1)
    c_b_path = os.path.join(TEX_DIR, names[0])
    write_png_rgba(c_b_path, col_img)

    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    nx, ny, nz = -dx * 0.55, -dy * 0.55, np.ones_like(dx)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    n_img = np.empty((size, size, 4), dtype=np.uint8)
    n_img[:, :, 0] = np.clip((nx * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    n_img[:, :, 1] = np.clip((ny * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    n_img[:, :, 2] = np.clip((nz * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    n_img[:, :, 3] = 255
    c_n_path = os.path.join(TEX_DIR, names[1])
    write_png_rgba(c_n_path, n_img)

    rough = np.where(warp_on_top, 0.14 + 0.06 * (1.0 - warp_h), 0.22 + 0.06 * (1.0 - weft_h))
    r_u8 = np.clip(rough * 255.0, 25, 95).astype(np.uint8)
    r_img = np.stack([r_u8, r_u8, r_u8, np.full_like(r_u8, 255)], axis=-1)
    c_r_path = os.path.join(TEX_DIR, names[2])
    write_png_rgba(c_r_path, r_img)

    return {"carbon_b": c_b_path, "carbon_n": c_n_path, "carbon_r": c_r_path}


def make_aero_materials(tex_paths):
    specs = {
        "etk800_extra": ((0.065, 0.145, 0.125, 1.0), 0.35, 0.14, 1.0),
        "etk800": ((0.12, 0.13, 0.14, 1.0), 0.50, 0.35, 0.0),
        "etk800_ev_body_paint": ((0.065, 0.145, 0.125, 1.0), 0.35, 0.14, 1.0),
        "etk800_ev_carbon": ((0.028, 0.030, 0.034, 1.0), 0.04, 0.40, 0.25),
        "etk800_ev_gloss_black": ((0.016, 0.018, 0.022, 1.0), 0.15, 0.07, 1.0),
        "etk800_ev_aluminum_dark": ((0.09, 0.095, 0.11, 1.0), 0.78, 0.34, 0.0),
        "etk800_ev_satin_chrome": ((0.72, 0.75, 0.79, 1.0), 0.92, 0.22, 0.0),
        "etk800_ev_rubber_seal": ((0.026, 0.028, 0.030, 1.0), 0.00, 0.86, 0.0),
        "etk800_ev_perf_red": ((0.68, 0.06, 0.07, 1.0), 0.70, 0.25, 0.60),
        "etk800_ev_matte_plastic": ((0.045, 0.048, 0.054, 1.0), 0.04, 0.62, 0.0),
        "etk800_ev_blue_accent": ((0.06, 0.52, 0.92, 1.0), 0.65, 0.20, 0.80),
    }
    base3d.MATERIALS_SPEC.update({k: v[0] for k, v in specs.items()})

    mats = {}
    for mname, (rgba, metallic, rough, cc) in specs.items():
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
            bsdf.inputs["Coat Roughness"].default_value = 0.34 if mname == "etk800_ev_carbon" else 0.08

        if mname == "etk800_ev_carbon":
            img_b = bpy.data.images.load(tex_paths["carbon_b"])
            tb = nt.nodes.new("ShaderNodeTexImage")
            tb.image = img_b
            nt.links.new(tb.outputs["Color"], bsdf.inputs["Base Color"])

            img_n = bpy.data.images.load(tex_paths["carbon_n"])
            img_n.colorspace_settings.name = "Non-Color"
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = img_n
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.42
            nt.links.new(tn.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

            img_r = bpy.data.images.load(tex_paths["carbon_r"])
            img_r.colorspace_settings.name = "Non-Color"
            tr = nt.nodes.new("ShaderNodeTexImage")
            tr.image = img_r
            nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])

        mats[mname] = mat
    return mats


# ---------------------------------------------------------------------------
# COLLADA 1.4.1 XML Reader
# ---------------------------------------------------------------------------

def load_collada_meshes(dae_path, names):
    root = ET.parse(dae_path).getroot()
    ns = {"c": base3d.COLLADA_NS}

    geom_to_node = {}
    for node in root.findall(".//c:library_visual_scenes//c:node", ns):
        nname = node.attrib.get("name", "")
        mat_el = node.find("c:matrix", ns)
        if mat_el is not None and mat_el.text:
            m = [float(x) for x in mat_el.text.split()]
        else:
            m = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
        for ig in node.findall("c:instance_geometry", ns):
            geom_to_node[ig.attrib.get("url", "").lstrip("#")] = (nname, m)

    out = {}
    target_set = set(names)
    for geom in root.findall(".//c:library_geometries/c:geometry", ns):
        gid = geom.attrib.get("id", "")
        nname, m = geom_to_node.get(
            gid, (geom.attrib.get("name", ""), [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])
        )
        if nname not in target_set:
            continue
        fa = geom.find(".//c:mesh/c:source/c:float_array", ns)
        if fa is None or not fa.text:
            continue
        vals = [float(x) for x in fa.text.split()]
        pts = [
            (
                m[0] * vals[i] + m[1] * vals[i + 1] + m[2] * vals[i + 2] + m[3],
                m[4] * vals[i] + m[5] * vals[i + 1] + m[6] * vals[i + 2] + m[7],
                m[8] * vals[i] + m[9] * vals[i + 1] + m[10] * vals[i + 2] + m[11],
            )
            for i in range(0, len(vals), 3)
        ]
        by_mat = {}
        for tr in geom.findall(".//c:triangles", ns):
            mat = tr.attrib.get("material", "")
            inputs = tr.findall("c:input", ns)
            stride = max(int(inp.attrib.get("offset", "0")) for inp in inputs) + 1
            p_el = tr.find("c:p", ns)
            if p_el is None or not p_el.text:
                continue
            idxs = [int(x) for x in p_el.text.split()]
            vidxs = idxs[0::stride]
            by_mat[mat] = [(vidxs[k], vidxs[k + 1], vidxs[k + 2]) for k in range(0, len(vidxs), 3)]
        out[nname] = (pts, by_mat)
    return out


# ---------------------------------------------------------------------------
# Geometry Helpers
# ---------------------------------------------------------------------------

def uv_box_project(bm, uv_layer, scale=4.2):
    bm.normal_update()
    for f in bm.faces:
        if any(lp[uv_layer].uv.length > 1e-6 for lp in f.loops):
            continue
        nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
        for lp in f.loops:
            co = lp.vert.co
            if nx >= ny and nx >= nz:
                lp[uv_layer].uv = (co.y * scale + 0.5, co.z * scale + 0.5)
            elif ny >= nx and ny >= nz:
                lp[uv_layer].uv = (co.x * scale + 0.5, co.z * scale + 0.5)
            else:
                lp[uv_layer].uv = (co.x * scale + 0.5, co.y * scale + 0.5)


def finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=35.0, uv_scale=4.5):
    uv_layer = bm.loops.layers.uv.get("UVChannel_1") or bm.loops.layers.uv.new("UVChannel_1")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv_box_project(bm, uv_layer, scale=uv_scale)

    bm.normal_update()
    thresh = math.radians(sharp_deg)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh)

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()

    for mname in mat_list:
        me.materials.append(mats[mname])

    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    wn = obj.modifiers.new(name="WeightedNormals", type="WEIGHTED_NORMAL")
    wn.keep_sharp = True
    return obj


def add_hex_bolt(bm, center, axis_vec, r_head=0.0034, h_head=0.0026, mat_idx=0):
    n = Vector(axis_vec).normalized()
    ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    t1 = n.cross(ref).normalized()
    t2 = n.cross(t1).normalized()
    c = Vector(center)
    for r, lo, hi, segs in [(r_head * 1.25, 0.0, h_head * 0.3, 10), (r_head, h_head * 0.3, h_head, 6)]:
        bot = [bm.verts.new(tuple(c + n * lo + (t1 * math.cos(2 * math.pi * i / segs) + t2 * math.sin(2 * math.pi * i / segs)) * r)) for i in range(segs)]
        top = [bm.verts.new(tuple(c + n * hi + (t1 * math.cos(2 * math.pi * i / segs) + t2 * math.sin(2 * math.pi * i / segs)) * r)) for i in range(segs)]
        for i in range(segs):
            inext = (i + 1) % segs
            bm.faces.new((bot[i], bot[inext], top[inext], top[i])).material_index = mat_idx
        bm.faces.new(top).material_index = mat_idx
        bm.faces.new(list(reversed(bot))).material_index = mat_idx


def add_beam_strut(bm, p0, p1, half_w, half_d, mat_idx=0, cap_mat_idx=None):
    """Add chamfered CNC octagon/box strut or hydraulic shaft strictly between p0 and p1."""
    if cap_mat_idx is None:
        cap_mat_idx = mat_idx
    v0, v1 = Vector(p0), Vector(p1)
    d = v1 - v0
    if d.length < 1e-6:
        return
    ax = d.normalized()
    lat = Vector((1.0, 0.0, 0.0))
    if abs(ax.dot(lat)) > 0.9:
        lat = Vector((0.0, 1.0, 0.0))
    perp = ax.cross(lat).normalized()
    lat = perp.cross(ax).normalized()

    corners_local = [
        (-half_w, -half_d * 0.72), (-half_w * 0.72, -half_d),
        (half_w * 0.72, -half_d), (half_w, -half_d * 0.72),
        (half_w, half_d * 0.72), (half_w * 0.72, half_d),
        (-half_w * 0.72, half_d), (-half_w, half_d * 0.72),
    ]
    r0 = [bm.verts.new(tuple(v0 + lat * lx + perp * ly)) for lx, ly in corners_local]
    r1 = [bm.verts.new(tuple(v1 + lat * lx + perp * ly)) for lx, ly in corners_local]
    n = len(corners_local)
    for i in range(n):
        inext = (i + 1) % n
        bm.faces.new((r0[i], r0[inext], r1[inext], r1[i])).material_index = mat_idx
    bm.faces.new(list(reversed(r0))).material_index = cap_mat_idx
    bm.faces.new(r1).material_index = cap_mat_idx


def add_hydraulic_cylinder(bm, p0, p1, r_barrel, r_rod, barrel_frac=0.52, mat_barrel=0, mat_collar=2, mat_rod=1):
    """Exact-endpoint hydraulic cylinder with CNC barrel, gloss collar & brushed chrome piston rod."""
    v0, v1 = Vector(p0), Vector(p1)
    dv = v1 - v0
    if dv.length < 1e-6:
        return
    pc0 = v0 + dv * barrel_frac
    pc1 = v0 + dv * min(0.95, barrel_frac + 0.07)
    add_beam_strut(bm, v0, pc0, r_barrel, r_barrel, mat_idx=mat_barrel)
    add_beam_strut(bm, pc0, pc1, r_barrel * 1.12, r_barrel * 1.12, mat_idx=mat_collar)
    add_beam_strut(bm, pc1, v1, r_rod, r_rod, mat_idx=mat_rod)


# ---------------------------------------------------------------------------
# 1. Under-Chin Carrier Tray + Gap-Sealing Carbon Corner Aero Extensions
# ---------------------------------------------------------------------------

_APRON_FRONT_Y = [
    (0.36, -2.226),
    (0.44, -2.196),
    (0.52, -2.164),
    (0.60, -2.132),
    (0.70, -2.094),
    (0.78, -2.066),
    (0.85, -2.042),
    (0.905, -2.020),
    (0.9265, -2.005),
]


def build_bumper_bvh(van):
    """Build BVHTree from vanilla etk800_bumper_F_sport for exact raycast clearance."""
    if "etk800_bumper_F_sport" not in van:
        return None
    pts, by_mat = van["etk800_bumper_F_sport"]
    bm = bmesh.new()
    vl = [bm.verts.new(p) for p in pts]
    bm.verts.ensure_lookup_table()
    for tris in by_mat.values():
        for i0, i1, i2 in tris:
            try:
                bm.faces.new((vl[i0], vl[i1], vl[i2]))
            except ValueError:
                pass
    bvh = BVHTree.FromBMesh(bm)
    bm.free()
    return bvh


def _ray_bumper_y(bumper_bvh, x_w, z_w, fallback_y):
    if bumper_bvh is None:
        return fallback_y
    loc, _n, _i, _d = bumper_bvh.ray_cast(Vector((x_w, -2.65, z_w)), Vector((0.0, 1.0, 0.0)), 1.05)
    return loc.y if loc is not None else fallback_y


def _ray_bumper_ax_out(bumper_bvh, sx, y_w, z_w, fallback_ax):
    if bumper_bvh is None:
        return fallback_ax
    loc, _n, _i, _d = bumper_bvh.ray_cast(Vector((sx * 1.25, y_w, z_w)), Vector((-sx, 0.0, 0.0)), 0.78)
    return abs(loc.x) if loc is not None else fallback_ax


def _bumper_y_envelope(bumper_bvh, sx, ax, z_samples, fallback_y):
    if bumper_bvh is None:
        return fallback_y
    ys = [
        _ray_bumper_y(bumper_bvh, sx * (ax + dx), z, fallback_y)
        for dx in (-0.010, -0.004, 0.0, 0.004, 0.010)
        for z in z_samples
    ]
    return min(ys)


def _bumper_ax_envelope(bumper_bvh, sx, y, z, fallback_ax):
    if bumper_bvh is None:
        return fallback_ax
    axs = [
        _ray_bumper_ax_out(bumper_bvh, sx, y + dy, z + dz, fallback_ax)
        for dy in (-0.016, -0.008, 0.0, 0.008, 0.016)
        for dz in (-0.010, 0.0, 0.010)
    ]
    return max(axs)


def _push_pt_clear_of_bumper(bumper_bvh, sx, pt, prefer_dir="x_out", min_clear=0.0055):
    """Push any boundary vertex slightly away from etk800_bumper_F_sport along -Y or +sx*X so BVH stays 0."""
    if bumper_bvh is None:
        return pt
    p = Vector(pt)
    for _ in range(8):
        loc, _norm, _idx, dist = bumper_bvh.find_nearest(p, min_clear * 2.0)
        if loc is None or dist >= min_clear:
            break
        push = (min_clear - dist) + 0.0012
        if prefer_dir == "y_front":
            p.y -= push
        else:
            p.x += sx * push
    return tuple(p)


def _add_grid_slab(bm, grid_bot, grid_top, mat_side=1, mat_front=1, mat_cap=1):
    """Connect two aligned (nu+1) x (nv+1) vertex grids into a watertight manifold solid."""
    nu = len(grid_top) - 1
    nv = len(grid_top[0]) - 1
    for iu in range(nu):
        for iv in range(nv):
            bm.faces.new((grid_top[iu][iv], grid_top[iu + 1][iv], grid_top[iu + 1][iv + 1], grid_top[iu][iv + 1])).material_index = mat_cap
            bm.faces.new((grid_bot[iu][iv], grid_bot[iu][iv + 1], grid_bot[iu + 1][iv + 1], grid_bot[iu + 1][iv])).material_index = mat_side
    for iu in range(nu):
        bm.faces.new((grid_top[iu][0], grid_bot[iu][0], grid_bot[iu + 1][0], grid_top[iu + 1][0])).material_index = mat_front
        bm.faces.new((grid_top[iu][nv], grid_top[iu + 1][nv], grid_bot[iu + 1][nv], grid_bot[iu][nv])).material_index = mat_side
    for iv in range(nv):
        bm.faces.new((grid_top[0][iv], grid_top[0][iv + 1], grid_bot[0][iv + 1], grid_bot[0][iv])).material_index = mat_side
        bm.faces.new((grid_top[nu][iv], grid_bot[nu][iv], grid_bot[nu][iv + 1], grid_top[nu][iv + 1])).material_index = mat_side


def _add_bumper_corner_extensions(bm, sx, bumper_bvh):
    """Add sculpted carbon corner apron, coplanar rear vertical fence & swept closed cheek fairing."""
    # mat indices: 0=alu_dark, 1=carbon, 2=satin_chrome, 3=matte_plastic, 4=gloss_black
    z_clear = 0.1905
    x_fence_c = 0.9310
    x_fence_in = 0.9270
    y_arch = -1.780

    # 1. Horizontal Lower Corner Aero Apron (|X| = 0.36 .. 0.9265) bridging L/R splitter-to-bumper gap cleanly
    ax_list = [0.36, 0.42, 0.48, 0.54, 0.60, 0.65, 0.70, 0.75, 0.80, 0.835, 0.852, 0.866, 0.882, 0.898, 0.916, 0.9265]
    nv_y = 6
    g_bot, g_top = [], []
    for ax in ax_list:
        xw = sx * ax
        yf_tab = _interp_curve(ax, _APRON_FRONT_Y)
        y_bmp = _bumper_y_envelope(bumper_bvh, sx, ax, (0.189, 0.195, 0.205, 0.215, 0.222), fallback_y=-1.780)
        if ax < 0.880:
            yr = min(y_bmp - 0.0065, y_arch)
        else:
            yr = y_arch

        feather = min(1.0, max(0.0, (ax - 0.36) / 0.18))
        z_front_top = 0.1950 + 0.0030 * feather
        z_rear_top = 0.1965 + 0.0155 * feather

        _, yr_clean_top, _ = _push_pt_clear_of_bumper(bumper_bvh, sx, (xw, yr, z_rear_top), "y_front" if ax < 0.880 else "x_out", 0.0060)
        _, yr_clean_bot, _ = _push_pt_clear_of_bumper(bumper_bvh, sx, (xw, yr, z_clear), "y_front" if ax < 0.880 else "x_out", 0.0060)
        yr = min(yr, yr_clean_top, yr_clean_bot)
        yf = min(yf_tab, yr - 0.014)

        row_b, row_t = [], []
        for iv in range(nv_y + 1):
            tv = iv / float(nv_y)
            yv = yf + (yr - yf) * tv
            st = tv * tv * (3.0 - 2.0 * tv) if tv > 0.15 else (tv / 0.15) * 0.06
            zt = z_front_top + (z_rear_top - z_front_top) * st
            p_dir = "y_front" if ax < 0.880 else "x_out"
            pb = _push_pt_clear_of_bumper(bumper_bvh, sx, (xw, yv, z_clear), p_dir, 0.0060)
            pt = _push_pt_clear_of_bumper(bumper_bvh, sx, (xw, yv, zt), p_dir, 0.0060)
            row_b.append(bm.verts.new(pb))
            row_t.append(bm.verts.new(pt))
        g_bot.append(row_b)
        g_top.append(row_t)
    _add_grid_slab(bm, g_bot, g_top, mat_side=1, mat_front=1, mat_cap=1)

    # 2. Coplanar Rear Vertical Bumper Side Fence (|X|=0.9310+-0.0045, matches taller 215 mm endplate!)
    nu_z, nv_f = 7, 10
    fg_in, fg_out = [], []
    for iu in range(nu_z + 1):
        u = iu / float(nu_z)
        yf_z = -2.008 + 0.007 * u
        row_i, row_o = [], []
        for iv in range(nv_f + 1):
            v = iv / float(nv_f)
            yv = yf_z + (y_arch - yf_z) * v
            z_top_cur = 0.3895 + (0.3760 - 0.3895) * v
            zv = z_clear + (z_top_cur - z_clear) * u
            th_h = 0.0045 * (0.68 + 0.32 * math.sin(v * math.pi))
            row_i.append(bm.verts.new((sx * (x_fence_c - th_h), yv, zv)))
            row_o.append(bm.verts.new((sx * (x_fence_c + th_h), yv, zv)))
        fg_in.append(row_i)
        fg_out.append(row_o)
    _add_grid_slab(bm, fg_in if sx > 0 else fg_out, fg_out if sx > 0 else fg_in, mat_side=1, mat_front=1, mat_cap=1)

    # 2b. Zero-Light-Leak Seam Baffle Strip inside fence edge (|X|=0.9235..0.9265, Y=-2.018..-1.995, Z=0.1905..0.3885)
    sb_in, sb_out = [], []
    for iu in range(5):
        u = iu / 4.0
        yf_b = -2.018 + 0.007 * u
        zb = z_clear + (0.3885 - z_clear) * u
        row_i, row_o = [], []
        for iv in range(3):
            yv = yf_b + (-1.995 - yf_b) * (iv / 2.0)
            row_i.append(bm.verts.new((sx * 0.9235, yv, zb)))
            row_o.append(bm.verts.new((sx * 0.9265, yv, zb)))
        sb_in.append(row_i)
        sb_out.append(row_o)
    _add_grid_slab(bm, sb_in if sx > 0 else sb_out, sb_out if sx > 0 else sb_in, mat_side=1, mat_front=1, mat_cap=1)

    # 3. Sleek Swept Closed Carbon Corner Cheek Fairing (diagonal flare from lower bumper nose to wheel-arch shoulder)
    nu_x = 8
    nv_y = 12
    pg_bot, pg_top = [], []
    for ix in range(nu_x + 1):
        tx = ix / float(nu_x)
        sx_t = tx * tx * (3.0 - 2.0 * tx)
        row_b, row_t = [], []
        for iy in range(nv_y + 1):
            ty = iy / float(nv_y)
            sy_t = ty * ty * (3.0 - 2.0 * ty)

            yf_x = -2.012 * (1.0 - sx_t) + (-2.006) * sx_t
            yv = yf_x + (y_arch - yf_x) * ty

            z_bot = 0.202 - 0.008 * sx_t
            z_top_in = 0.214 + (0.365 - 0.214) * sy_t
            z_top_out = 0.3885 + (0.3755 - 0.3885) * ty
            z_top = z_top_in + (z_top_out - z_top_in) * (sx_t ** 1.25)
            if z_top < z_bot + 0.005:
                z_top = z_bot + 0.005

            ax_bmp_col = max(
                _bumper_ax_envelope(bumper_bvh, sx, yv, z, 0.84)
                for z in (z_bot + 0.003, 0.5 * (z_bot + z_top), z_top - 0.003)
            )
            ax_in = min(x_fence_in - 0.012, ax_bmp_col + 0.0058)
            ax_cur = ax_in + (x_fence_in - ax_in) * tx

            pb = _push_pt_clear_of_bumper(bumper_bvh, sx, (sx * ax_cur, yv, z_bot), "x_out", 0.0055)
            pt = _push_pt_clear_of_bumper(bumper_bvh, sx, (sx * ax_cur, yv, z_top), "x_out", 0.0055)
            pb = (sx * min(x_fence_in, max(abs(pb[0]), 0.60)), pb[1], pb[2])
            pt = (sx * min(x_fence_in, max(abs(pt[0]), 0.60)), pt[1], pt[2])
            row_b.append(bm.verts.new(pb))
            row_t.append(bm.verts.new(pt))
        pg_bot.append(row_b)
        pg_top.append(row_t)
    _add_grid_slab(bm, pg_bot, pg_top, mat_side=1, mat_front=1, mat_cap=1)

    # 4. Upper Sculpted Carbon Motorsport Corner Dive-Plane / Canard Blade (|X| = ax_bmp..0.942, Y = -1.928..-1.786)
    cg_bot, cg_top = [], []
    for iy in range(8):
        ty = iy / 7.0
        yv = -1.928 + (-1.786 - -1.928) * ty
        zc = 0.382 + 0.048 * (ty ** 1.15)
        ax_b = _bumper_ax_envelope(bumper_bvh, sx, yv, zc, 0.85)
        ax_in = min(0.922, max(0.800, ax_b + 0.0065))
        ax_out = 0.935 + 0.014 * (ty ** 0.85)
        row_b, row_t = [], []
        for ix in range(5):
            tx = ix / 4.0
            ax = ax_in + (ax_out - ax_in) * tx
            ht = 0.0040 * (0.72 + 0.28 * math.sin(tx * math.pi))
            z_cur = zc - 0.005 * (1.0 - tx)
            pb = _push_pt_clear_of_bumper(bumper_bvh, sx, (sx * ax, yv, z_cur - ht), "x_out", 0.0060)
            pt = _push_pt_clear_of_bumper(bumper_bvh, sx, (sx * ax, yv, z_cur + ht), "x_out", 0.0060)
            row_b.append(bm.verts.new(pb))
            row_t.append(bm.verts.new(pt))
        cg_bot.append(row_b)
        cg_top.append(row_t)
    _add_grid_slab(bm, cg_bot, cg_top, mat_side=1, mat_front=4, mat_cap=1)


def build_front_aero_tray(mats, bumper_bvh=None):
    mat_list = [
        "etk800_ev_aluminum_dark",  # 0
        "etk800_ev_carbon",         # 1
        "etk800_ev_satin_chrome",   # 2
        "etk800_ev_matte_plastic",  # 3
        "etk800_ev_gloss_black",    # 4
    ]
    bm = bmesh.new()

    base3d.bm_add_box(bm, 0.0, -1.982, 0.252, 0.72, 0.068, 0.018, mat_idx=0)
    base3d.bm_add_box(bm, 0.0, -2.022, 0.253, 0.46, 0.148, 0.016, mat_idx=3)

    for sx in [-1.0, 1.0]:
        for bx in [0.22, 0.32]:
            add_hex_bolt(bm, (sx * bx, -1.982, 0.243), (0, 0, -1), 0.0030, 0.0022, mat_idx=2)

    for sx in [-1.0, 1.0]:
        for vx in [0.18, 0.33]:
            px = sx * vx
            base3d.bm_add_prism_x(bm, px - 0.005, px + 0.005, -2.020, -1.948, 0.226, 0.248, 0.228, 0.248, mat_idx=1)

    for sx in [-1.0, 1.0]:
        base3d.bm_add_box(bm, sx * 0.145, -1.978, 0.220, 0.032, 0.048, 0.024, mat_idx=0)
        base3d.bm_add_box(bm, sx * 0.085, -1.964, 0.220, 0.026, 0.032, 0.020, mat_idx=0)
        add_hex_bolt(bm, (sx * 0.145, -1.978, 0.208), (0, 0, -1), 0.0030, 0.0022, mat_idx=2)

    # Recessed lower-mouth upper stabilizer socket brackets (|X|=0.265, Y=-2.172, Z=0.302)
    for sx in [-1.0, 1.0]:
        ux = sx * 0.265
        base3d.bm_add_box(bm, ux, -2.165, 0.303, 0.028, 0.024, 0.014, mat_idx=0)
        add_beam_strut(bm, (ux - 0.014, -2.172, 0.302), (ux + 0.014, -2.172, 0.302), 0.0032, 0.0032, mat_idx=2)

    # Sculpted Left/Right Bumper Corner Aero Extensions + Rear Vertical Fences closing side/endplate gaps
    for sx in [-1.0, 1.0]:
        _add_bumper_corner_extensions(bm, sx, bumper_bvh)

    return finalize_mesh_obj("etk800_ev_front_aero_tray_mesh", bm, mat_list, mats, sharp_deg=28.0)


# ---------------------------------------------------------------------------
# 2. ~3x Larger 3-Piece Seamless Flush-Locking Carbon Splitter (F_C + F_L + F_R)
# ---------------------------------------------------------------------------

def build_splitter_blade(name, x_dep_lo, x_dep_hi, is_center, mats, side_sign=0.0):
    """Build splitter blade in Stage 0 Stowed coordinates so Stage 3 locks 0.000 mm FLUSH."""
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1 (cohesive gloss-black aero leading bevel!)
        "etk800_ev_aluminum_dark", # 2
        "etk800_ev_satin_chrome",  # 3
    ]
    bm = bmesh.new()

    dx_stow = -side_sign * SPREAD_M
    dy_stow = +FWD_STROKE_M
    dz_stow = +(DROP_LR_M + (C_STOW_UP_M if is_center else 0.0))

    nx = 18 if is_center else 32
    ny = 12 if is_center else 20

    top_grid, bot_grid = [], []
    for ix in range(nx + 1):
        xd = x_dep_lo + (x_dep_hi - x_dep_lo) * (ix / float(nx))
        ax_d = abs(xd)
        r_tip = tip_round_recess(ax_d, SPLITTER_LR_MAX_DEP_X) if not is_center else 0.0
        yl_d = y_dep_splitter_lead(xd) + r_tip
        yt_d = y_dep_splitter_trail(xd) - r_tip * 0.4

        xs = xd + dx_stow
        row_t, row_b = [], []
        for iy in range(ny + 1):
            ty = iy / float(ny)
            yd = yl_d + (yt_d - yl_d) * ty
            ys = yd + dy_stow

            # Deployed Z band: Z_bot = 0.163, Z_top = 0.179 (with flush pocket for active upper front wing flap)
            if ty < 0.15:
                prof = math.sin((ty / 0.15) * (math.pi * 0.5)) ** 0.55
                half_th = (0.0024 + 0.0056 * prof)
                zc_dep = 0.1710 - 0.0010 * (1.0 - prof)
            else:
                rear_taper = 0.0016 * max(0.0, (ty - 0.85) / 0.15)
                half_th = (BLADE_THICK_M * 0.5) - rear_taper
                zc_dep = 0.1710

            zt_dep = zc_dep + half_th
            zb_dep = zc_dep - half_th

            # Recess clean full-clearance pocket for adjustable active front upper wing flap on L/R blades
            if not is_center and ty >= 0.05:
                y_pk_f = FRONT_UFLAP_HINGE_Y_DEP - 0.016
                y_pk_r = y_uflap_trail_dep(ax_d) + 0.016
                if (FRONT_UFLAP_X_MIN_DEP - 0.018) <= ax_d <= (FRONT_UFLAP_X_MAX_DEP + 0.018) and y_pk_f <= yd <= y_pk_r:
                    wx = min(1.0, (ax_d - (FRONT_UFLAP_X_MIN_DEP - 0.018)) / 0.012, ((FRONT_UFLAP_X_MAX_DEP + 0.018) - ax_d) / 0.012)
                    wy = min(1.0, (yd - y_pk_f) / 0.010, (y_pk_r - yd) / 0.010)
                    dep_f = max(0.0, min(wx, wy))
                    zt_dep = zt_dep * (1.0 - dep_f) + 0.1700 * dep_f

            zt_s = zt_dep + dz_stow
            zb_s = zb_dep + dz_stow

            row_t.append(bm.verts.new((xs, ys, zt_s)))
            row_b.append(bm.verts.new((xs, ys, zb_s)))
        top_grid.append(row_t)
        bot_grid.append(row_b)

    for ix in range(nx):
        for iy in range(ny):
            bm.faces.new((top_grid[ix][iy], top_grid[ix + 1][iy], top_grid[ix + 1][iy + 1], top_grid[ix][iy + 1])).material_index = 0
            bm.faces.new((bot_grid[ix][iy], bot_grid[ix][iy + 1], bot_grid[ix + 1][iy + 1], bot_grid[ix + 1][iy])).material_index = 0
    for iy in range(ny):
        bm.faces.new((top_grid[0][iy], top_grid[0][iy + 1], bot_grid[0][iy + 1], bot_grid[0][iy])).material_index = 1
        bm.faces.new((top_grid[nx][iy], bot_grid[nx][iy], bot_grid[nx][iy + 1], top_grid[nx][iy + 1])).material_index = 1
    for ix in range(nx):
        bm.faces.new((top_grid[ix][0], bot_grid[ix][0], bot_grid[ix + 1][0], top_grid[ix + 1][0])).material_index = 1
        bm.faces.new((top_grid[ix][ny], top_grid[ix + 1][ny], bot_grid[ix + 1][ny], bot_grid[ix][ny])).material_index = 1

    z_top_s = 0.1790 + dz_stow

    if is_center:
        for sx in [-1.0, 1.0]:
            lx = sx * 0.265
            ly = -2.445 + dy_stow
            base3d.bm_add_box(bm, lx, ly, z_top_s + 0.002, 0.022, 0.024, 0.006, mat_idx=2)
            add_beam_strut(bm, (lx - 0.014, ly, z_top_s + 0.003), (lx + 0.014, ly, z_top_s + 0.003), 0.0032, 0.0032, mat_idx=3)
        base3d.bm_add_box(bm, 0.0, -2.195 + dy_stow, z_top_s + 0.002, 0.38, 0.034, 0.006, mat_idx=2)
    else:
        # Flush internal carrier lug tucked beneath the bumper chin/corner valance (top <= z_top_s)
        bx = side_sign * 0.460 + dx_stow
        by = -1.845
        base3d.bm_add_box(bm, bx, by, z_top_s - 0.003, 0.068, 0.036, 0.006, mat_idx=2)
        hx = side_sign * (SPLITTER_LR_MAX_DEP_X - 0.005) + dx_stow
        hy = 0.5 * (y_dep_splitter_lead(SPLITTER_LR_MAX_DEP_X) + y_dep_splitter_trail(SPLITTER_LR_MAX_DEP_X)) + dy_stow
        base3d.bm_add_box(bm, hx - side_sign * 0.010, hy, z_top_s - 0.002, 0.022, 0.075, 0.009, mat_idx=2)

    return finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)


# ---------------------------------------------------------------------------
# 3. Large Parallel Upright Front Endplates (etk800_ev_splitter_fin_F_L/R)
# ---------------------------------------------------------------------------

def build_splitter_corner_fin(name, side_sign, mats):
    """Build 185 mm tall, strictly vertical & parallel carbon splitter endplate at 0° upright rest pose."""
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_satin_chrome",  # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm = bmesh.new()

    dx_stow = -side_sign * SPREAD_M
    dy_stow = +FWD_STROKE_M
    dz_stow = +DROP_LR_M

    xh = side_sign * (SPLITTER_LR_MAX_DEP_X - 0.004) + dx_stow
    y0 = y_dep_splitter_lead(SPLITTER_LR_MAX_DEP_X) + 0.010 + dy_stow
    y1 = y_dep_splitter_trail(SPLITTER_LR_MAX_DEP_X) + 0.002 + dy_stow
    ym = 0.5 * (y0 + y1)
    zh = 0.1745 + dz_stow

    h_span = 0.215   # Aggressive 215 mm tall upright dive endplate matching taller bumper fence
    th_half = 0.0045 # Strictly parallel 9 mm plate
    nu, nv = 8, 9
    left_f, right_f = [], []
    for iu in range(nu + 1):
        u = iu / float(nu)
        pz = zh + u * h_span
        yf_u = y0 + 0.036 * (u ** 1.15)
        yb_u = y1 + 0.008 * u
        row_l, row_r = [], []
        for iv in range(nv + 1):
            v = iv / float(nv)
            py = yf_u + (yb_u - yf_u) * v
            tl = th_half * (0.58 + 0.42 * math.sin(v * math.pi))
            row_l.append(bm.verts.new((xh - tl, py, pz)))
            row_r.append(bm.verts.new((xh + tl, py, pz)))
        left_f.append(row_l)
        right_f.append(row_r)

    for iu in range(nu):
        for iv in range(nv):
            bm.faces.new((left_f[iu][iv], left_f[iu][iv + 1], left_f[iu + 1][iv + 1], left_f[iu + 1][iv])).material_index = 0
            bm.faces.new((right_f[iu][iv], right_f[iu + 1][iv], right_f[iu + 1][iv + 1], right_f[iu][iv + 1])).material_index = 0
    for iv in range(nv):
        bm.faces.new((left_f[0][iv], right_f[0][iv], right_f[0][iv + 1], left_f[0][iv + 1])).material_index = 3
        bm.faces.new((left_f[nu][iv], left_f[nu][iv + 1], right_f[nu][iv + 1], right_f[nu][iv])).material_index = 1
    for iu in range(nu):
        bm.faces.new((left_f[iu][0], left_f[iu + 1][0], right_f[iu + 1][0], right_f[iu][0])).material_index = 1
        bm.faces.new((left_f[iu][nv], right_f[iu][nv], right_f[iu + 1][nv], left_f[iu + 1][nv])).material_index = 0

    base3d.bm_add_tube(bm, [(xh, ym - 0.044, zh), (xh, ym + 0.044, zh)], 0.0040, segs=12, mat_idx=2)
    base3d.bm_add_box(bm, xh - side_sign * 0.004, ym, zh + 0.004, 0.010, 0.064, 0.008, mat_idx=3)

    obj = finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)
    pivot = Vector((xh, ym, zh))
    for v in obj.data.vertices:
        v.co -= pivot
    obj.location = pivot
    obj["rest_pivot"] = tuple(pivot)
    obj["side_sign"] = float(side_sign)
    return obj


def build_front_upper_wing_flap(name, side_sign, mats):
    """Build deployable adjustable carbon front upper wing flap resting flush in splitter L/R pocket."""
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_aluminum_dark", # 2
    ]
    bm = bmesh.new()

    dx_stow = -side_sign * SPREAD_M
    dy_stow = +FWD_STROKE_M
    dz_stow = +DROP_LR_M

    ax_lo = FRONT_UFLAP_X_MIN_DEP
    ax_hi = FRONT_UFLAP_X_MAX_DEP
    nx = 18
    ny = 10
    top_g, bot_g = [], []
    for ix in range(nx + 1):
        tx = ix / float(nx)
        ax = ax_lo + (ax_hi - ax_lo) * tx
        xw = side_sign * ax + dx_stow
        yl_d = FRONT_UFLAP_HINGE_Y_DEP
        yt_d = y_uflap_trail_dep(ax)
        row_t, row_b = [], []
        for iy in range(ny + 1):
            ty = iy / float(ny)
            yd = yl_d + (yt_d - yl_d) * ty
            ys = yd + dy_stow
            if ty < 0.22:
                u = ty / 0.22
                h_half = 0.0018 + 0.0014 * (u ** 0.55)
                zc = FRONT_UFLAP_HINGE_Z_DEP
            else:
                v = (ty - 0.22) / 0.78
                h_half = 0.0032 - 0.0012 * (v ** 1.4)
                zc = FRONT_UFLAP_HINGE_Z_DEP + 0.0008 * math.sin(v * math.pi)
            row_t.append(bm.verts.new((xw, ys, zc + h_half + dz_stow)))
            row_b.append(bm.verts.new((xw, ys, zc - h_half + dz_stow)))
        top_g.append(row_t)
        bot_g.append(row_b)

    _add_grid_slab(bm, bot_g, top_g, mat_side=0, mat_front=1, mat_cap=0)

    # Compact leading hinge clevis bosses inside pocket clearance
    for fx in (0.28, 0.72):
        hx = side_sign * (ax_lo + (ax_hi - ax_lo) * fx) + dx_stow
        hy = FRONT_UFLAP_HINGE_Y_DEP + 0.006 + dy_stow
        hz = FRONT_UFLAP_HINGE_Z_DEP + dz_stow
        base3d.bm_add_box(bm, hx, hy, hz, 0.016, 0.008, 0.0044, mat_idx=2)

    obj = finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=32.0)
    pivot = Vector((side_sign * FRONT_UFLAP_HINGE_X_DEP + dx_stow, FRONT_UFLAP_HINGE_Y_DEP + dy_stow, FRONT_UFLAP_HINGE_Z_DEP + dz_stow))
    for v in obj.data.vertices:
        v.co -= pivot
    obj.location = pivot
    obj["rest_pivot"] = tuple(pivot)
    obj["side_sign"] = float(side_sign)
    return obj


# ---------------------------------------------------------------------------
# 4. Exposed CNC Hydraulic & Linear Rail Mechanism (etk800_ev_splitter_F_mech)
# ---------------------------------------------------------------------------

def build_splitter_mech_obj(mats, fwd_m, spread_m, lr_drop_m, c_drop_m, pitch_deg):
    mat_list = [
        "etk800_ev_aluminum_dark",  # 0
        "etk800_ev_satin_chrome",   # 1
        "etk800_ev_gloss_black",    # 2
    ]
    bm = bmesh.new()

    pivot_dep = FRONT_SPLIT_PIVOT
    M_c = (
        Matrix.Translation(pivot_dep)
        @ Matrix.Rotation(+math.radians(pitch_deg), 4, "X")
        @ Matrix.Translation(Vector((0.0, -fwd_m, -c_drop_m)) - pivot_dep)
    )

    y_car = -1.870 - fwd_m
    z_car = 0.188 - lr_drop_m
    base3d.bm_add_box(bm, 0.0, y_car, z_car, 0.72, 0.032, 0.014, mat_idx=0)

    for sx in [-1.0, 1.0]:
        lx = sx * 0.145
        add_beam_strut(bm, (lx, -1.960, 0.218), (lx, y_car - 0.010, z_car), 0.0050, 0.0050, mat_idx=1)

        hx = sx * 0.085
        add_hydraulic_cylinder(
            bm, (hx, -1.960, 0.218), (hx, y_car + 0.005, z_car),
            r_barrel=0.0090, r_rod=0.0054, barrel_frac=0.48,
            mat_barrel=0, mat_collar=2, mat_rod=1,
        )

        x_in = sx * 0.205
        x_out = sx * (0.365 + spread_m)
        add_beam_strut(bm, (sx * 0.14, y_car + 0.012, z_car - 0.002), (x_out, y_car + 0.012, z_car - 0.002), 0.0042, 0.0042, mat_idx=1)
        add_hydraulic_cylinder(
            bm, (x_in, y_car - 0.012, z_car - 0.002), (x_out, y_car - 0.012, z_car - 0.002),
            r_barrel=0.0074, r_rod=0.0042, barrel_frac=0.46,
            mat_barrel=0, mat_collar=2, mat_rod=1,
        )

        ux = sx * 0.265
        p_upper = Vector((ux, -2.172, 0.302))
        p_lower = M_c @ Vector((ux, -2.445 + FWD_STROKE_M, 0.1790 + DROP_LR_M + C_STOW_UP_M + 0.003))
        if fwd_m >= 0.140:
            add_hydraulic_cylinder(bm, p_upper, p_lower, r_barrel=0.0056, r_rod=0.0035, barrel_frac=0.45, mat_barrel=0, mat_collar=2, mat_rod=1)
        else:
            p_stowed_fore = Vector((ux, -2.165, 0.228))
            add_hydraulic_cylinder(bm, (ux, -2.010, 0.230), p_stowed_fore, r_barrel=0.0056, r_rod=0.0035, barrel_frac=0.52, mat_barrel=0, mat_collar=2, mat_rod=1)

    return finalize_mesh_obj("etk800_ev_splitter_F_mech_mesh", bm, mat_list, mats, sharp_deg=36.0)


# ---------------------------------------------------------------------------
# 5. Active Front Center & Side Intake Louver Flaps (Cohesive Carbon/Gloss)
# ---------------------------------------------------------------------------

def _add_curved_louver_blade(bm, x_lo, x_hi, y_fn, z_center, chord_h, thick_t, tilt_rad, mat_blade=0, mat_accent=1, nx=12):
    ny = 4
    cos_a = math.cos(tilt_rad)
    sin_a = math.sin(tilt_rad)
    top_g, bot_g = [], []
    for ix in range(nx + 1):
        tx = ix / float(nx)
        x = x_lo + (x_hi - x_lo) * tx
        yc = y_fn(x)
        r_t, r_b = [], []
        for iv in range(ny + 1):
            v = -0.5 + (iv / float(ny))
            dz_loc = v * chord_h
            dt_loc = 0.5 * thick_t * (0.65 + 0.35 * math.cos(v * math.pi))
            yf_w = yc - dt_loc * cos_a - dz_loc * sin_a
            zf_w = z_center - dt_loc * sin_a + dz_loc * cos_a
            yb_w = yc + dt_loc * cos_a - dz_loc * sin_a
            zb_w = z_center + dt_loc * sin_a + dz_loc * cos_a
            r_t.append(bm.verts.new((x, yf_w, zf_w)))
            r_b.append(bm.verts.new((x, yb_w, zb_w)))
        top_g.append(r_t)
        bot_g.append(r_b)

    for ix in range(nx):
        for iv in range(ny):
            bm.faces.new((top_g[ix][iv], top_g[ix + 1][iv], top_g[ix + 1][iv + 1], top_g[ix][iv + 1])).material_index = mat_blade
            bm.faces.new((bot_g[ix][iv], bot_g[ix][iv + 1], bot_g[ix + 1][iv + 1], bot_g[ix + 1][iv])).material_index = mat_blade
    for iv in range(ny):
        bm.faces.new((top_g[0][iv], top_g[0][iv + 1], bot_g[0][iv + 1], bot_g[0][iv])).material_index = mat_blade
        bm.faces.new((top_g[nx][iv], bot_g[nx][iv], bot_g[nx][iv + 1], top_g[nx][iv + 1])).material_index = mat_blade
    for ix in range(nx):
        bm.faces.new((top_g[ix][0], bot_g[ix][0], bot_g[ix + 1][0], top_g[ix + 1][0])).material_index = mat_accent
        bm.faces.new((top_g[ix][ny], top_g[ix + 1][ny], bot_g[ix + 1][ny], bot_g[ix][ny])).material_index = mat_blade


def build_front_flaps_C_obj(mats, flap_deg=0.0):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_satin_chrome",  # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm = bmesh.new()
    y_fn_upper = lambda x: -2.212 + 0.032 * ((x / 0.232) ** 2)
    y_fn_lower = lambda x: -2.192 + 0.030 * ((x / 0.232) ** 2)
    ang = math.radians(flap_deg)

    _add_curved_louver_blade(bm, -0.228, 0.228, y_fn_upper, 0.362, chord_h=0.035, thick_t=0.0095, tilt_rad=ang, mat_blade=0, mat_accent=1, nx=14)
    _add_curved_louver_blade(bm, -0.228, 0.228, y_fn_lower, 0.323, chord_h=0.035, thick_t=0.0095, tilt_rad=ang, mat_blade=0, mat_accent=0, nx=14)

    base3d.bm_add_box(bm, 0.0, -2.208, 0.343, 0.012, 0.010, 0.068, mat_idx=3)
    for sx in [-1.0, 1.0]:
        px = sx * 0.228
        for zc, yfn in [(0.362, y_fn_upper), (0.323, y_fn_lower)]:
            base3d.bm_add_tube(bm, [(px - sx * 0.006, yfn(px), zc), (px + sx * 0.006, yfn(px), zc)], 0.0038, segs=10, mat_idx=3)
    add_hydraulic_cylinder(bm, (0.012, -2.204, 0.372), (0.012, -2.212 - 0.014 * math.sin(ang), 0.325), r_barrel=0.0046, r_rod=0.0028, barrel_frac=0.48, mat_barrel=3, mat_collar=1, mat_rod=2)

    return finalize_mesh_obj("etk800_ev_front_flaps_C_mesh", bm, mat_list, mats, sharp_deg=34.0)


def build_front_flaps_side_obj(name, side_sign, mats, flap_deg=0.0, forward_pop_m=0.0):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_satin_chrome",  # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm = bmesh.new()
    x0, x1 = sorted([side_sign * 0.624, side_sign * 0.742])
    y_fn_hi = lambda x: (-1.970 + 0.044 * ((abs(x) - 0.624) / 0.118)) - forward_pop_m
    y_fn_lo = lambda x: (-1.956 + 0.044 * ((abs(x) - 0.624) / 0.118)) - forward_pop_m
    ang = math.radians(flap_deg)

    _add_curved_louver_blade(bm, x0, x1, y_fn_hi, 0.440, chord_h=0.032, thick_t=0.0090, tilt_rad=ang, mat_blade=0, mat_accent=1, nx=8)
    _add_curved_louver_blade(bm, x0, x1, y_fn_lo, 0.402, chord_h=0.030, thick_t=0.0090, tilt_rad=ang, mat_blade=0, mat_accent=0, nx=8)

    xm = 0.5 * (x0 + x1)
    for zc, yfn in [(0.440, y_fn_hi), (0.402, y_fn_lo)]:
        add_beam_strut(bm, (xm, yfn(xm) + 0.006, zc), (xm, yfn(xm) + 0.020 + forward_pop_m, zc), 0.0032, 0.0032, mat_idx=2 if forward_pop_m > 0.004 else 3)
    base3d.bm_add_box(bm, xm, y_fn_hi(xm) + 0.005, 0.421, 0.011, 0.010, 0.050, mat_idx=3)

    return finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)


# ---------------------------------------------------------------------------
# 6. Dynamic Pose Updater & BVHTree Overlap Verification
# ---------------------------------------------------------------------------

def set_front_aero_pose(
    sp_C, sp_L, sp_R, fin_L, fin_R, mech_obj, flap_C, flap_L, flap_R, mats,
    fwd_m, spread_m, lr_drop_m, c_drop_m, fold_deg, pitch_deg, flap_C_deg, flap_side_deg, side_pop_m,
    uflap_L=None, uflap_R=None, uflap_deg_L=0.0, uflap_deg_R=0.0
):
    pivot_dep = FRONT_SPLIT_PIVOT
    rot_pitch = Matrix.Rotation(+math.radians(pitch_deg), 4, "X")

    sp_C.matrix_world = (
        Matrix.Translation(pivot_dep)
        @ rot_pitch
        @ Matrix.Translation(Vector((0.0, -fwd_m, -c_drop_m)) - pivot_dep)
    )
    sp_L.matrix_world = (
        Matrix.Translation(pivot_dep)
        @ rot_pitch
        @ Matrix.Translation(Vector((-spread_m, -fwd_m, -lr_drop_m)) - pivot_dep)
    )
    sp_R.matrix_world = (
        Matrix.Translation(pivot_dep)
        @ rot_pitch
        @ Matrix.Translation(Vector((+spread_m, -fwd_m, -lr_drop_m)) - pivot_dep)
    )

    # Single-axis interlock on upright front endplates: fold inward (-sx*fold_deg around Y) OR pitch (+pitch_deg around X)!
    for fin_obj, sx in [(fin_L, -1.0), (fin_R, +1.0)]:
        rp = Vector(fin_obj["rest_pivot"])
        if fold_deg > 0.5:
            ang_fold = -sx * math.radians(fold_deg)
            fin_obj.matrix_world = (
                Matrix.Translation(rp + Vector((sx * spread_m, -fwd_m, -lr_drop_m)))
                @ Matrix.Rotation(ang_fold, 4, "Y")
            )
        else:
            fin_obj.matrix_world = (
                Matrix.Translation(pivot_dep)
                @ rot_pitch
                @ Matrix.Translation(rp + Vector((sx * spread_m, -fwd_m, -lr_drop_m)) - pivot_dep)
            )

    # Deployable active front upper wing flaps ride with L/R splitter blades and pitch around local +X hinge
    cp, sp = math.cos(math.radians(pitch_deg)), math.sin(math.radians(pitch_deg))
    for uobj, sx, udeg in [(uflap_L, -1.0, uflap_deg_L), (uflap_R, +1.0, uflap_deg_R)]:
        if uobj is None:
            continue
        rp = Vector(uobj["rest_pivot"])
        vy = rp.y - pivot_dep.y
        vz = rp.z - pivot_dep.z
        py_rot = pivot_dep.y + (vy * cp - vz * sp)
        pz_rot = pivot_dep.z + (vy * sp + vz * cp)
        pos_w = Vector((rp.x + sx * spread_m, py_rot - fwd_m, pz_rot - lr_drop_m))
        uobj.matrix_world = Matrix.Translation(pos_w) @ Matrix.Rotation(+math.radians(pitch_deg + udeg), 4, "X")

    for old_obj in [mech_obj, flap_C, flap_L, flap_R]:
        old_me = old_obj.data
        bpy.data.objects.remove(old_obj, do_unlink=True)
        bpy.data.meshes.remove(old_me)

    new_mech = build_splitter_mech_obj(mats, fwd_m, spread_m, lr_drop_m, c_drop_m, pitch_deg)
    new_fC = build_front_flaps_C_obj(mats, flap_deg=flap_C_deg)
    new_fL = build_front_flaps_side_obj("etk800_ev_front_flaps_L_mesh", -1.0, mats, flap_deg=flap_side_deg, forward_pop_m=side_pop_m)
    new_fR = build_front_flaps_side_obj("etk800_ev_front_flaps_R_mesh", +1.0, mats, flap_deg=flap_side_deg, forward_pop_m=side_pop_m)
    return new_mech, new_fC, new_fL, new_fR


def build_ref_bvh_trees(van, ev_meshes):
    trees = {}
    for nm, (pts, by_mat) in list(van.items()) + list(ev_meshes.items()):
        if nm in ("etk800_headlight_L", "etk800_headlight_R", "etk800_hood_sport"):
            continue
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        for tris in by_mat.values():
            for i0, i1, i2 in tris:
                if nm == "etk800_body_sedan":
                    ym = (pts[i0][1] + pts[i1][1] + pts[i2][1]) / 3.0
                    if ym > -1.20:
                        continue
                try:
                    bm.faces.new((vl[i0], vl[i1], vl[i2]))
                except ValueError:
                    pass
        if len(bm.faces) > 0:
            trees[nm] = BVHTree.FromBMesh(bm)
        bm.free()
    return trees


def _eval_obj_bvh(deps, obj):
    eo = obj.evaluated_get(deps)
    me = eo.to_mesh()
    me.transform(obj.matrix_world)
    min_z = min((v.co.z for v in me.vertices), default=999.0)
    min_y = min((v.co.y for v in me.vertices), default=999.0)
    bm = bmesh.new()
    bm.from_mesh(me)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    eo.to_mesh_clear()
    return tree, min_z, min_y


def check_front_stage_bvh(label, objs_to_check, ref_trees, tray_obj=None, moving_objs=(), extra_pairs=()):
    deps = bpy.context.evaluated_depsgraph_get()
    total_hits = 0
    self_hits = 0
    min_z = 999.0
    min_y = 999.0
    ev_trees = {}
    for obj in objs_to_check:
        ev_tree, oz, oy = _eval_obj_bvh(deps, obj)
        ev_trees[obj.name] = ev_tree
        min_z = min(min_z, oz)
        min_y = min(min_y, oy)
        for rname, rtree in ref_trees.items():
            ov = ev_tree.overlap(rtree)
            if ov:
                print(f"  WARN [{label}] {obj.name} overlaps {rname}: {len(ov)} tris")
                total_hits += len(ov)
    if tray_obj is not None and tray_obj.name in ev_trees:
        tray_tree = ev_trees[tray_obj.name]
        for mobj in moving_objs:
            mtree = ev_trees.get(mobj.name)
            if mtree is None:
                continue
            ov = tray_tree.overlap(mtree)
            if ov:
                if "mech" in mobj.name:
                    print(f"  INFO [{label}] {tray_obj.name} piston-clevis socket contact {mobj.name}: {len(ov)} tris")
                else:
                    print(f"  WARN [{label}] {tray_obj.name} overlaps moving {mobj.name}: {len(ov)} tris")
                    self_hits += len(ov)
    for oa, ob in extra_pairs:
        ta, tb = ev_trees.get(oa.name), ev_trees.get(ob.name)
        if ta is not None and tb is not None:
            ov = ta.overlap(tb)
            if ov:
                print(f"  WARN [{label}] {oa.name} overlaps {ob.name}: {len(ov)} tris")
                self_hits += len(ov)
    print(f"FRONT_STAGE_BVH [{label}]: overlaps={total_hits} self_overlaps={self_hits} minZ={min_z:.4f} minY={min_y:.4f}")
    return total_hits + self_hits, min_z, min_y


# ---------------------------------------------------------------------------
# 7. Front Vehicle Showroom Context & Cycles CPU Rendering
# ---------------------------------------------------------------------------

def build_front_car_context(van, ev_meshes, mats):
    body_mat = mats["etk800_extra"]

    trim_mat = bpy.data.materials.new("_ctx_black_trim")
    if trim_mat.node_tree is None and hasattr(trim_mat, "use_nodes"):
        trim_mat.use_nodes = True
    b1 = trim_mat.node_tree.nodes.get("Principled BSDF")
    b1.inputs["Base Color"].default_value = (0.025, 0.027, 0.030, 1.0)
    b1.inputs["Roughness"].default_value = 0.55

    grille_hex_mat = bpy.data.materials.new("_ctx_grille_hex")
    if grille_hex_mat.node_tree is None and hasattr(grille_hex_mat, "use_nodes"):
        grille_hex_mat.use_nodes = True
    bg = grille_hex_mat.node_tree.nodes.get("Principled BSDF")
    bg.inputs["Base Color"].default_value = (0.012, 0.013, 0.016, 1.0)
    bg.inputs["Roughness"].default_value = 0.65

    hl_lens_mat = bpy.data.materials.new("_ctx_hl_lens")
    if hl_lens_mat.node_tree is None and hasattr(hl_lens_mat, "use_nodes"):
        hl_lens_mat.use_nodes = True
    bh = hl_lens_mat.node_tree.nodes.get("Principled BSDF")
    bh.inputs["Base Color"].default_value = (0.06, 0.07, 0.08, 1.0)
    bh.inputs["Metallic"].default_value = 0.45
    bh.inputs["Roughness"].default_value = 0.06

    hl_drl_mat = bpy.data.materials.new("_ctx_hl_drl")
    if hl_drl_mat.node_tree is None and hasattr(hl_drl_mat, "use_nodes"):
        hl_drl_mat.use_nodes = True
    bd = hl_drl_mat.node_tree.nodes.get("Principled BSDF")
    bd.inputs["Base Color"].default_value = (0.90, 0.96, 1.0, 1.0)
    if "Emission Color" in bd.inputs:
        bd.inputs["Emission Color"].default_value = (0.85, 0.95, 1.0, 1.0)
        bd.inputs["Emission Strength"].default_value = 3.2

    ctx_specs = [
        ("etk800_body_sedan", -0.50, None),
        ("etk800_hood_sport", None, None),
        ("etk800_fender_L_sport", None, body_mat),
        ("etk800_fender_R_sport", None, body_mat),
        ("etk800_bumper_F_sport", None, None),
        ("etk800_bumper_F_sport_brakeduct_L", None, trim_mat),
        ("etk800_bumper_F_sport_brakeduct_R", None, trim_mat),
        ("etk800_headlight_L", None, None),
        ("etk800_headlight_R", None, None),
    ]
    objs = []
    for nm, ymax, fixed_mat in ctx_specs:
        if nm not in van:
            continue
        pts, by_mat = van[nm]
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        used_mats = []
        for mk, tris in by_mat.items():
            if fixed_mat is not None:
                m_obj = fixed_mat
            elif "grille_hex" in mk:
                m_obj = grille_hex_mat
            elif "runninglight" in mk:
                m_obj = hl_drl_mat
            elif "headlight" in mk or "lights" in mk or "signal" in mk:
                m_obj = hl_lens_mat
            elif "extra" in mk or nm in ("etk800_hood_sport",):
                m_obj = trim_mat if "grille" in mk else body_mat
            else:
                m_obj = trim_mat if "bumper" in nm else body_mat
            if m_obj not in used_mats:
                used_mats.append(m_obj)
            midx = used_mats.index(m_obj)
            for i0, i1, i2 in tris:
                if ymax is not None and (pts[i0][1] + pts[i1][1] + pts[i2][1]) / 3.0 > ymax:
                    continue
                try:
                    f = bm.faces.new((vl[i0], vl[i1], vl[i2]))
                    f.material_index = midx
                    f.smooth = True
                except ValueError:
                    pass
        me = bpy.data.meshes.new(f"_ctx_{nm}")
        bm.to_mesh(me)
        bm.free()
        for m in used_mats:
            me.materials.append(m)
        obj = bpy.data.objects.new(f"_ctx_{nm}", me)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)

    for ev_name in ["etk800_ev_grille_F_wide_gloss", "etk800_ev_undertray_F"]:
        if ev_name not in ev_meshes:
            continue
        pts, by_mat = ev_meshes[ev_name]
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        used_mats = []
        for mk, tris in by_mat.items():
            clean_mk = mk.replace("-material", "")
            m_obj = mats.get(clean_mk, trim_mat)
            if m_obj not in used_mats:
                used_mats.append(m_obj)
            midx = used_mats.index(m_obj)
            for i0, i1, i2 in tris:
                try:
                    f = bm.faces.new((vl[i0], vl[i1], vl[i2]))
                    f.material_index = midx
                    f.smooth = True
                except ValueError:
                    pass
        me = bpy.data.meshes.new(f"_ctx_{ev_name}")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        for m in used_mats:
            me.materials.append(m)
        obj = bpy.data.objects.new(f"_ctx_{ev_name}", me)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)
    return objs


def setup_front_studio():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 800
    sc.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("FrontAeroStudioWorld")
    if world.node_tree is None and hasattr(world, "use_nodes"):
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.16, 0.19, 1.0)
    bg.inputs["Strength"].default_value = 1.55
    sc.world = world

    bm_fl = bmesh.new()
    base3d.bm_add_box(bm_fl, 0.0, -2.0, -0.005, 8.0, 8.0, 0.010, mat_idx=0)
    fl_mat = bpy.data.materials.new("_ctx_studio_floor")
    if fl_mat.node_tree is None and hasattr(fl_mat, "use_nodes"):
        fl_mat.use_nodes = True
    bf = fl_mat.node_tree.nodes.get("Principled BSDF")
    bf.inputs["Base Color"].default_value = (0.045, 0.048, 0.052, 1.0)
    bf.inputs["Roughness"].default_value = 0.42
    fl_me = bpy.data.meshes.new("_ctx_floor")
    bm_fl.to_mesh(fl_me)
    bm_fl.free()
    fl_me.materials.append(fl_mat)
    fl_obj = bpy.data.objects.new("_ctx_floor", fl_me)
    sc.collection.objects.link(fl_obj)

    for lname, loc, eng in [
        ("Key_FrontLeft", (-1.9, -4.0, 1.9), 820),
        ("Fill_FrontRight", (2.1, -3.6, 1.2), 560),
        ("Low_Splitter", (0.35, -3.4, 0.14), 480),
        ("Rim_Top", (0.0, -1.6, 2.5), 420),
    ]:
        ld = bpy.data.lights.new(lname, type="POINT")
        ld.energy = eng
        ld.shadow_soft_size = 0.55
        lo = bpy.data.objects.new(lname, ld)
        lo.location = loc
        sc.collection.objects.link(lo)


def render_cam(out_png, cam_pos, target_pos, lens=40.0):
    cam_data = bpy.data.cameras.new("_front_cam")
    cam_data.lens = lens
    cam_obj = bpy.data.objects.new("_front_cam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(cam_pos)
    cam_obj.rotation_euler = (Vector(target_pos) - Vector(cam_pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(cam_obj, do_unlink=True)
    bpy.data.cameras.remove(cam_data)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    base3d.clear_scene()

    tex_paths = ensure_carbon_pbr_textures()
    mats = make_aero_materials(tex_paths)

    van = base3d.load_vanilla_meshes([
        "etk800_bumper_F_sport",
        "etk800_bumper_F_sport_brakeduct_L",
        "etk800_bumper_F_sport_brakeduct_R",
        "etk800_fender_L_sport",
        "etk800_fender_R_sport",
        "etk800_headlight_L",
        "etk800_headlight_R",
        "etk800_hood_sport",
        "etk800_body_sedan",
    ])
    ev_meshes = load_collada_meshes(EXT_DAE_PATH, ["etk800_ev_grille_F_wide_gloss", "etk800_ev_undertray_F"])

    bumper_bvh = build_bumper_bvh(van)
    tray = build_front_aero_tray(mats, bumper_bvh=bumper_bvh)
    sp_C = build_splitter_blade("etk800_ev_splitter_F_C_mesh", -SPLITTER_C_HALF_W, SPLITTER_C_HALF_W, True, mats, side_sign=0.0)
    sp_L = build_splitter_blade("etk800_ev_splitter_F_L_mesh", -SPLITTER_LR_MAX_DEP_X, -SPLITTER_LR_MIN_DEP_X, False, mats, side_sign=-1.0)
    sp_R = build_splitter_blade("etk800_ev_splitter_F_R_mesh", SPLITTER_LR_MIN_DEP_X, SPLITTER_LR_MAX_DEP_X, False, mats, side_sign=+1.0)
    fin_L = build_splitter_corner_fin("etk800_ev_splitter_fin_F_L_mesh", -1.0, mats)
    fin_R = build_splitter_corner_fin("etk800_ev_splitter_fin_F_R_mesh", +1.0, mats)
    uflap_L = build_front_upper_wing_flap("etk800_ev_front_wing_flap_L_mesh", -1.0, mats)
    uflap_R = build_front_upper_wing_flap("etk800_ev_front_wing_flap_R_mesh", +1.0, mats)
    mech = build_splitter_mech_obj(mats, 0.0, 0.0, 0.0, 0.0, 0.0)
    flap_C = build_front_flaps_C_obj(mats, flap_deg=0.0)
    flap_L = build_front_flaps_side_obj("etk800_ev_front_flaps_L_mesh", -1.0, mats, flap_deg=0.0, forward_pop_m=0.0)
    flap_R = build_front_flaps_side_obj("etk800_ev_front_flaps_R_mesh", +1.0, mats, flap_deg=0.0, forward_pop_m=0.0)

    ref_trees = build_ref_bvh_trees(van, ev_meshes)
    chk_pairs = ((uflap_L, sp_L), (uflap_R, sp_R))

    # Fold fins inward 90° for Stage 0 stowed rest pose check
    mech, flap_C, flap_L, flap_R = set_front_aero_pose(
        sp_C, sp_L, sp_R, fin_L, fin_R, mech, flap_C, flap_L, flap_R, mats,
        0.0, 0.0, 0.0, 0.0, fold_deg=90.0, pitch_deg=0.0, flap_C_deg=0.0, flap_side_deg=0.0, side_pop_m=0.0,
        uflap_L=uflap_L, uflap_R=uflap_R, uflap_deg_L=0.0, uflap_deg_R=0.0,
    )
    aero_objs = [tray, sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech, flap_C, flap_L, flap_R]
    h0, z0, y0 = check_front_stage_bvh(
        "Stage0_Closed", aero_objs, ref_trees, tray_obj=tray,
        moving_objs=(sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech), extra_pairs=chk_pairs,
    )
    base3d.export_objects_collada_141(aero_objs, os.path.join(OUT_DIR, "etk800_ev_active_front_aero_hq.dae"))

    build_front_car_context(van, ev_meshes, mats)
    setup_front_studio()

    cam_hero = (-1.68, -4.08, 0.65)
    tgt_hero = (-0.02, -2.22, 0.28)
    cam_corner = (-1.75, -3.55, 0.55)
    tgt_corner = (-0.45, -2.05, 0.24)

    render_cam(os.path.join(OUT_DIR, "preview_F_01_closed_flush.png"), cam_hero, tgt_hero, lens=36.0)
    render_cam(os.path.join(OUT_DIR, "preview_F_07_corner_closed.png"), cam_corner, tgt_corner, lens=45.0)

    mech, flap_C, flap_L, flap_R = set_front_aero_pose(
        sp_C, sp_L, sp_R, fin_L, fin_R, mech, flap_C, flap_L, flap_R, mats,
        fwd_m=0.5 * FWD_STROKE_M, spread_m=0.5 * SPREAD_M, lr_drop_m=DROP_LR_M, c_drop_m=DROP_LR_M + C_STOW_UP_M,
        fold_deg=90.0, pitch_deg=0.0, flap_C_deg=10.0, flap_side_deg=10.0, side_pop_m=0.004,
        uflap_L=uflap_L, uflap_R=uflap_R, uflap_deg_L=0.0, uflap_deg_R=0.0,
    )
    h05, z05, y05 = check_front_stage_bvh(
        "Stage05_MidSlide", [tray, sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech, flap_C, flap_L, flap_R],
        ref_trees, tray_obj=tray, moving_objs=(sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech), extra_pairs=chk_pairs,
    )

    mech, flap_C, flap_L, flap_R = set_front_aero_pose(
        sp_C, sp_L, sp_R, fin_L, fin_R, mech, flap_C, flap_L, flap_R, mats,
        fwd_m=0.48 * FWD_STROKE_M, spread_m=0.0, lr_drop_m=DROP_LR_M, c_drop_m=DROP_LR_M,
        fold_deg=90.0, pitch_deg=0.0, flap_C_deg=15.0, flap_side_deg=12.0, side_pop_m=0.005,
        uflap_L=uflap_L, uflap_R=uflap_R, uflap_deg_L=0.0, uflap_deg_R=0.0,
    )
    h1, z1, y1 = check_front_stage_bvh(
        "Stage1_LiftOnly", [tray, sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech, flap_C, flap_L, flap_R],
        ref_trees, tray_obj=tray, moving_objs=(sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech), extra_pairs=chk_pairs,
    )
    render_cam(os.path.join(OUT_DIR, "preview_F_02_stage1_cruise.png"), cam_hero, tgt_hero, lens=36.0)

    mech, flap_C, flap_L, flap_R = set_front_aero_pose(
        sp_C, sp_L, sp_R, fin_L, fin_R, mech, flap_C, flap_L, flap_R, mats,
        fwd_m=0.92 * FWD_STROKE_M, spread_m=SPREAD_M, lr_drop_m=DROP_LR_M, c_drop_m=DROP_LR_M + C_STOW_UP_M,
        fold_deg=90.0, pitch_deg=0.0, flap_C_deg=26.0, flap_side_deg=24.0, side_pop_m=0.010,
        uflap_L=uflap_L, uflap_R=uflap_R, uflap_deg_L=22.0, uflap_deg_R=22.0,
    )
    h2, z2, y2 = check_front_stage_bvh(
        "Stage2_Widen", [tray, sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech, flap_C, flap_L, flap_R],
        ref_trees, tray_obj=tray, moving_objs=(sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech), extra_pairs=chk_pairs,
    )

    mech, flap_C, flap_L, flap_R = set_front_aero_pose(
        sp_C, sp_L, sp_R, fin_L, fin_R, mech, flap_C, flap_L, flap_R, mats,
        fwd_m=FWD_STROKE_M, spread_m=SPREAD_M, lr_drop_m=DROP_LR_M, c_drop_m=DROP_LR_M + C_STOW_UP_M,
        fold_deg=0.0, pitch_deg=0.0, flap_C_deg=40.0, flap_side_deg=42.0, side_pop_m=0.018,
        uflap_L=uflap_L, uflap_R=uflap_R, uflap_deg_L=36.0, uflap_deg_R=36.0,
    )
    h3, z3, y3 = check_front_stage_bvh(
        "Stage3_Sport", [tray, sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech, flap_C, flap_L, flap_R],
        ref_trees, tray_obj=tray, moving_objs=(sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech), extra_pairs=chk_pairs,
    )
    render_cam(os.path.join(OUT_DIR, "preview_F_03_stage3_full_sport.png"), cam_hero, tgt_hero, lens=36.0)
    render_cam(os.path.join(OUT_DIR, "preview_F_06_corner_gap_check.png"), cam_corner, tgt_corner, lens=45.0)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "etk800_ev_active_front_aero_hq.blend"))

    mech, flap_C, flap_L, flap_R = set_front_aero_pose(
        sp_C, sp_L, sp_R, fin_L, fin_R, mech, flap_C, flap_L, flap_R, mats,
        fwd_m=FWD_STROKE_M, spread_m=SPREAD_M, lr_drop_m=DROP_LR_M, c_drop_m=DROP_LR_M + C_STOW_UP_M,
        fold_deg=0.0, pitch_deg=1.5, flap_C_deg=52.0, flap_side_deg=50.0, side_pop_m=0.022,
        uflap_L=uflap_L, uflap_R=uflap_R, uflap_deg_L=38.0, uflap_deg_R=38.0,
    )
    h4, z4, y4 = check_front_stage_bvh(
        "Stage4_Airbrake", [tray, sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech, flap_C, flap_L, flap_R],
        ref_trees, tray_obj=tray, moving_objs=(sp_C, sp_L, sp_R, fin_L, fin_R, uflap_L, uflap_R, mech), extra_pairs=chk_pairs,
    )
    render_cam(os.path.join(OUT_DIR, "preview_F_04_stage4_airbrake.png"), (-1.50, -3.65, 0.36), (0.05, -2.24, 0.28), lens=38.0)

    mech, flap_C, flap_L, flap_R = set_front_aero_pose(
        sp_C, sp_L, sp_R, fin_L, fin_R, mech, flap_C, flap_L, flap_R, mats,
        fwd_m=FWD_STROKE_M, spread_m=SPREAD_M, lr_drop_m=DROP_LR_M, c_drop_m=DROP_LR_M + C_STOW_UP_M,
        fold_deg=0.0, pitch_deg=0.0, flap_C_deg=40.0, flap_side_deg=42.0, side_pop_m=0.018,
        uflap_L=uflap_L, uflap_R=uflap_R, uflap_deg_L=36.0, uflap_deg_R=36.0,
    )
    render_cam(os.path.join(OUT_DIR, "preview_F_05_mechanism_closeup.png"), (-1.18, -3.28, 0.42), (-0.32, -2.24, 0.24), lens=40.0)

    print(f"FRONT_AERO_HQ_DONE: overlaps={(h0, h05, h1, h2, h3, h4)} minZ={(z0, z1, z2, z3, z4)}")


if __name__ == "__main__":
    main()
