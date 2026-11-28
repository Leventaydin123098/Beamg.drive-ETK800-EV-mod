import math
import os
import struct
import sys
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

OUT_DIR = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\assets\blender\active_rear_aero_hq"
TEX_DIR = os.path.join(OUT_DIR, "textures")

# Larger, Rearward-Shifted Flush Transforming Rear Wing & 4-Bar Swing-Arm Geometry
BAY_HALF_W = 0.545
SPREAD_M = 0.295
WING_C_HALF_W = 0.2945
CENTER_STOW_DROP = 0.026

REAR_WING_PIVOT = Vector((0.0, 1.96712, 0.97570))
REAR_DIFF_PIVOT = Vector((0.0, 2.185, 0.240))
REAR_ARM_X = 0.225
REAR_ARM_Y_FRONT = 2.138
REAR_ARM_Y_REAR = 2.198
REAR_ARM_LEN = 0.172


def y_front(x):
    t = max(-1.0, min(1.0, abs(x) / BAY_HALF_W))
    return 1.930 + 0.022 * (t * t)


def y_back(x):
    t = max(-1.0, min(1.0, abs(x) / BAY_HALF_W))
    return 2.222 - 0.070 * (t * t)


def outer_arc_taper(ax, x_limit):
    dx = max(0.0, ax - (x_limit - 0.024))
    u = min(1.0, dx / 0.024)
    return 0.015 * (u * u)


# ---------------------------------------------------------------------------
# Procedural 1024x1024 2x2 Twill Carbon PBR Textures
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


def generate_carbon_pbr_textures():
    """Generate 1024x1024 2x2 twill carbon fiber albedo, normal, and roughness maps."""
    os.makedirs(TEX_DIR, exist_ok=True)
    size = 1024
    u = np.linspace(0.0, 64.0, size, endpoint=False, dtype=np.float32)[None, :]
    v = np.linspace(0.0, 64.0, size, endpoint=False, dtype=np.float32)[:, None]

    iu = np.floor(u).astype(np.int32)
    iv = np.floor(v).astype(np.int32)
    fu = (u - iu) * math.pi
    fv = (v - iv) * math.pi

    twill_phase = (iu + iv) & 3
    warp_on_top = twill_phase < 2

    warp_h = np.sin(fu) * (0.35 + 0.65 * np.sin(fv * 0.5 + 0.25 * math.pi))
    weft_h = np.sin(fv) * (0.35 + 0.65 * np.sin(fu * 0.5 + 0.25 * math.pi))
    height = np.where(warp_on_top, 0.55 + 0.45 * warp_h, 0.45 * weft_h)

    base_val = np.where(warp_on_top, 20.0 + 16.0 * warp_h, 9.0 + 10.0 * weft_h)
    col_u8 = np.clip(base_val, 6, 42).astype(np.uint8)
    col_img = np.stack([col_u8, col_u8 + 1, col_u8 + 3, np.full_like(col_u8, 255)], axis=-1)
    c_b_path = os.path.join(TEX_DIR, "etk800_ev_carbon_b.color.png")
    write_png_rgba(c_b_path, col_img)

    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    strength = 0.48
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(nx)
    inv_l = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    n_img = np.empty((size, size, 4), dtype=np.uint8)
    n_img[:, :, 0] = np.clip((nx * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    n_img[:, :, 1] = np.clip((ny * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    n_img[:, :, 2] = np.clip((nz * inv_l * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    n_img[:, :, 3] = 255
    c_n_path = os.path.join(TEX_DIR, "etk800_ev_carbon_n.normal.png")
    write_png_rgba(c_n_path, n_img)

    rough = np.where(warp_on_top, 0.34 + 0.06 * (1.0 - warp_h), 0.42 + 0.06 * (1.0 - weft_h))
    r_u8 = np.clip(rough * 255.0, 86, 124).astype(np.uint8)
    r_img = np.stack([r_u8, r_u8, r_u8, np.full_like(r_u8, 255)], axis=-1)
    c_r_path = os.path.join(TEX_DIR, "etk800_ev_carbon_r.data.png")
    write_png_rgba(c_r_path, r_img)

    return {"carbon_b": c_b_path, "carbon_n": c_n_path, "carbon_r": c_r_path}


# ---------------------------------------------------------------------------
# Cycles Materials & Trunk Surface + UV Samplers
# ---------------------------------------------------------------------------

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
            nmap.inputs["Strength"].default_value = 0.38
            nt.links.new(tn.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

            img_r = bpy.data.images.load(tex_paths["carbon_r"])
            img_r.colorspace_settings.name = "Non-Color"
            tr = nt.nodes.new("ShaderNodeTexImage")
            tr.image = img_r
            nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])

        mats[mname] = mat
    return mats


def _barycentric_uv(p, a, b, c, uv_a, uv_b, uv_c):
    v0 = b - a
    v1 = c - a
    v2 = p - a
    d00 = v0.dot(v0)
    d01 = v0.dot(v1)
    d11 = v1.dot(v1)
    d20 = v2.dot(v0)
    d21 = v2.dot(v1)
    denom = d00 * d11 - d01 * d01
    if abs(denom) < 1e-12:
        return uv_a
    v_w = (d11 * d20 - d01 * d21) / denom
    w_w = (d00 * d21 - d01 * d20) / denom
    u_w = 1.0 - v_w - w_w
    return (
        u_w * uv_a[0] + v_w * uv_b[0] + w_w * uv_c[0],
        u_w * uv_a[1] + v_w * uv_b[1] + w_w * uv_c[1],
    )


def make_trunk_surface_and_uv_samplers(trunk_pts, trunk_by_mat_uvs):
    """Build outer/inner BVHTrees and barycentric UV0+UV1 samplers matching vanilla etk800_trunk_sedan."""
    def make_tree(mat_key, track_tris=False):
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in trunk_pts]
        bm.verts.ensure_lookup_table()
        tri_records = []
        for (i0, i1, i2), u0, u1 in trunk_by_mat_uvs.get(mat_key, []):
            try:
                f = bm.faces.new((vl[i0], vl[i1], vl[i2]))
                if track_tris:
                    tri_records.append((
                        Vector(trunk_pts[i0]), Vector(trunk_pts[i1]), Vector(trunk_pts[i2]),
                        u0, u1, f,
                    ))
            except ValueError:
                pass
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.faces.ensure_lookup_table()
        tree = BVHTree.FromBMesh(bm)
        # Map BVHTree face index -> UV tuple
        idx_map = {}
        if track_tris:
            for va, vb, vc, u0, u1, face_obj in tri_records:
                if face_obj.is_valid:
                    idx_map[face_obj.index] = (va, vb, vc, u0, u1)
        bm.free()
        return tree, idx_map

    outer_tree, outer_uv_map = make_tree("etk800_extra-material", track_tris=True)
    inner_tree, _ = make_tree("etk800-material", track_tris=False)

    def sample_z(x, y):
        loc, _nrm, _idx, _dist = outer_tree.ray_cast((x, y, 1.50), (0.0, 0.0, -1.0), 1.0)
        if loc is not None:
            return loc.z
        tx = x / 0.57
        ty = (y - 2.07) / 0.14
        return 1.035 - 0.015 * (tx * tx) - 0.012 * ty + 0.008 * (ty * ty)

    def sample_inner_z(x, y):
        loc, _nrm, _idx, _dist = inner_tree.ray_cast((x, y, 1.50), (0.0, 0.0, -1.0), 1.0)
        if loc is not None:
            return loc.z
        return sample_z(x, y) - 0.040

    def sample_trunk_uvs(x, y, z_hint=1.03):
        loc, _nrm, idx, _dist = outer_tree.ray_cast((x, y, 1.50), (0.0, 0.0, -1.0), 1.0)
        if loc is None or idx not in outer_uv_map:
            loc, _nrm, idx, _dist = outer_tree.find_nearest((x, y, z_hint))
        if loc is not None and idx in outer_uv_map:
            va, vb, vc, u0, u1 = outer_uv_map[idx]
            uv0_val = _barycentric_uv(loc, va, vb, vc, u0[0], u0[1], u0[2])
            uv1_val = _barycentric_uv(loc, va, vb, vc, u1[0], u1[1], u1[2])
            return uv0_val, uv1_val
        return (0.5, 0.5), (0.5, 0.5)

    return outer_tree, inner_tree, sample_z, sample_inner_z, sample_trunk_uvs


def uv_box_project(bm, uv_layer, scale=3.8, only_mat_min=None, uv1_layer=None):
    bm.normal_update()
    for f in bm.faces:
        if only_mat_min is not None and f.material_index < only_mat_min:
            continue
        if only_mat_min is None and any(lp[uv_layer].uv.length > 1e-6 for lp in f.loops):
            continue
        nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
        for lp in f.loops:
            co = lp.vert.co
            if nx >= ny and nx >= nz:
                uv = (co.y * scale + 0.5, co.z * scale + 0.5)
            elif ny >= nx and ny >= nz:
                uv = (co.x * scale + 0.5, co.z * scale + 0.5)
            else:
                uv = (co.x * scale + 0.5, co.y * scale + 0.5)
            lp[uv_layer].uv = uv
            if uv1_layer is not None:
                lp[uv1_layer].uv = uv


def finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=36.0, uv_scale=4.2, preserve_existing_uvs=False):
    uv0 = bm.loops.layers.uv.get("UVChannel_1") or bm.loops.layers.uv.new("UVChannel_1")
    uv1 = bm.loops.layers.uv.get("UVChannel_2")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if preserve_existing_uvs:
        uv_box_project(bm, uv0, scale=uv_scale, only_mat_min=1, uv1_layer=uv1)
    else:
        uv_box_project(bm, uv0, scale=uv_scale)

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


def add_rounded_bay_polygon(n_arc=10, inset=0.0):
    w = BAY_HALF_W - inset
    pts = []
    nx = 44
    for i in range(nx + 1):
        x = -w + (2.0 * w) * (i / float(nx))
        t_arc = outer_arc_taper(abs(x), BAY_HALF_W)
        pts.append((x, y_front(x) + inset + t_arc))
    xf_r = w
    yf0 = y_front(xf_r) + inset + outer_arc_taper(xf_r, BAY_HALF_W)
    yf1 = y_back(xf_r) - inset - outer_arc_taper(xf_r, BAY_HALF_W)
    for i in range(1, n_arc):
        t = i / float(n_arc)
        ang = -math.pi * 0.5 + math.pi * t
        x = xf_r - 0.0004 * (1.0 - math.cos(ang))
        y = yf0 + (yf1 - yf0) * (0.5 + 0.5 * math.sin(ang))
        pts.append((x, y))
    for i in range(nx + 1):
        x = w - (2.0 * w) * (i / float(nx))
        t_arc = outer_arc_taper(abs(x), BAY_HALF_W)
        pts.append((x, y_back(x) - inset - t_arc))
    xf_l = -w
    yl1 = y_back(xf_l) - inset - outer_arc_taper(abs(xf_l), BAY_HALF_W)
    yl0 = y_front(xf_l) + inset + outer_arc_taper(abs(xf_l), BAY_HALF_W)
    for i in range(1, n_arc):
        t = i / float(n_arc)
        ang = math.pi * 0.5 + math.pi * t
        x = xf_l + 0.0004 * (1.0 + math.cos(ang))
        y = yl0 + (yl1 - yl0) * (0.5 + 0.5 * math.sin(ang))
        pts.append((x, y))
    return pts


def add_hex_bolt(bm, center, axis_vec, r_head=0.0036, h_head=0.0028, mat_idx=0):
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
            f = bm.faces.new((bot[i], bot[inext], top[inext], top[i]))
            f.material_index = mat_idx
        ft = bm.faces.new(top)
        ft.material_index = mat_idx
        fb = bm.faces.new(list(reversed(bot)))
        fb.material_index = mat_idx


def add_beam_strut(bm, p0, p1, half_w, half_d, mat_idx=0, cap_mat_idx=None):
    """Add a chamfered forged-aluminum I-beam / rectangular strut spanning strictly from p0 to p1."""
    if cap_mat_idx is None:
        cap_mat_idx = mat_idx
    v0, v1 = Vector(p0), Vector(p1)
    d = (v1 - v0)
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
        f = bm.faces.new((r0[i], r0[inext], r1[inext], r1[i]))
        f.material_index = mat_idx
    fb = bm.faces.new(list(reversed(r0)))
    fb.material_index = cap_mat_idx
    ft = bm.faces.new(r1)
    ft.material_index = cap_mat_idx


# ---------------------------------------------------------------------------
# 1. Two-Zone Recessed Carbon Trunk Bay (etk800_ev_trunk_aero_mesh)
# ---------------------------------------------------------------------------

def pocket_floor_z(x, y, sample_z, sample_inner_z):
    """Two-zone floor: deep 86 mm center mechanism well (|X|<=0.305) + 60 mm outer blade/fin shelves."""
    z_top = sample_z(x, y)
    ax = abs(x)
    if ax <= 0.305:
        depth = 0.086
    elif ax >= 0.345:
        depth = 0.060
    else:
        t = (ax - 0.305) / 0.040
        depth = 0.086 + (0.060 - 0.086) * (3 * t * t - 2 * t * t * t)
    return z_top - depth


def build_recessed_trunk_obj(trunk_pts, trunk_by_mat_uvs, sample_z, sample_inner_z, mats):
    mat_names = [
        "etk800_extra",             # 0 (vanilla exterior paint & police/rennspecht livery!)
        "etk800",                   # 1 (vanilla trunk inner panel)
        "etk800_ev_carbon",         # 2
        "etk800_ev_rubber_seal",    # 3
        "etk800_ev_satin_chrome",   # 4
        "etk800_ev_aluminum_dark",  # 5
    ]

    bm_t = bmesh.new()
    uv0_t = bm_t.loops.layers.uv.new("UVChannel_1")
    uv1_t = bm_t.loops.layers.uv.new("UVChannel_2")
    v_map = [bm_t.verts.new(p) for p in trunk_pts]
    bm_t.verts.ensure_lookup_table()
    for mkey, tris_uv in trunk_by_mat_uvs.items():
        midx = 0 if mkey == "etk800_extra-material" else 1
        for (i0, i1, i2), u0, u1 in tris_uv:
            try:
                f = bm_t.faces.new((v_map[i0], v_map[i1], v_map[i2]))
                f.material_index = midx
                for k, lp in enumerate(f.loops):
                    lp[uv0_t].uv = u0[k]
                    lp[uv1_t].uv = u1[k]
            except ValueError:
                pass
    bmesh.ops.remove_doubles(bm_t, verts=bm_t.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm_t, faces=bm_t.faces)
    for f in bm_t.faces:
        f.smooth = True

    trunk_me = bpy.data.meshes.new("etk800_ev_trunk_aero_mesh")
    bm_t.to_mesh(trunk_me)
    bm_t.free()
    for mn in mat_names:
        trunk_me.materials.append(mats[mn])
    trunk_obj = bpy.data.objects.new("etk800_ev_trunk_aero_mesh", trunk_me)
    bpy.context.scene.collection.objects.link(trunk_obj)

    poly_xy = add_rounded_bay_polygon(n_arc=8, inset=0.0)
    bm_cut = bmesh.new()
    bot_ring, top_ring = [], []
    for x, y in poly_xy:
        zf = sample_z(x, y) - 0.100
        zt = sample_z(x, y) + 0.085
        bot_ring.append(bm_cut.verts.new((x, y, zf)))
        top_ring.append(bm_cut.verts.new((x, y, zt)))
    n = len(poly_xy)
    for i in range(n):
        inext = (i + 1) % n
        f = bm_cut.faces.new((bot_ring[i], bot_ring[inext], top_ring[inext], top_ring[i]))
        f.material_index = 2
    bm_cut.faces.new(list(reversed(bot_ring))).material_index = 2
    bm_cut.faces.new(top_ring).material_index = 2
    bmesh.ops.recalc_face_normals(bm_cut, faces=bm_cut.faces)

    cut_me = bpy.data.meshes.new("_trunk_bay_cutter")
    bm_cut.to_mesh(cut_me)
    bm_cut.free()
    for mn in mat_names:
        cut_me.materials.append(mats[mn])
    cut_obj = bpy.data.objects.new("_trunk_bay_cutter", cut_me)
    bpy.context.scene.collection.objects.link(cut_obj)

    bmod = trunk_obj.modifiers.new(name="CarveAeroBay", type="BOOLEAN")
    bmod.operation = "DIFFERENCE"
    bmod.solver = "EXACT"
    bmod.object = cut_obj
    bmod.material_mode = "INDEX"

    deps = bpy.context.evaluated_depsgraph_get()
    eval_trunk = trunk_obj.evaluated_get(deps)
    cut_mesh_data = bpy.data.meshes.new_from_object(eval_trunk)
    trunk_obj.modifiers.remove(bmod)
    bpy.data.objects.remove(cut_obj, do_unlink=True)
    bpy.data.meshes.remove(cut_me)

    bm_res = bmesh.new()
    bm_res.from_mesh(cut_mesh_data)
    bpy.data.meshes.remove(cut_mesh_data)
    uv0_res = bm_res.loops.layers.uv.get("UVChannel_1") or bm_res.loops.layers.uv.new("UVChannel_1")
    uv1_res = bm_res.loops.layers.uv.get("UVChannel_2") or bm_res.loops.layers.uv.new("UVChannel_2")

    # Closed sealed two-zone carbon tub
    nx_f, ny_f = 28, 8
    top_grid, bot_grid = [], []
    for ix in range(nx_f + 1):
        x = -BAY_HALF_W + (2.0 * BAY_HALF_W) * (ix / float(nx_f))
        t_a = outer_arc_taper(abs(x), BAY_HALF_W)
        yf = y_front(x) - 0.004 + t_a
        yb = y_back(x) + 0.004 - t_a
        col_t, col_b = [], []
        for iy in range(ny_f + 1):
            y = yf + (yb - yf) * (iy / float(ny_f))
            zf = pocket_floor_z(x, y, sample_z, sample_inner_z)
            col_t.append(bm_res.verts.new((x, y, zf)))
            col_b.append(bm_res.verts.new((x, y, zf - 0.0045)))
        top_grid.append(col_t)
        bot_grid.append(col_b)

    for ix in range(nx_f):
        for iy in range(ny_f):
            ft = bm_res.faces.new((top_grid[ix][iy], top_grid[ix + 1][iy], top_grid[ix + 1][iy + 1], top_grid[ix][iy + 1]))
            ft.material_index = 2
            fb = bm_res.faces.new((bot_grid[ix][iy], bot_grid[ix][iy + 1], bot_grid[ix + 1][iy + 1], bot_grid[ix + 1][iy]))
            fb.material_index = 5
    for ix in range(nx_f):
        bm_res.faces.new((top_grid[ix][0], bot_grid[ix][0], bot_grid[ix + 1][0], top_grid[ix + 1][0])).material_index = 2
        bm_res.faces.new((top_grid[ix][ny_f], top_grid[ix + 1][ny_f], bot_grid[ix + 1][ny_f], bot_grid[ix][ny_f])).material_index = 2
    for iy in range(ny_f):
        bm_res.faces.new((top_grid[0][iy], top_grid[0][iy + 1], bot_grid[0][iy + 1], bot_grid[0][iy])).material_index = 2
        bm_res.faces.new((top_grid[nx_f][iy], bot_grid[nx_f][iy], bot_grid[nx_f][iy + 1], top_grid[nx_f][iy + 1])).material_index = 2

    bay_pts = add_rounded_bay_polygon(n_arc=8, inset=0.0)
    n_b = len(bay_pts)
    w_top = [bm_res.verts.new((x, y, sample_z(x, y) - 0.0010)) for x, y in bay_pts]
    w_bot = [bm_res.verts.new((x, y, pocket_floor_z(x, y, sample_z, sample_inner_z))) for x, y in bay_pts]
    for i in range(n_b):
        inext = (i + 1) % n_b
        bm_res.faces.new((w_bot[i], w_bot[inext], w_top[inext], w_top[i])).material_index = 2

    # Recessed dark rubber perimeter weatherstrip lip 2.0 mm beneath trunk seam inside the 1.2 mm perimeter gap
    outer_pts = add_rounded_bay_polygon(n_arc=8, inset=-0.0004)
    inner_pts = add_rounded_bay_polygon(n_arc=8, inset=0.0008)
    r_out = [bm_res.verts.new((x, y, sample_z(x, y) - 0.0020)) for x, y in outer_pts]
    r_in = [bm_res.verts.new((x, y, sample_z(x, y) - 0.0024)) for x, y in inner_pts]
    r_bot = [bm_res.verts.new((x, y, sample_z(x, y) - 0.0055)) for x, y in inner_pts]
    for i in range(len(outer_pts)):
        inext = (i + 1) % len(outer_pts)
        try:
            bm_res.faces.new((r_in[i], r_in[inext], r_out[inext], r_out[i])).material_index = 3
            bm_res.faces.new((r_bot[i], r_bot[inext], r_in[inext], r_in[i])).material_index = 3
        except ValueError:
            pass

    # Heavy CNC Dark-Anodized Floor Clevis Brackets inside deep center well for 4-Bar Swing Arms
    for sx in [-1.0, 1.0]:
        ax = sx * REAR_ARM_X
        ym = 0.5 * (REAR_ARM_Y_FRONT + REAR_ARM_Y_REAR)
        az = pocket_floor_z(ax, ym, sample_z, sample_inner_z) + 0.002
        base3d.bm_add_box(bm_res, ax, ym, az + 0.003, 0.048, 0.110, 0.006, mat_idx=5)
        for cy in [REAR_ARM_Y_FRONT, REAR_ARM_Y_REAR]:
            base3d.bm_add_box(bm_res, ax - 0.015, cy, az + 0.011, 0.006, 0.022, 0.016, mat_idx=5)
            base3d.bm_add_box(bm_res, ax + 0.015, cy, az + 0.011, 0.006, 0.022, 0.016, mat_idx=5)
            add_beam_strut(bm_res, (ax - 0.020, cy, az + 0.011), (ax + 0.020, cy, az + 0.011), 0.0038, 0.0038, mat_idx=4)
        for by in [REAR_ARM_Y_FRONT - 0.024, REAR_ARM_Y_REAR + 0.014]:
            add_hex_bolt(bm_res, (ax - 0.015, by, az + 0.006), (0, 0, 1), 0.0028, 0.0022, mat_idx=4)
            add_hex_bolt(bm_res, (ax + 0.015, by, az + 0.006), (0, 0, 1), 0.0028, 0.0022, mat_idx=4)

    for rx in [-0.110, 0.0, 0.110]:
        rz = pocket_floor_z(rx, 2.060, sample_z, sample_inner_z) + 0.003
        base3d.bm_add_box(bm_res, rx, 2.060, rz, 0.014, 0.180, 0.005, mat_idx=5)

    # Box-project ONLY newly generated carbon/seal/hardware faces (material_index >= 2) so vanilla trunk UV0+UV1 stays intact!
    uv_box_project(bm_res, uv0_res, scale=4.0, only_mat_min=2, uv1_layer=uv1_res)
    bmesh.ops.recalc_face_normals(bm_res, faces=bm_res.faces)
    bm_res.normal_update()
    thresh = math.radians(36.0)
    for f in bm_res.faces:
        f.smooth = True
    for e in bm_res.edges:
        e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh)

    new_me = bpy.data.meshes.new("etk800_ev_trunk_aero_mesh")
    bm_res.to_mesh(new_me)
    bm_res.free()
    for mn in mat_names:
        new_me.materials.append(mats[mn])

    trunk_obj.data = new_me
    bpy.data.meshes.remove(trunk_me)
    wn = trunk_obj.modifiers.new(name="WeightedNormals", type="WEIGHTED_NORMAL")
    wn.keep_sharp = True
    return trunk_obj


# ---------------------------------------------------------------------------
# 2. Shared Exact Airfoil Surface Functions (0.000 mm Step Seam + Livery UV!)
# ---------------------------------------------------------------------------

def blade_airfoil_section(x_profile, ty, sample_z, is_center_wing=False):
    """Return exact (y, z_top, z_bot) with uniform 1.2 mm hairline seam and 0.000 mm step vs trunk."""
    sample_x = x_profile
    t_arc = outer_arc_taper(abs(sample_x), BAY_HALF_W)
    yf = y_front(sample_x) + 0.0015 + t_arc
    yb = y_back(sample_x) - 0.0015 - t_arc
    y = yf + (yb - yf) * ty
    zt = sample_z(sample_x, y)

    if is_center_wing:
        th = 0.0145 + 0.0035 * math.sin(ty * math.pi)
        if ty > 0.70:
            u_te = (ty - 0.70) / 0.30
            th -= 0.0040 * (u_te * u_te)
    else:
        ax = abs(sample_x)
        if ax > 0.365:
            th = 0.0108 + 0.0024 * math.sin(ty * math.pi)
        else:
            th = 0.0145 + 0.0040 * math.sin(ty * math.pi)
        if ty > 0.80:
            u_te = (ty - 0.80) / 0.20
            th -= 0.0040 * (u_te * u_te)
    return y, zt, zt - th


def build_unified_wing_section(name, x_lo, x_hi, sample_z, sample_trunk_uvs, is_center_wing, mats, nx=16, ny=10, tip_cap_side=None):
    """Build thick painted-top (vanilla etk800_extra + exact UV0/UV1) + dark carbon-belly airfoil blade."""
    mat_list = [
        "etk800_extra",            # 0 (exact vehicle paint/livery match!)
        "etk800_ev_carbon",        # 1
        "etk800_ev_satin_chrome",  # 2
        "etk800_ev_aluminum_dark", # 3
        "etk800_ev_gloss_black",   # 4
    ]
    bm = bmesh.new()
    uv0 = bm.loops.layers.uv.new("UVChannel_1")
    uv1 = bm.loops.layers.uv.new("UVChannel_2")

    top_grid, bot_grid = [], []
    uv0_grid, uv1_grid = [], []
    for ix in range(nx + 1):
        x = x_lo + (x_hi - x_lo) * (ix / float(nx))
        sample_x = 0.0 if is_center_wing else x
        row_t, row_b = [], []
        row_u0, row_u1 = [], []
        for iy in range(ny + 1):
            ty = iy / float(ny)
            y, zt, zb = blade_airfoil_section(x, ty, sample_z, is_center_wing=is_center_wing)
            row_t.append(bm.verts.new((x, y, zt)))
            row_b.append(bm.verts.new((x, y, zb)))
            # Sample trunk livery UVs at stowed (x, y) for seamless body stripe continuity!
            u0_val, u1_val = sample_trunk_uvs(x if not is_center_wing else x * 0.85, y, zt)
            row_u0.append(u0_val)
            row_u1.append(u1_val)
        top_grid.append(row_t)
        bot_grid.append(row_b)
        uv0_grid.append(row_u0)
        uv1_grid.append(row_u1)

    for ix in range(nx):
        for iy in range(ny):
            ft = bm.faces.new((top_grid[ix][iy], top_grid[ix + 1][iy], top_grid[ix + 1][iy + 1], top_grid[ix][iy + 1]))
            ft.material_index = 0
            pts_uv0 = (uv0_grid[ix][iy], uv0_grid[ix + 1][iy], uv0_grid[ix + 1][iy + 1], uv0_grid[ix][iy + 1])
            pts_uv1 = (uv1_grid[ix][iy], uv1_grid[ix + 1][iy], uv1_grid[ix + 1][iy + 1], uv1_grid[ix][iy + 1])
            for k, lp in enumerate(ft.loops):
                lp[uv0].uv = pts_uv0[k]
                lp[uv1].uv = pts_uv1[k]

            fb = bm.faces.new((bot_grid[ix][iy], bot_grid[ix][iy + 1], bot_grid[ix + 1][iy + 1], bot_grid[ix + 1][iy]))
            fb.material_index = 1
    for iy in range(ny):
        bm.faces.new((top_grid[0][iy], top_grid[0][iy + 1], bot_grid[0][iy + 1], bot_grid[0][iy])).material_index = 1
        bm.faces.new((top_grid[nx][iy], bot_grid[nx][iy], bot_grid[nx][iy + 1], top_grid[nx][iy + 1])).material_index = 1
    for ix in range(nx):
        bm.faces.new((top_grid[ix][0], bot_grid[ix][0], bot_grid[ix + 1][0], top_grid[ix + 1][0])).material_index = 1
        bm.faces.new((top_grid[ix][ny], top_grid[ix + 1][ny], bot_grid[ix + 1][ny], bot_grid[ix][ny])).material_index = 4

    # Under-wing CNC linear bearing saddles on L/R blades (clearance-verified above twin chrome shafts)
    if not is_center_wing and tip_cap_side is not None:
        bx = tip_cap_side * 0.200  # Closed: ±0.200; Deployed (+0.295 spread): ±0.495 -> rides over ±0.525 slide shafts!
        _, _, zb_mid = blade_airfoil_section(bx, 0.50, sample_z, is_center_wing=False)
        for ry in [2.015, 2.095]:
            zb_ry = sample_z(bx, ry) - 0.0185
            base3d.bm_add_box(bm, bx, ry, zb_ry - 0.0020, 0.072, 0.020, 0.004, mat_idx=3)
            add_hex_bolt(bm, (bx - 0.022, ry, zb_ry - 0.0040), (0, 0, -1), 0.0024, 0.0012, mat_idx=2)
            add_hex_bolt(bm, (bx + 0.022, ry, zb_ry - 0.0040), (0, 0, -1), 0.0024, 0.0012, mat_idx=2)
        # Outer tip CNC hinge bulkhead integrated flush at tip edge
        xh = tip_cap_side * (BAY_HALF_W - 0.011)
        ym = 0.5 * (y_front(xh) + y_back(xh))
        zh = sample_z(xh, ym) - 0.015
        base3d.bm_add_box(bm, xh - tip_cap_side * 0.006, ym, zh + 0.002, 0.012, 0.125, 0.008, mat_idx=3)
        for by_b in [ym - 0.044, ym + 0.044]:
            add_hex_bolt(bm, (xh, by_b, zh + 0.002), (tip_cap_side, 0, 0), 0.0026, 0.0020, mat_idx=2)

    if is_center_wing:
        for sx in [-1.0, 1.0]:
            ex = sx * 0.115
            _, _, zb_c = blade_airfoil_section(0.0, 0.50, sample_z, is_center_wing=True)
            base3d.bm_add_box(bm, ex, 2.055, zb_c - 0.0010, 0.036, 0.076, 0.002, mat_idx=3)

    return finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0, preserve_existing_uvs=True)


def get_rear_4bar_kinematics(sample_z, sample_inner_z):
    ym_floor = 0.5 * (REAR_ARM_Y_FRONT + REAR_ARM_Y_REAR)
    z_floor = pocket_floor_z(REAR_ARM_X, ym_floor, sample_z, sample_inner_z) + 0.008
    z_car = z_floor + 0.023
    dz0 = max(0.005, z_car - z_floor)
    theta0 = math.asin(min(0.95, dz0 / REAR_ARM_LEN))
    dy0 = REAR_ARM_LEN * math.cos(theta0)
    return z_floor, z_car, dz0, theta0, dy0


def get_rear_wing_pivot(sample_z, sample_inner_z):
    _, z_car, _, _, dy0 = get_rear_4bar_kinematics(sample_z, sample_inner_z)
    y_c_front = REAR_ARM_Y_FRONT - dy0
    return Vector((0.0, y_c_front, z_car))


def build_wing_head_obj(sample_z, sample_inner_z, mats):
    """Rigid non-pitching 4-bar coupler head connecting front & rear upper pins, trunnion hinge, and rear pitch-arc guide."""
    mat_list = [
        "etk800_ev_aluminum_dark",  # 0
        "etk800_ev_satin_chrome",   # 1
        "etk800_ev_gloss_black",    # 2
    ]
    bm = bmesh.new()
    _, z_car, _, _, dy0 = get_rear_4bar_kinematics(sample_z, sample_inner_z)
    y_c_front = REAR_ARM_Y_FRONT - dy0
    y_c_rear = REAR_ARM_Y_REAR - dy0

    # Central cross-tie beam slung cleanly behind the pitch-arc guide at y_c_rear + 0.014, Z = z_car + 0.0005 (above strut, below carriage)
    base3d.bm_add_box(bm, 0.0, y_c_rear + 0.014, z_car + 0.0005, 0.404, 0.010, 0.0036, mat_idx=0)
    add_beam_strut(bm, (-0.200, y_c_rear + 0.014, z_car + 0.0005), (0.200, y_c_rear + 0.014, z_car + 0.0005), 0.0018, 0.0018, mat_idx=1)

    for sx in (-1.0, 1.0):
        ax = sx * REAR_ARM_X
        # Outer yoke side plates spanning front and rear 4-bar upper pins (Z <= z_car + 0.001, strictly outboard of arm/strut)
        for ox in (-0.019, 0.019):
            base3d.bm_add_box(bm, ax + ox, 0.5 * (y_c_front + y_c_rear + 0.008), z_car - 0.0020, 0.004, 0.084, 0.007, mat_idx=0)
            add_hex_bolt(bm, (ax + ox + (0.002 if ox > 0 else -0.002), y_c_front, z_car - 0.002), (1 if ox > 0 else -1, 0, 0), 0.0022, 0.0012, mat_idx=1)
            add_hex_bolt(bm, (ax + ox + (0.002 if ox > 0 else -0.002), y_c_rear, z_car - 0.002), (1 if ox > 0 else -1, 0, 0), 0.0022, 0.0012, mat_idx=1)

        # Front satin-chrome trunnion hinge pin extending inboard from inner yoke cheek toward carriage knuckle (1.5 mm gap)
        add_beam_strut(bm, (ax - sx * 0.017, y_c_front, z_car), (ax - sx * 0.0305, y_c_front, z_car), 0.0020, 0.0020, mat_idx=1)

        # Rear pitch-arc U-guide slot at X = ax - sx * 0.065 (+/-0.160), Y = y_c_front + 0.014
        # Bridge sits at z_car - 0.0045 (strictly below carriage arc strut)
        arc_x = ax - sx * 0.065
        y_guide = y_c_front + 0.014
        base3d.bm_add_box(bm, arc_x - 0.006, y_guide, z_car - 0.0025, 0.004, 0.012, 0.006, mat_idx=2)
        base3d.bm_add_box(bm, arc_x + 0.006, y_guide, z_car - 0.0025, 0.004, 0.012, 0.006, mat_idx=2)
        y_br_start = y_guide + 0.008
        y_br_end = y_c_rear + 0.014
        base3d.bm_add_box(bm, arc_x, 0.5 * (y_br_start + y_br_end), z_car - 0.0045, 0.016, y_br_end - y_br_start, 0.0030, mat_idx=0)
        base3d.bm_add_box(bm, arc_x, y_c_rear + 0.014, z_car - 0.0020, 0.016, 0.010, 0.005, mat_idx=0)

    return finalize_mesh_obj("etk800_ev_wing_head_mesh", bm, mat_list, mats, sharp_deg=36.0)


def build_wing_carriage_obj(sample_z, sample_inner_z, mats):
    """Pitching Billet CNC Cross-Beam + Twin Slide Shafts + Front Trunnion Knuckles + Curved Pitch-Arc Sector Brackets."""
    mat_list = [
        "etk800_ev_aluminum_dark",  # 0
        "etk800_ev_satin_chrome",   # 1
        "etk800_ev_carbon",         # 2
        "etk800_ev_gloss_black",    # 3
    ]
    bm = bmesh.new()
    _, z_car, _, _, dy0 = get_rear_4bar_kinematics(sample_z, sample_inner_z)
    y_c_front = REAR_ARM_Y_FRONT - dy0
    z_rail = z_car + 0.0075

    # Main heavy CNC billet cross-beam (X in [-0.495, +0.495], Y in [2.035, 2.075], strictly above head & below fin/wing_C)
    base3d.bm_add_box(bm, 0.0, 2.055, z_rail, 0.990, 0.040, 0.0045, mat_idx=0)
    base3d.bm_add_box(bm, 0.0, 2.055, z_rail - 0.0025, 0.540, 0.056, 0.0025, mat_idx=0)
    for bx in [-0.44, -0.32, -0.18, 0.0, 0.18, 0.32, 0.44]:
        add_hex_bolt(bm, (bx, 2.055, z_rail - 0.004), (0, 0, -1), 0.0024, 0.0012, mat_idx=1)

    # Twin Heavy Brushed-Chrome Linear Slide Shafts spanning X within bay clearance
    rail_hw = BAY_HALF_W - 0.020
    for ry in [2.015, 2.095]:
        add_beam_strut(bm, (-rail_hw, ry, z_rail), (rail_hw, ry, z_rail), 0.0028, 0.0028, mat_idx=1)
        for sx in [-1.0, 1.0]:
            base3d.bm_add_box(bm, sx * (BAY_HALF_W - 0.023), ry, z_rail, 0.012, 0.012, 0.0055, mat_idx=0)

    # Twin Exposed Lateral Hydraulic Push Cylinders pushing L & R wing bearing blocks outward
    for sx in [-1.0, 1.0]:
        base3d.bm_add_box(bm, sx * 0.085, 2.055, z_rail, 0.140, 0.014, 0.0055, mat_idx=0)
        base3d.bm_add_box(bm, sx * 0.158, 2.055, z_rail, 0.008, 0.016, 0.0065, mat_idx=3)
        add_beam_strut(bm, (sx * 0.158, 2.055, z_rail), (sx * 0.475, 2.055, z_rail), 0.0026, 0.0026, mat_idx=1)

    # Center Vertical Elevator Chrome Guide Posts supporting wing_C (X = ±0.115)
    for sx in [-1.0, 1.0]:
        ex = sx * 0.115
        for ey in [2.038, 2.072]:
            add_beam_strut(bm, (ex, ey, z_rail - 0.0025), (ex, ey, z_rail + 0.0045), 0.0030, 0.0030, mat_idx=1)

        # Front Trunnion Hinge Knuckles at X = ax - sx * 0.036 (+/-0.189), cleanly inboard of head trunnion pin
        ax = sx * REAR_ARM_X
        inb_x = ax - sx * 0.036
        base3d.bm_add_box(bm, inb_x, 0.5 * (y_c_front + 2.015), z_rail, 0.008, (2.015 - y_c_front) + 0.008, 0.0045, mat_idx=0)
        base3d.bm_add_box(bm, inb_x, y_c_front, z_car + 0.0035, 0.008, 0.010, 0.006, mat_idx=0)

        # Curved Pitch-Arc Sector Bracket at X = ax - sx * 0.065 (+/-0.160) centered at (y_c_front, z_car), R = 0.014 m
        arc_x = ax - sx * 0.065
        r_arc = 0.014
        n_seg = 10
        ang_lo = math.radians(-46.0)
        ang_hi = math.radians(8.0)
        for i in range(n_seg):
            a0 = ang_lo + (ang_hi - ang_lo) * (i / float(n_seg))
            a1 = ang_lo + (ang_hi - ang_lo) * ((i + 1) / float(n_seg))
            p0 = (arc_x, y_c_front + r_arc * math.cos(a0), z_car + r_arc * math.sin(a0))
            p1 = (arc_x, y_c_front + r_arc * math.cos(a1), z_car + r_arc * math.sin(a1))
            add_beam_strut(bm, p0, p1, 0.0018, 0.0020, mat_idx=1)
        y_arc_top = y_c_front + r_arc * math.cos(ang_hi)
        z_arc_top = z_car + r_arc * math.sin(ang_hi)
        add_beam_strut(bm, (arc_x, y_arc_top, z_arc_top), (arc_x, 2.015, z_rail), 0.0022, 0.0022, mat_idx=0)

    return finalize_mesh_obj("etk800_ev_wing_carriage_mesh", bm, mat_list, mats, sharp_deg=36.0)


def build_4bar_arms_mesh(name, side_sign, sample_z, sample_inner_z, mats, d_alpha_deg=0.0):
    """Build articulated parallel 4-bar swing-arm links moving wing UPWARD & REARWARD."""
    mat_list = [
        "etk800_ev_aluminum_dark",  # 0
        "etk800_ev_satin_chrome",   # 1
        "etk800_ev_gloss_black",    # 2
    ]
    bm = bmesh.new()
    z_floor, _, _, theta0, dy0 = get_rear_4bar_kinematics(sample_z, sample_inner_z)
    alpha = theta0 + math.radians(d_alpha_deg)
    dy_cur = REAR_ARM_LEN * math.cos(alpha)
    dz_cur = REAR_ARM_LEN * math.sin(alpha)

    ax = side_sign * REAR_ARM_X
    p_f0 = Vector((ax, REAR_ARM_Y_FRONT, z_floor))
    p_r0 = Vector((ax, REAR_ARM_Y_REAR, z_floor))
    p_f1 = Vector((ax, REAR_ARM_Y_FRONT - dy_cur, z_floor + dz_cur))
    p_r1 = Vector((ax, REAR_ARM_Y_REAR - dy_cur, z_floor + dz_cur))

    # Front & Rear parallel forged aluminum box arms
    for ox in (-0.007, 0.007):
        add_beam_strut(bm, p_f0 + Vector((ox, 0, 0)), p_f1 + Vector((ox, 0, 0)), 0.0045, 0.0085, mat_idx=0)
    add_beam_strut(bm, p_r0, p_r1, 0.0068, 0.0085, mat_idx=0)

    # Diagonal hydraulic actuator inside the parallel 4-bar frame (floor rear anchor -> front arm mid-clevis)
    hx = side_sign * (REAR_ARM_X - 0.038)
    p_h0 = Vector((hx, REAR_ARM_Y_REAR, z_floor))
    p_h1 = Vector((hx, REAR_ARM_Y_FRONT - dy_cur * 0.72, z_floor + dz_cur * 0.72))
    dh = p_h1 - p_h0
    if dh.length > 0.02:
        add_beam_strut(bm, p_h0, p_h0 + dh * 0.48, 0.0078, 0.0078, mat_idx=0)
        add_beam_strut(bm, p_h0 + dh * 0.48, p_h0 + dh * 0.54, 0.0086, 0.0086, mat_idx=2)
        add_beam_strut(bm, p_h0 + dh * 0.54, p_h1, 0.0048, 0.0048, mat_idx=1)

    return finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=36.0)


def update_4bar_arms_mesh(arm_L_obj, arm_R_obj, sample_z, sample_inner_z, mats, d_alpha_deg):
    for obj, sx in [(arm_L_obj, -1.0), (arm_R_obj, +1.0)]:
        name = obj.name
        old_me = obj.data
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.meshes.remove(old_me)
        new_obj = build_4bar_arms_mesh(name, sx, sample_z, sample_inner_z, mats, d_alpha_deg=d_alpha_deg)
        if sx < 0:
            res_L = new_obj
        else:
            res_R = new_obj
    return res_L, res_R


def build_wing_fin_obj(name, side_sign, sample_z, mats):
    """Build sleek (145 mm tall) swept-leading-edge upright motorsport endplate at 0 deg rest pose.

    Built ALREADY UPRIGHT (+Z) in local YZ plane so BeamNG single-axis pitch (rx=pitchDeg, ry=0, rz=0)
    keeps both left and right vertical endplates 100% straight and parallel!
    Stows cleanly inward inside bay via single-axis fold (rx=0, ry=-side_sign*90deg, rz=0) with zero overhang.
    """
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_satin_chrome",  # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm = bmesh.new()

    pivot = Vector((side_sign * 0.5435, 2.05535, 0.9840))
    xh_blade = side_sign * (0.5435 + 0.0040)
    y0 = 1.976
    y1 = 2.134
    z_base = pivot.z + 0.004

    h_span = 0.145   # 145 mm tall sleek swept endplate (folds cleanly inside bay without overhang)
    th_half = 0.0035 # 7.0 mm thick strictly flat/parallel carbon plate entirely outboard of hinge axis
    nu, nv = 8, 9
    left_f, right_f = [], []
    for iu in range(nu + 1):
        u = iu / float(nu)
        pz = z_base + u * (h_span - 0.004)
        yf_u = y0 + 0.046 * (u ** 1.15)
        yb_u = y1 + 0.008 * u - 0.020 * (u ** 2.2)
        row_l, row_r = [], []
        for iv in range(nv + 1):
            v = iv / float(nv)
            py = yf_u + (yb_u - yf_u) * v
            t_local = th_half * (0.58 + 0.42 * math.sin(v * math.pi))
            # Strictly flat along YZ plane (zero outward tilt!)
            row_l.append(bm.verts.new((xh_blade - t_local, py, pz)))
            row_r.append(bm.verts.new((xh_blade + t_local, py, pz)))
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
        bm.faces.new((left_f[iu][0], left_f[iu + 1][0], right_f[iu + 1][0], right_f[iu][0])).material_index = 0
        bm.faces.new((left_f[iu][nv], right_f[iu][nv], right_f[iu + 1][nv], left_f[iu + 1][nv])).material_index = 1

    # Twin CNC Satin-Chrome Hinge Barrels & Slim Knuckle Block along wingtip edge (strictly outboard of hinge)
    base3d.bm_add_tube(bm, [(xh_blade, pivot.y - 0.056, pivot.z + 0.004), (xh_blade, pivot.y + 0.056, pivot.z + 0.004)], 0.0033, segs=12, mat_idx=2)
    base3d.bm_add_box(bm, xh_blade, pivot.y, pivot.z + 0.008, 0.0066, 0.088, 0.010, mat_idx=3)

    obj = finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)
    for v in obj.data.vertices:
        v.co -= pivot
    obj.location = pivot
    obj["rest_pivot"] = tuple(pivot)
    obj["side_sign"] = float(side_sign)
    return obj


# ---------------------------------------------------------------------------
# 3. Zero-Gap Sculpted Active Rear Diffuser Suite (Wide / Cut / Std + Flaps)
# ---------------------------------------------------------------------------

def _build_wide_diffuser_mesh(name, cut_tow, mats):
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_matte_plastic", # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm = bmesh.new()

    def y_outer_line(x):
        return 2.352 - 0.22 * (x * x)

    # 1. Tucked Side Exhaust-Cutout Delete Pods (|X| in [0.505, 0.695], Z in [0.255, 0.490])
    # Seals cleanly behind the sport bumper exhaust bezel without protruding past outer reflector rim!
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
        # Dual crisp gloss-black horizontal aero louvers inside each exhaust-delete pocket
        for z_louver in (0.352, 0.412):
            base3d.bm_add_swept_ribbon(
                bm,
                lambda x, zl=z_louver: (zl - 0.007, zl + 0.007),
                sorted([side * u for u in [0.545, 0.610, 0.672]]),
                lambda x, z: y_pod_line(x) + 0.005,
                depth_y=-0.016,
                mat_idx=1,
            )

    # 2. Center Contoured Valance + Deep Upper Sealing Flange (|X| <= 0.515, zero exhaust-lip protrusion!)
    def valance_z_bounds(x):
        ax = abs(x)
        zb = 0.252
        zt = 0.362
        if cut_tow and ax < 0.056:
            zt = 0.302
        return zb, zt

    xs_val = sorted(set(
        [-0.515 + i * (1.030 / 28.0) for i in range(29)]
        + ([-0.057, -0.055, 0.055, 0.057] if cut_tow else [])
    ))
    val_segs = [xs_val] if not cut_tow else [
        [x for x in xs_val if x <= -0.055],
        [x for x in xs_val if x >= 0.055],
        [x for x in xs_val if -0.057 <= x <= 0.057],
    ]
    for seg in val_segs:
        if len(seg) >= 2:
            # Rear sculpted apron tucked cleanly against bumper lower contour
            base3d.bm_add_swept_ribbon(bm, valance_z_bounds, seg, lambda x, z: y_outer_line(x) - 0.004, depth_y=-0.068, mat_idx=0)
            # Continuous gloss-black upper sealing lip tucking -75 mm under bumper floor so zero gap ever appears
            base3d.bm_add_swept_ribbon(
                bm,
                lambda x: (valance_z_bounds(x)[1] - 0.012, valance_z_bounds(x)[1] + 0.006),
                seg,
                lambda x, z: y_outer_line(x) - 0.002,
                depth_y=-0.075,
                mat_idx=1,
            )

    # 3. Sealed 3-Tunnel Venturi Ceiling & Underbody Transition Tray (|X| <= 0.680)
    # Completely encloses flap linkages & upper bumper void from underneath and rear!
    nx_u = 28
    xs_u = [-0.680 + (1.360 * i / nx_u) for i in range(nx_u + 1)]
    top_u, bot_u = [], []
    y_rows = [2.010, 2.130, 2.240, 2.330]
    for ix, x in enumerate(xs_u):
        rt, rb = [], []
        y_back_x = (y_outer_line(x) - 0.012) if abs(x) <= 0.50 else (2.345 - 0.28 * (x * x) - 0.012)
        for iy, y_nom in enumerate(y_rows):
            t_y = iy / float(len(y_rows) - 1)
            y_pos = 2.010 + (y_back_x - 2.010) * t_y
            # Rises gently from flat underfloor Z=0.252 -> Z=0.292 rear tunnel roof (clearance for flaps at Z=0.240!)
            z_bot = 0.246 + 0.028 * (t_y ** 1.3)
            z_top = z_bot + 0.018
            rt.append(bm.verts.new((x, y_pos, z_top)))
            rb.append(bm.verts.new((x, y_pos, z_bot)))
        top_u.append(rt)
        bot_u.append(rb)
    for ix in range(nx_u):
        for iy in range(len(y_rows) - 1):
            bm.faces.new((top_u[ix][iy], top_u[ix + 1][iy], top_u[ix + 1][iy + 1], top_u[ix][iy + 1])).material_index = 2
            bm.faces.new((bot_u[ix][iy], bot_u[ix][iy + 1], bot_u[ix + 1][iy + 1], bot_u[ix + 1][iy])).material_index = 0
    for ix in range(nx_u):
        bm.faces.new((top_u[ix][0], bot_u[ix][0], bot_u[ix + 1][0], top_u[ix + 1][0])).material_index = 2
        bm.faces.new((top_u[ix][-1], top_u[ix + 1][-1], bot_u[ix + 1][-1], bot_u[ix][-1])).material_index = 2
    for iy in range(len(y_rows) - 1):
        bm.faces.new((top_u[0][iy], top_u[0][iy + 1], bot_u[0][iy + 1], bot_u[0][iy])).material_index = 0
        bm.faces.new((top_u[nx_u][iy], bot_u[nx_u][iy], bot_u[nx_u][iy + 1], top_u[nx_u][iy + 1])).material_index = 0

    # 4. Full Outer Side-Skirt Closing Spats (|X| in [0.455, 0.680], lower floor Z=0.232..0.248)
    for side in (-1.0, 1.0):
        x0, x1 = sorted([side * 0.455, side * 0.680])
        sxs = [x0 + (x1 - x0) * (i / 6.0) for i in range(7)]
        base3d.bm_add_swept_ribbon(bm, lambda x: (0.232, 0.248), sxs, lambda x, z: 2.345 - 0.28 * (x * x) - 0.008, depth_y=-0.26, mat_idx=0)

    # 5. 6 Sleek Sculpted Aerodynamic Venturi Strakes (no protruding slabs, no red edges!)
    for fx in [-0.620, -0.405, -0.160, 0.160, 0.405, 0.620]:
        yb_back = (2.345 - 0.28 * (fx * fx) - 0.004) if abs(fx) > 0.50 else (y_outer_line(fx) - 0.008)
        top_z = 0.278 if abs(fx) > 0.50 else 0.316
        base3d.bm_add_prism_x(bm, fx - 0.009, fx + 0.009, 2.04, yb_back, 0.214, 0.252, 0.218, top_z, mat_idx=0)
        base3d.bm_add_box(bm, fx, 0.5 * (2.06 + yb_back), 0.212, 0.008, yb_back - 2.06, 0.005, mat_idx=1)

    return finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)


def _build_std_diffuser_mesh(name, mats):
    """Full-height sculpted active carbon diffuser tailored for standard etk800_bumper_R_b cutout."""
    mat_list = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_matte_plastic", # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm = bmesh.new()

    def y_std_line(x):
        return 2.360 - 0.22 * (x * x)

    # Full-height curved backing valance completely sealing standard cutout (|X| <= 0.715, Z in [0.246, 0.466])
    xs = [-0.715 + (1.430 * i / 36.0) for i in range(37)]
    base3d.bm_add_swept_ribbon(
        bm,
        lambda x: (0.252, 0.466 if abs(x) < 0.56 else 0.466 - 0.022 * ((abs(x) - 0.56) / 0.155) ** 1.5),
        xs,
        lambda x, z: y_std_line(x) - 0.004,
        depth_y=-0.068,
        mat_idx=0,
    )
    # Gloss-black upper trim lip
    base3d.bm_add_swept_ribbon(
        bm,
        lambda x: (0.448, 0.464 if abs(x) < 0.58 else 0.452),
        xs,
        lambda x, z: y_std_line(x) + 0.001,
        depth_y=-0.020,
        mat_idx=1,
    )
    # Sealed 3-tunnel Venturi roof under tray
    nx_u = 28
    xs_u = [-0.708 + (1.416 * i / nx_u) for i in range(nx_u + 1)]
    top_u, bot_u = [], []
    y_rows = [2.010, 2.130, 2.240, 2.330]
    for x in xs_u:
        rt, rb = [], []
        y_back_x = y_std_line(x) - 0.012
        for iy in range(len(y_rows)):
            t_y = iy / float(len(y_rows) - 1)
            y_pos = 2.010 + (y_back_x - 2.010) * t_y
            z_bot = 0.246 + 0.028 * (t_y ** 1.3)
            z_top = z_bot + 0.018
            rt.append(bm.verts.new((x, y_pos, z_top)))
            rb.append(bm.verts.new((x, y_pos, z_bot)))
        top_u.append(rt)
        bot_u.append(rb)
    for ix in range(nx_u):
        for iy in range(len(y_rows) - 1):
            bm.faces.new((top_u[ix][iy], top_u[ix + 1][iy], top_u[ix + 1][iy + 1], top_u[ix][iy + 1])).material_index = 2
            bm.faces.new((bot_u[ix][iy], bot_u[ix][iy + 1], bot_u[ix + 1][iy + 1], bot_u[ix + 1][iy])).material_index = 0
    for fx in [-0.692, -0.448, -0.160, 0.160, 0.448, 0.692]:
        yb_back = y_std_line(fx) + 0.004
        top_z = 0.340 if abs(fx) < 0.32 else 0.420
        base3d.bm_add_prism_x(bm, fx - 0.009, fx + 0.009, 2.04, yb_back, 0.214, 0.252, 0.218, top_z, mat_idx=0)
        base3d.bm_add_box(bm, fx, 0.5 * (2.06 + yb_back), 0.212, 0.008, yb_back - 2.06, 0.005, mat_idx=1)

    return finalize_mesh_obj(name, bm, mat_list, mats, sharp_deg=34.0)


def build_active_rear_diffuser_suite(mats):
    diff_wide = _build_wide_diffuser_mesh("etk800_ev_diffuser_R_wide_active_mesh", cut_tow=False, mats=mats)
    diff_wide_cut = _build_wide_diffuser_mesh("etk800_ev_diffuser_R_wide_active_cut_mesh", cut_tow=True, mats=mats)
    diff_std = _build_std_diffuser_mesh("etk800_ev_diffuser_R_std_active_mesh", mats=mats)

    # Shared Active Carbon Venturi Flaps (hinged cleanly inside sealed tunnel roof!)
    flap_mats = [
        "etk800_ev_carbon",        # 0
        "etk800_ev_gloss_black",   # 1
        "etk800_ev_satin_chrome",  # 2
        "etk800_ev_aluminum_dark", # 3
    ]
    bm_f = bmesh.new()
    y_h, z_h = REAR_DIFF_PIVOT.y, REAR_DIFF_PIVOT.z
    tunnels = [(-0.430, -0.178), (-0.142, 0.142), (0.178, 0.430)]
    for x0, x1 in tunnels:
        xm = 0.5 * (x0 + x1)
        y_end = 2.340 - 0.22 * (xm * xm)
        base3d.bm_add_prism_x(bm_f, x0, x1, y_h - 0.004, y_end, z_h - 0.006, z_h + 0.006, z_h - 0.0055, z_h + 0.0055, mat_idx=0)
        base3d.bm_add_box(bm_f, xm, y_end - 0.003, z_h, (x1 - x0) - 0.006, 0.012, 0.010, mat_idx=1)
        base3d.bm_add_tube(bm_f, [(x0 - 0.006, y_h, z_h), (x1 + 0.006, y_h, z_h)], 0.0055, segs=12, mat_idx=2)
        base3d.bm_add_box(bm_f, xm, y_h + 0.065, z_h + 0.005, 0.020, 0.022, 0.010, mat_idx=3)
        base3d.bm_add_tube(bm_f, [(xm, y_h + 0.065, z_h + 0.005), (xm, y_h + 0.055, z_h + 0.038)], 0.0045, segs=10, mat_idx=2)

    flap_obj = finalize_mesh_obj("etk800_ev_diffuser_R_flaps_mesh", bm_f, flap_mats, mats, sharp_deg=36.0)
    flap_pivot = REAR_DIFF_PIVOT.copy()
    for v in flap_obj.data.vertices:
        v.co -= flap_pivot
    flap_obj.location = flap_pivot
    flap_obj["rest_pivot"] = tuple(flap_pivot)

    return diff_wide, diff_wide_cut, diff_std, flap_obj


# ---------------------------------------------------------------------------
# 4. Kinematic Pose Driver & BVHTree Gate (4-Bar Rearward+Upward + Upright Fins)
# ---------------------------------------------------------------------------

def set_aero_pose(
    wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps,
    sample_z, sample_inner_z, mats,
    d_alpha_deg, spread_m, c_elev_m, fold_deg, pitch_deg, flap_drop_deg
):
    _, _, _, theta0, _ = get_rear_4bar_kinematics(sample_z, sample_inner_z)
    alpha = theta0 + math.radians(d_alpha_deg)
    dy = REAR_ARM_LEN * (math.cos(theta0) - math.cos(alpha))
    dz = REAR_ARM_LEN * (math.sin(alpha) - math.sin(theta0))

    pivot_w = REAR_WING_PIVOT
    move_vec = Vector((0.0, dy, dz))
    rot_pitch = Matrix.Rotation(math.radians(pitch_deg), 4, "X")

    def place_wing_part(obj, dx=0.0, dz_loc=0.0, use_pitch=True):
        rot = rot_pitch if use_pitch else Matrix.Identity(4)
        obj.matrix_world = Matrix.Translation(pivot_w + move_vec) @ rot @ Matrix.Translation(Vector((dx, 0.0, dz_loc)) - pivot_w)

    place_wing_part(wing_C, 0.0, c_elev_m - CENTER_STOW_DROP, use_pitch=True)
    place_wing_part(wing_L, -spread_m, 0.0, use_pitch=True)
    place_wing_part(wing_R, +spread_m, 0.0, use_pitch=True)
    place_wing_part(carriage, 0.0, 0.0, use_pitch=False)

    # Single-axis interlock on already-upright fins: fold inward (-sx*fold_deg around Y) OR pitch (+pitch_deg around X)!
    for fin_obj, sx in [(fin_L, -1.0), (fin_R, +1.0)]:
        rp = Vector(fin_obj["rest_pivot"])
        if fold_deg > 0.5:
            ang_fold = -sx * math.radians(fold_deg)
            fin_obj.matrix_world = (
                Matrix.Translation(rp + Vector((sx * spread_m, dy, dz)))
                @ Matrix.Rotation(ang_fold, 4, "Y")
            )
        else:
            fin_obj.matrix_world = (
                Matrix.Translation(pivot_w + move_vec)
                @ rot_pitch
                @ Matrix.Translation(rp + Vector((sx * spread_m, 0.0, 0.0)) - pivot_w)
            )

    arm_L, arm_R = update_4bar_arms_mesh(arm_L, arm_R, sample_z, sample_inner_z, mats, d_alpha_deg=d_alpha_deg)

    rp_d = Vector(diff_flaps["rest_pivot"])
    diff_flaps.matrix_world = Matrix.Translation(rp_d) @ Matrix.Rotation(-math.radians(flap_drop_deg), 4, "X")
    return arm_L, arm_R


def check_stage_bvh(stage_label, objs_to_check, ref_trees):
    deps = bpy.context.evaluated_depsgraph_get()
    hits_found = 0
    for obj in objs_to_check:
        eo = obj.evaluated_get(deps)
        me = eo.to_mesh()
        me.transform(obj.matrix_world)
        bm = bmesh.new()
        bm.from_mesh(me)
        ev_tree = BVHTree.FromBMesh(bm)
        bm.free()
        eo.to_mesh_clear()
        for rname, rtree in ref_trees.items():
            ov = ev_tree.overlap(rtree)
            if ov:
                print(f"  WARN [{stage_label}] {obj.name} overlaps {rname}: {len(ov)} tris")
                hits_found += len(ov)
    print(f"STAGE_BVH [{stage_label}]: total_overlaps={hits_found}")
    return hits_found


# ---------------------------------------------------------------------------
# 5. Showroom Rear Car Context & Cycles CPU Renders
# ---------------------------------------------------------------------------

def build_rear_car_context(van):
    body_mat = bpy.data.materials.new("_ctx_body_paint")
    if body_mat.node_tree is None and hasattr(body_mat, "use_nodes"):
        body_mat.use_nodes = True
    b0 = body_mat.node_tree.nodes.get("Principled BSDF")
    b0.inputs["Base Color"].default_value = (0.065, 0.145, 0.125, 1.0)
    b0.inputs["Metallic"].default_value = 0.35
    b0.inputs["Roughness"].default_value = 0.14

    trim_mat = bpy.data.materials.new("_ctx_black_trim")
    if trim_mat.node_tree is None and hasattr(trim_mat, "use_nodes"):
        trim_mat.use_nodes = True
    b1 = trim_mat.node_tree.nodes.get("Principled BSDF")
    b1.inputs["Base Color"].default_value = (0.03, 0.03, 0.035, 1.0)
    b1.inputs["Roughness"].default_value = 0.55

    glass_mat = bpy.data.materials.new("_ctx_rear_glass")
    if glass_mat.node_tree is None and hasattr(glass_mat, "use_nodes"):
        glass_mat.use_nodes = True
    b2 = glass_mat.node_tree.nodes.get("Principled BSDF")
    b2.inputs["Base Color"].default_value = (0.015, 0.02, 0.025, 1.0)
    b2.inputs["Roughness"].default_value = 0.04
    b2.inputs["Metallic"].default_value = 0.15

    light_mat = bpy.data.materials.new("_ctx_taillight")
    if light_mat.node_tree is None and hasattr(light_mat, "use_nodes"):
        light_mat.use_nodes = True
    b3 = light_mat.node_tree.nodes.get("Principled BSDF")
    b3.inputs["Base Color"].default_value = (0.34, 0.008, 0.008, 1.0)
    b3.inputs["Metallic"].default_value = 0.25
    b3.inputs["Roughness"].default_value = 0.06
    if "Coat Weight" in b3.inputs:
        b3.inputs["Coat Weight"].default_value = 1.0
        b3.inputs["Coat Roughness"].default_value = 0.04
    if "Emission Color" in b3.inputs:
        b3.inputs["Emission Color"].default_value = (0.60, 0.01, 0.01, 1.0)
        b3.inputs["Emission Strength"].default_value = 0.22

    ctx_specs = [
        ("etk800_body_sedan", 0.65, None),
        ("etk800_bumper_R_sport", None, body_mat),
        ("etk800_taillight_euro_L", None, light_mat),
        ("etk800_taillight_euro_R", None, light_mat),
        ("etk800_tailgatelight_L", None, light_mat),
        ("etk800_tailgatelight_R", None, light_mat),
        ("etk800_taillightframe_L", None, trim_mat),
        ("etk800_taillightframe_R", None, trim_mat),
    ]
    objs = []
    for nm, ymin, fixed_mat in ctx_specs:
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
            elif "glass" in mk or "windshield" in mk:
                m_obj = glass_mat
            elif "extra" in mk:
                m_obj = body_mat
            else:
                m_obj = trim_mat
            if m_obj not in used_mats:
                used_mats.append(m_obj)
            midx = used_mats.index(m_obj)
            for i0, i1, i2 in tris:
                if ymin is not None and (pts[i0][1] + pts[i1][1] + pts[i2][1]) / 3.0 < ymin:
                    continue
                try:
                    f = bm.faces.new((vl[i0], vl[i1], vl[i2]))
                    f.material_index = midx
                    f.smooth = True
                except ValueError:
                    pass
        me = bpy.data.meshes.new(f"_ctx_{nm}")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        for m in used_mats:
            me.materials.append(m)
        obj = bpy.data.objects.new(f"_ctx_{nm}", me)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)
    return objs


def setup_aero_studio():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 800
    sc.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("AeroStudioWorld")
    if world.node_tree is None and hasattr(world, "use_nodes"):
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.16, 0.19, 1.0)
    bg.inputs["Strength"].default_value = 1.5
    sc.world = world

    for lname, loc, eng in [
        ("Key_TopRear", (-1.8, 3.8, 2.3), 750),
        ("Fill_Right", (2.0, 3.2, 1.5), 550),
        ("Low_Diffuser", (-0.3, 3.3, 0.16), 420),
        ("Rim_Top", (0.0, 1.5, 2.6), 420),
    ]:
        ld = bpy.data.lights.new(lname, type="POINT")
        ld.energy = eng
        lo = bpy.data.objects.new(lname, ld)
        lo.location = loc
        sc.collection.objects.link(lo)


def render_cam(out_png, cam_pos, target_pos, lens=40.0):
    cam_data = bpy.data.cameras.new("_aero_cam")
    cam_data.lens = lens
    cam_obj = bpy.data.objects.new("_aero_cam", cam_data)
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

    tex_paths = generate_carbon_pbr_textures()
    mats = make_aero_materials(tex_paths)

    van_uv = base3d.load_vanilla_meshes_with_uvs(["etk800_trunk_sedan"])
    trunk_pts, trunk_by_mat_uvs = van_uv["etk800_trunk_sedan"]
    _ot, _it, sample_z, sample_inner_z, sample_trunk_uvs = make_trunk_surface_and_uv_samplers(trunk_pts, trunk_by_mat_uvs)

    van = base3d.load_vanilla_meshes([
        "etk800_body_sedan",
        "etk800_bumper_R_sport",
        "etk800_taillight_euro_L",
        "etk800_taillight_euro_R",
        "etk800_tailgatelight_L",
        "etk800_tailgatelight_R",
        "etk800_taillightframe_L",
        "etk800_taillightframe_R",
    ])

    trunk_obj = build_recessed_trunk_obj(trunk_pts, trunk_by_mat_uvs, sample_z, sample_inner_z, mats)
    wing_C = build_unified_wing_section("etk800_ev_wing_C_mesh", -WING_C_HALF_W, WING_C_HALF_W, sample_z, sample_trunk_uvs, True, mats, nx=14, ny=10)
    wing_L = build_unified_wing_section("etk800_ev_wing_L_mesh", -(BAY_HALF_W - 0.0018), -0.0006, sample_z, sample_trunk_uvs, False, mats, nx=22, ny=10, tip_cap_side=-1.0)
    wing_R = build_unified_wing_section("etk800_ev_wing_R_mesh", 0.0006, BAY_HALF_W - 0.0018, sample_z, sample_trunk_uvs, False, mats, nx=22, ny=10, tip_cap_side=+1.0)
    fin_L = build_wing_fin_obj("etk800_ev_wing_fin_L_mesh", -1.0, sample_z, mats)
    fin_R = build_wing_fin_obj("etk800_ev_wing_fin_R_mesh", +1.0, sample_z, mats)
    carriage = build_wing_carriage_obj(sample_z, sample_inner_z, mats)
    arm_L = build_4bar_arms_mesh("etk800_ev_wing_arm_L_mesh", -1.0, sample_z, sample_inner_z, mats, d_alpha_deg=0.0)
    arm_R = build_4bar_arms_mesh("etk800_ev_wing_arm_R_mesh", +1.0, sample_z, sample_inner_z, mats, d_alpha_deg=0.0)
    diff_wide, diff_wide_cut, diff_std, diff_flaps = build_active_rear_diffuser_suite(mats)
    diff_wide_cut.hide_render = True
    diff_std.hide_render = True

    ref_trees = {}
    for rn in ["etk800_body_sedan"]:
        rpts, rbm = van[rn]
        bm_r = bmesh.new()
        rv = [bm_r.verts.new(p) for p in rpts]
        bm_r.verts.ensure_lookup_table()
        for tris in rbm.values():
            for i0, i1, i2 in tris:
                if (rpts[i0][1] + rpts[i1][1] + rpts[i2][1]) / 3.0 > 1.45:
                    try:
                        bm_r.faces.new((rv[i0], rv[i1], rv[i2]))
                    except ValueError:
                        pass
        ref_trees[rn] = BVHTree.FromBMesh(bm_r)
        bm_r.free()

    # Export rest closed pose COLLADA 1.4.1
    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 0.0, 0.0, 0.0, 90.0, 0.0, 0.0)
    aero_objs = [trunk_obj, wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_wide, diff_flaps]
    h0 = check_stage_bvh("Stage0_Closed", [wing_C, wing_L, wing_R, fin_L, fin_R], ref_trees)
    base3d.export_objects_collada_141(aero_objs, os.path.join(OUT_DIR, "etk800_ev_active_rear_aero_hq.dae"))

    build_rear_car_context(van)
    setup_aero_studio()

    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 86.0, SPREAD_M, CENTER_STOW_DROP, 0.0, 20.0, 16.0)
    h3 = check_stage_bvh("Stage3_Sport", [wing_C, wing_L, wing_R, fin_L, fin_R], ref_trees)
    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 88.0, SPREAD_M, CENTER_STOW_DROP, 0.0, 46.0, 24.0)
    h4 = check_stage_bvh("Stage4_Airbrake", [wing_C, wing_L, wing_R, fin_L, fin_R], ref_trees)

    cam_main = (-1.65, 4.35, 1.30)
    tgt_main = (0.0, 2.15, 0.68)

    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 0.0, 0.0, 0.0, 90.0, 0.0, 0.0)
    render_cam(os.path.join(OUT_DIR, "preview_01_closed_flush.png"), cam_main, tgt_main, lens=35.0)

    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 64.0, SPREAD_M, CENTER_STOW_DROP, 0.0, 8.0, 8.0)
    render_cam(os.path.join(OUT_DIR, "preview_02_stage1_2_lifted_wide.png"), cam_main, tgt_main, lens=35.0)

    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 86.0, SPREAD_M, CENTER_STOW_DROP, 0.0, 20.0, 16.0)
    render_cam(os.path.join(OUT_DIR, "preview_03_stage3_full_deployed.png"), cam_main, tgt_main, lens=35.0)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT_DIR, "etk800_ev_active_rear_aero_hq.blend"))

    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 88.0, SPREAD_M, CENTER_STOW_DROP, 0.0, 46.0, 24.0)
    render_cam(os.path.join(OUT_DIR, "preview_04_stage4_airbrake.png"), cam_main, tgt_main, lens=35.0)

    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 86.0, SPREAD_M, CENTER_STOW_DROP, 0.0, 20.0, 16.0)
    render_cam(os.path.join(OUT_DIR, "preview_05_closeup_details.png"), (-0.88, 3.30, 1.18), (-0.04, 2.22, 1.05), lens=42.0)

    arm_L, arm_R = set_aero_pose(wing_C, wing_L, wing_R, fin_L, fin_R, carriage, arm_L, arm_R, diff_flaps, sample_z, sample_inner_z, mats, 88.0, SPREAD_M, CENTER_STOW_DROP, 0.0, 46.0, 22.0)
    render_cam(os.path.join(OUT_DIR, "preview_06_diffuser_closeup.png"), (-0.82, 3.25, 0.40), (0.0, 2.26, 0.28), lens=42.0)

    print(f"AERO_HQ_DONE: overlaps={(h0, h3, h4)} exported {len(aero_objs)} objects + 6 previews to {OUT_DIR}")


if __name__ == "__main__":
    main()
