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

OUT_DIR = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\assets\blender\rear_eaxle_hq"
TEX_DIR = os.path.join(OUT_DIR, "textures")

REAR_VANILLA_CHECK_NAMES = [
    "etk800_subframe_R",
    "etk800_subframe_R_wide",
    "etk800_halfshaft_R",
    "etk800_halfshaft_R_wide",
    "etk800_swaybar_R",
    "etk800_swaybar_R_wide",
    "etk800_lowerarm_R",
    "etk800_lowerarm_R_wide",
    "etk800_upperarm_R",
    "etk800_upperarm_R_wide",
    "etk800_spring_R",
    "etk800_spring_R_wide",
    "etk800_shock_R",
    "etk800_shock_R_wide",
    "etk800_body_sedan",
    "etk800_body",
]

# 5x7 crisp pixel bitmap glyphs for procedural HV warning placard texture (zero external fonts).
BITMAP_FONT = {
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
    "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "G": ["01111", "10000", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "e": ["00000", "00000", "01110", "10001", "11111", "10000", "01111"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
}


def write_png_rgba(path, img_uint8):
    """Write a HxWx4 RGBA numpy array to disk as uncompressed/zlib PNG."""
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


def draw_text(img, text, x0, y0, scale, color_rgba):
    cursor = x0
    for ch in text:
        glyph = BITMAP_FONT.get(ch, BITMAP_FONT[" "])
        for row_i, row in enumerate(glyph):
            for col_i, bit in enumerate(row):
                if bit == "1":
                    yy0 = y0 + row_i * scale
                    xx0 = cursor + col_i * scale
                    img[yy0:yy0 + scale, xx0:xx0 + scale] = color_rgba
        cursor += 6 * scale


def generate_pbr_textures():
    """Generate 1024x1024 procedural automotive PBR textures into textures/."""
    os.makedirs(TEX_DIR, exist_ok=True)
    size = 1024
    rng = np.random.default_rng(80085)

    # 1. Sand-cast aluminum heightfield -> tangent-space normal & roughness map
    fine = rng.normal(0.0, 1.0, (size, size)).astype(np.float32)
    # Multi-scale isotropic blur approximation by rolled neighborhood average
    coarse = (
        fine
        + np.roll(fine, 2, axis=0) + np.roll(fine, -2, axis=0)
        + np.roll(fine, 2, axis=1) + np.roll(fine, -2, axis=1)
        + np.roll(fine, 5, axis=0) + np.roll(fine, -5, axis=1)
    ) / 7.0
    height = 0.55 * fine + 0.45 * coarse
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    strength = 0.22
    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(nx)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm_img = np.empty((size, size, 4), dtype=np.uint8)
    nrm_img[:, :, 0] = np.clip((nx * inv_len * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    nrm_img[:, :, 1] = np.clip((ny * inv_len * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    nrm_img[:, :, 2] = np.clip((nz * inv_len * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    nrm_img[:, :, 3] = 255
    alu_n_path = os.path.join(TEX_DIR, "etk800_ev_cast_alu_n.normal.png")
    write_png_rgba(alu_n_path, nrm_img)

    rough_val = np.clip(0.42 + coarse * 0.055, 0.24, 0.62)
    r_gray = (rough_val * 255.0).astype(np.uint8)
    r_img = np.stack([r_gray, r_gray, r_gray, np.full_like(r_gray, 255)], axis=-1)
    alu_r_path = os.path.join(TEX_DIR, "etk800_ev_cast_alu_r.data.png")
    write_png_rgba(alu_r_path, r_img)

    # 2. HV corrugated loom normal map (ribbed rings along UV.x)
    u_coords = np.linspace(0.0, 24.0 * 2.0 * math.pi, size, dtype=np.float32)
    rib_wave = np.sin(u_coords)[None, :]
    rib_dx = np.cos(u_coords)[None, :] * 0.72
    inv_l2 = 1.0 / np.sqrt(rib_dx * rib_dx + 1.0)
    hv_n = np.empty((size, size, 4), dtype=np.uint8)
    hv_n[:, :, 0] = np.broadcast_to(np.clip((-rib_dx * inv_l2 * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8), (size, size))
    hv_n[:, :, 1] = 128
    hv_n[:, :, 2] = np.broadcast_to(np.clip((inv_l2 * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8), (size, size))
    hv_n[:, :, 3] = 255
    hv_n_path = os.path.join(TEX_DIR, "etk800_ev_hv_corrugated_n.normal.png")
    write_png_rgba(hv_n_path, hv_n)

    # 3. OEM HV Warning & ETK eDRIVE nameplate albedo map (1024x1024)
    lbl = np.zeros((size, size, 4), dtype=np.uint8)
    lbl[:, :] = [20, 22, 26, 255]  # Anodized dark backing border
    lbl[44:size - 44, 44:size - 44] = [238, 178, 12, 255]  # Safety HV yellow plate
    lbl[64:290, 64:size - 64] = [22, 25, 30, 255]  # Top header dark band
    # Blue OEM accent bar under header
    lbl[290:312, 64:size - 64] = [18, 126, 226, 255]
    # Header text: ETK eDRIVE
    draw_text(lbl, "ETK eDRIVE", 110, 122, scale=14, color_rgba=[238, 244, 250, 255])
    # Caution triangle on left
    tri_cx, tri_y0, tri_y1 = 230, 390, 880
    for yy in range(tri_y0, tri_y1):
        t = (yy - tri_y0) / float(tri_y1 - tri_y0)
        half_w = int(t * 165)
        lbl[yy, tri_cx - half_w:tri_cx + half_w] = [18, 20, 22, 255]
        if 14 < (yy - tri_y0) < (tri_y1 - tri_y0 - 24):
            ihw = max(0, int((yy - tri_y0 - 26) / float(tri_y1 - tri_y0) * 140))
            lbl[yy, tri_cx - ihw:tri_cx + ihw] = [242, 182, 12, 255]
    # Crisp zig-zag lightning bolt inside triangle
    for yy in range(470, 795):
        if yy < 625:
            t = (yy - 470) / 155.0
            cx = int(248 - t * 44)
            hw = int(28 - t * 8)
        elif yy < 650:
            cx = 228
            hw = 44
        else:
            t = (yy - 650) / 145.0
            cx = int(252 - t * 42)
            hw = int(32 * (1.0 - t * 0.85))
        lbl[yy, cx - hw:cx + hw] = [18, 20, 22, 255]

    draw_text(lbl, "HIGH", 440, 405, scale=17, color_rgba=[18, 20, 22, 255])
    draw_text(lbl, "VOLTAGE", 440, 560, scale=11, color_rgba=[18, 20, 22, 255])
    draw_text(lbl, "800V DC", 440, 720, scale=12, color_rgba=[185, 22, 18, 255])
    lbl[885:905, 440:size - 80] = [18, 20, 22, 255]

    lbl_path = os.path.join(TEX_DIR, "etk800_ev_hv_label_b.color.png")
    write_png_rgba(lbl_path, lbl)

    return {
        "alu_n": alu_n_path,
        "alu_r": alu_r_path,
        "hv_n": hv_n_path,
        "lbl_b": lbl_path,
    }


def make_hq_materials(tex_paths):
    """Create Cycles/BeamNG-aligned PBR materials without Blender deprecation warnings."""
    specs = {
        "etk800_ev_aluminum_cast": ((0.54, 0.56, 0.59, 1.0), 0.82, 0.42, 0.0),
        "etk800_ev_aluminum_dark": ((0.14, 0.15, 0.17, 1.0), 0.86, 0.30, 0.0),
        "etk800_ev_satin_chrome": ((0.74, 0.77, 0.81, 1.0), 0.94, 0.20, 0.0),
        "etk800_ev_hv_orange": ((0.95, 0.28, 0.02, 1.0), 0.05, 0.36, 0.0),
        "etk800_ev_rubber_seal": ((0.032, 0.034, 0.036, 1.0), 0.00, 0.84, 0.0),
        "etk800_ev_matte_plastic": ((0.055, 0.058, 0.064, 1.0), 0.02, 0.65, 0.0),
        "etk800_ev_blue_accent": ((0.06, 0.52, 0.92, 1.0), 0.58, 0.18, 0.8),
        "etk800_ev_perf_red": ((0.72, 0.06, 0.07, 1.0), 0.72, 0.22, 0.7),
        "etk800_ev_hv_label": ((0.92, 0.72, 0.05, 1.0), 0.10, 0.32, 0.5),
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
            bsdf.inputs["Coat Roughness"].default_value = 0.08

        if mname == "etk800_ev_aluminum_cast":
            img_n = bpy.data.images.load(tex_paths["alu_n"])
            img_n.colorspace_settings.name = "Non-Color"
            tn = nt.nodes.new("ShaderNodeTexImage")
            tn.image = img_n
            nmap = nt.nodes.new("ShaderNodeNormalMap")
            nmap.inputs["Strength"].default_value = 0.35
            nt.links.new(tn.outputs["Color"], nmap.inputs["Color"])
            nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

            img_r = bpy.data.images.load(tex_paths["alu_r"])
            img_r.colorspace_settings.name = "Non-Color"
            tr = nt.nodes.new("ShaderNodeTexImage")
            tr.image = img_r
            nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])

        elif mname == "etk800_ev_hv_orange":
            img_hn = bpy.data.images.load(tex_paths["hv_n"])
            img_hn.colorspace_settings.name = "Non-Color"
            thn = nt.nodes.new("ShaderNodeTexImage")
            thn.image = img_hn
            hmap = nt.nodes.new("ShaderNodeNormalMap")
            hmap.inputs["Strength"].default_value = 0.70
            nt.links.new(thn.outputs["Color"], hmap.inputs["Color"])
            nt.links.new(hmap.outputs["Normal"], bsdf.inputs["Normal"])

        elif mname == "etk800_ev_hv_label":
            img_l = bpy.data.images.load(tex_paths["lbl_b"])
            tl = nt.nodes.new("ShaderNodeTexImage")
            tl.image = img_l
            nt.links.new(tl.outputs["Color"], bsdf.inputs["Base Color"])

        mats[mname] = mat
    return mats


# ---------------------------------------------------------------------------
# High-Detail Mechanical BMesh Helpers
# ---------------------------------------------------------------------------

def bm_add_profile_sweep_x(bm, x_rings, mat_idx=0, cap_ends=True):
    """Loft closed multi-point (x, [(y, z), ...]) rings along X axis."""
    rings = []
    for x_pos, pts_yz in x_rings:
        ring = [bm.verts.new((x_pos, y, z)) for (y, z) in pts_yz]
        rings.append(ring)
    n_pts = len(rings[0])
    for r_idx in range(len(rings) - 1):
        r0, r1 = rings[r_idx], rings[r_idx + 1]
        for k in range(n_pts):
            kn = (k + 1) % n_pts
            try:
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                f.material_index = mat_idx
            except ValueError:
                pass
    if cap_ends:
        try:
            f0 = bm.faces.new(list(reversed(rings[0])))
            f0.material_index = mat_idx
        except ValueError:
            pass
        try:
            f1 = bm.faces.new(rings[-1])
            f1.material_index = mat_idx
        except ValueError:
            pass


def circle_yz(cy, cz, ry, rz=None, segs=24, phase=0.0):
    if rz is None:
        rz = ry
    pts = []
    for i in range(segs):
        a = phase + 2.0 * math.pi * i / segs
        pts.append((cy + ry * math.cos(a), cz + rz * math.sin(a)))
    return pts


def rounded_rect_yz(y0, y1, z0, z1, bevel, per_corner=2):
    """Ordered CCW profile around a rounded rectangle in YZ."""
    b = min(bevel, (y1 - y0) * 0.42, (z1 - z0) * 0.42)
    cy0, cy1 = y0 + b, y1 - b
    cz0, cz1 = z0 + b, z1 - b
    corners = [
        (cy1, cz1, 0.0, math.pi * 0.5),
        (cy0, cz1, math.pi * 0.5, math.pi),
        (cy0, cz0, math.pi, math.pi * 1.5),
        (cy1, cz0, math.pi * 1.5, math.pi * 2.0),
    ]
    pts = []
    for cy, cz, a0, a1 in corners:
        for i in range(per_corner + 1):
            a = a0 + (a1 - a0) * (i / float(per_corner))
            pts.append((cy + b * math.cos(a), cz + b * math.sin(a)))
    return pts


def rounded_rect_xy(x0, x1, y0, y1, bevel, per_corner=2):
    b = min(bevel, (x1 - x0) * 0.42, (y1 - y0) * 0.42)
    cx0, cx1 = x0 + b, x1 - b
    cy0, cy1 = y0 + b, y1 - b
    corners = [
        (cx1, cy1, 0.0, math.pi * 0.5),
        (cx0, cy1, math.pi * 0.5, math.pi),
        (cx0, cy0, math.pi, math.pi * 1.5),
        (cx1, cy0, math.pi * 1.5, math.pi * 2.0),
    ]
    pts = []
    for cx, cy, a0, a1 in corners:
        for i in range(per_corner + 1):
            a = a0 + (a1 - a0) * (i / float(per_corner))
            pts.append((cx + b * math.cos(a), cy + b * math.sin(a)))
    return pts


def bm_add_chamfered_box_z(bm, x0, x1, y0, y1, z0, z1, r_xy=0.006, ch_z=0.003, mat_idx=0):
    """Multi-ring extruded chamfered billet housing along Z."""
    b_in = max(r_xy * 0.4, 0.002)
    cz0 = min(z0 + ch_z, (z0 + z1) * 0.5)
    cz1 = max(z1 - ch_z, (z0 + z1) * 0.5)
    outer = rounded_rect_xy(x0, x1, y0, y1, r_xy, per_corner=2)
    inset = rounded_rect_xy(x0 + ch_z, x1 - ch_z, y0 + ch_z, y1 - ch_z, b_in, per_corner=2)
    levels = [(z0, inset), (cz0, outer), (cz1, outer), (z1, inset)]
    rings = [[bm.verts.new((x, y, z)) for (x, y) in prof] for z, prof in levels]
    n = len(rings[0])
    for ri in range(len(rings) - 1):
        r0, r1 = rings[ri], rings[ri + 1]
        for k in range(n):
            kn = (k + 1) % n
            try:
                f = bm.faces.new((r0[k], r0[kn], r1[kn], r1[k]))
                f.material_index = mat_idx
            except ValueError:
                pass
    try:
        fb = bm.faces.new(list(reversed(rings[0])))
        fb.material_index = mat_idx
    except ValueError:
        pass
    try:
        ft = bm.faces.new(rings[-1])
        ft.material_index = mat_idx
    except ValueError:
        pass


def bm_add_hex_bolt(bm, center, axis_vec, r_head=0.0042, h_head=0.0035, mat_idx=2):
    """Add a realistic 6-sided flanged hex bolt oriented along axis_vec."""
    n = Vector(axis_vec).normalized()
    ref = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    t1 = n.cross(ref).normalized()
    t2 = n.cross(t1).normalized()
    c = Vector(center)

    # Collar washer + hex head
    for r, z_lo, z_hi, segs in [
        (r_head * 1.28, 0.0, h_head * 0.28, 10),
        (r_head, h_head * 0.28, h_head, 6),
    ]:
        bot = [bm.verts.new(tuple(c + n * z_lo + (t1 * math.cos(2 * math.pi * i / segs) + t2 * math.sin(2 * math.pi * i / segs)) * r)) for i in range(segs)]
        top = [bm.verts.new(tuple(c + n * z_hi + (t1 * math.cos(2 * math.pi * i / segs) + t2 * math.sin(2 * math.pi * i / segs)) * r)) for i in range(segs)]
        for i in range(segs):
            inext = (i + 1) % segs
            f = bm.faces.new((bot[i], bot[inext], top[inext], top[i]))
            f.material_index = mat_idx
        ft = bm.faces.new(top)
        ft.material_index = mat_idx
        fb = bm.faces.new(list(reversed(bot)))
        fb.material_index = mat_idx


def bm_add_uv_corrugated_tube(bm, uv_layer, points, radius, segs=12, mat_idx=3):
    """Create a smooth swept hose/HV cable with continuous UVs along length."""
    pts = [Vector(p) for p in points]
    rings = []
    cum_u = 0.0
    for idx, p in enumerate(pts):
        if idx == 0:
            tan = (pts[1] - pts[0]).normalized()
        elif idx == len(pts) - 1:
            tan = (pts[-1] - pts[-2]).normalized()
        else:
            tan = (pts[idx + 1] - pts[idx - 1]).normalized()
            cum_u += (pts[idx] - pts[idx - 1]).length
        if idx == len(pts) - 1:
            cum_u += (pts[idx] - pts[idx - 1]).length
        up = Vector((0, 0, 1)) if abs(tan.z) < 0.92 else Vector((1, 0, 0))
        b1 = tan.cross(up).normalized()
        b2 = tan.cross(b1).normalized()
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            vco = p + (b1 * math.cos(ang) + b2 * math.sin(ang)) * radius
            ring.append(bm.verts.new(vco))
        rings.append((ring, cum_u * 6.5))

    for ri in range(len(rings) - 1):
        r0, u0 = rings[ri]
        r1, u1 = rings[ri + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = mat_idx
                f.loops[0][uv_layer].uv = (u0, s / float(segs))
                f.loops[1][uv_layer].uv = (u0, (s + 1) / float(segs))
                f.loops[2][uv_layer].uv = (u1, (s + 1) / float(segs))
                f.loops[3][uv_layer].uv = (u1, s / float(segs))
            except ValueError:
                pass
    for cap_verts, rev in [(rings[0][0], True), (rings[-1][0], False)]:
        try:
            fc = bm.faces.new(list(reversed(cap_verts)) if rev else cap_verts)
            fc.material_index = mat_idx
            for lp in fc.loops:
                lp[uv_layer].uv = (0.5, 0.5)
        except ValueError:
            pass


def bm_add_cv_stub(bm, side_sign, mat_alu, mat_steel, mat_seal, mat_bolt):
    """Build tapered bearing neck + Viton seal + 6-bolt CV cup mating X=±0.0965."""
    cy, cz = 1.4100, 0.3300
    x_globe = side_sign * 0.062
    x_neck = side_sign * 0.083
    x_seal = side_sign * 0.089
    x_cup = side_sign * 0.0965

    def ring_x(x, r):
        return (x, circle_yz(cy, cz, r, r, segs=24))

    # Tapered cast differential neck
    prof_alu = sorted([ring_x(x_globe, 0.056), ring_x(x_neck, 0.044)], key=lambda t: t[0])
    bm_add_profile_sweep_x(bm, prof_alu, mat_idx=mat_alu, cap_ends=False)

    # Rubber dust / oil seal lip
    prof_seal = sorted([ring_x(x_neck, 0.042), ring_x(x_seal, 0.041)], key=lambda t: t[0])
    bm_add_profile_sweep_x(bm, prof_seal, mat_idx=mat_seal, cap_ends=False)

    # Machined steel 6-bolt tripod CV adapter flange ending right at |X|=0.0965
    prof_steel = sorted([ring_x(x_seal, 0.0398), ring_x(x_cup, 0.0395), ring_x(side_sign * 0.094, 0.024)], key=lambda t: t[0])
    bm_add_profile_sweep_x(bm, prof_steel, mat_idx=mat_steel, cap_ends=True)

    # 6 M10 CV cup flange bolts tucked just inside x_cup
    bolt_x = side_sign * 0.092
    for bi in range(6):
        ang = math.pi / 6.0 + bi * (math.pi / 3.0)
        by = cy + 0.0335 * math.cos(ang)
        bz = cz + 0.0335 * math.sin(ang)
        bm_add_hex_bolt(bm, (bolt_x, by, bz), (side_sign, 0.0, 0.0), r_head=0.0036, h_head=0.0032, mat_idx=mat_bolt)


def bm_add_finned_motor_barrel(
    bm, x0, x1, cy, cz, r_core, r_fin, fin_count, mat_alu, mat_dark, mat_steel, mat_accent,
    drive_on_right=True, add_terminal_top=True, flush_drive_end=True
):
    """Build a detailed radial-flux traction motor with chamfered fins, bolted end-bells, resolver boss, accent ring, and coolant fittings."""
    segs = 24
    L = x1 - x0
    x_core0 = x0 + 0.022
    x_core1 = x1 - 0.022

    # End-bell 0 (left) stepped lathe contour
    r_bell = r_core * 0.94
    r_cap = r_core * 0.62
    bell_left = []
    if not (flush_drive_end and not drive_on_right):
        bell_left.append((x0 - 0.007, circle_yz(cy, cz, r_cap * 0.52, r_cap * 0.52, segs)))
    bell_left.extend([
        (x0, circle_yz(cy, cz, r_cap, r_cap, segs)),
        (x0 + 0.008, circle_yz(cy, cz, r_bell, r_bell, segs)),
        (x_core0, circle_yz(cy, cz, r_core * 1.03, r_core * 1.03, segs)),
    ])
    bm_add_profile_sweep_x(bm, bell_left, mat_idx=mat_dark if not drive_on_right else mat_alu, cap_ends=True)

    # Central finned stator jacket: alternating chamfered cooling fin disks & deep root grooves
    jacket_rings = [(x_core0, circle_yz(cy, cz, r_core, r_core, segs))]
    fin_span = (x_core1 - 0.016) - (x_core0 + 0.016)
    step = fin_span / float(fin_count)
    for fi in range(fin_count):
        fx0 = x_core0 + 0.016 + fi * step
        fx1 = fx0 + step * 0.56
        ch = step * 0.10
        jacket_rings.extend([
            (fx0, circle_yz(cy, cz, r_core, r_core, segs)),
            (fx0 + ch, circle_yz(cy, cz, r_fin, r_fin, segs)),
            (fx1 - ch, circle_yz(cy, cz, r_fin, r_fin, segs)),
            (fx1, circle_yz(cy, cz, r_core, r_core, segs)),
        ])
    jacket_rings.append((x_core1, circle_yz(cy, cz, r_core, r_core, segs)))
    bm_add_profile_sweep_x(bm, jacket_rings, mat_idx=mat_alu, cap_ends=True)

    # Anodized EV model-tier accent band embedded cleanly between stator core and non-drive end-bell
    band_x0 = x0 + 0.012 if drive_on_right else x1 - 0.022
    band_x1 = band_x0 + 0.010
    bm_add_profile_sweep_x(
        bm,
        [
            (band_x0, circle_yz(cy, cz, r_core * 1.015, r_core * 1.015, segs)),
            (band_x1, circle_yz(cy, cz, r_core * 1.015, r_core * 1.015, segs)),
        ],
        mat_idx=mat_accent,
        cap_ends=True,
    )

    # End-bell 1 (right) stepped lathe contour
    bell_right = [
        (x_core1, circle_yz(cy, cz, r_core * 1.03, r_core * 1.03, segs)),
        (x1 - 0.008, circle_yz(cy, cz, r_bell, r_bell, segs)),
        (x1, circle_yz(cy, cz, r_cap, r_cap, segs)),
    ]
    if not (flush_drive_end and drive_on_right):
        bell_right.append((x1 + 0.007, circle_yz(cy, cz, r_cap * 0.52, r_cap * 0.52, segs)))
    bm_add_profile_sweep_x(bm, bell_right, mat_idx=mat_alu if drive_on_right else mat_dark, cap_ends=True)

    # Non-drive end-bell resolver/encoder sensor boss + 6 radial stiffening ribs + 6 M8 bolts
    nd_sign = -1.0 if drive_on_right else 1.0
    nd_x_base = (x0 - 0.006) if drive_on_right else (x1 + 0.006)
    nd_x_tip = nd_x_base + nd_sign * 0.009
    boss_rings = sorted([
        (nd_x_base, circle_yz(cy, cz, 0.022, 0.022, 16)),
        (nd_x_tip - nd_sign * 0.002, circle_yz(cy, cz, 0.021, 0.021, 16)),
        (nd_x_tip, circle_yz(cy, cz, 0.015, 0.015, 16)),
    ], key=lambda t: t[0])
    bm_add_profile_sweep_x(bm, boss_rings, mat_idx=mat_dark, cap_ends=True)
    for bi in range(6):
        ang = bi * (math.pi / 3.0)
        ca, sa = math.cos(ang), math.sin(ang)
        # Outward M8 bolt on non-drive end-bell face
        bm_add_hex_bolt(
            bm,
            (nd_x_base, cy + r_cap * 0.72 * ca, cz + r_cap * 0.72 * sa),
            (nd_sign, 0.0, 0.0),
            r_head=0.0030,
            h_head=0.0026,
            mat_idx=mat_steel,
        )
        # Radial cast stiffening web between resolver hub and outer cap chamfer
        ry_mid = cy + (0.026) * ca
        rz_mid = cz + (0.026) * sa
        rx0 = min(nd_x_base, nd_x_base + nd_sign * 0.005)
        rx1 = max(nd_x_base, nd_x_base + nd_sign * 0.005)
        dy_rib = 0.0022 * abs(sa) + 0.008 * abs(ca)
        dz_rib = 0.0022 * abs(ca) + 0.008 * abs(sa)
        bm_add_chamfered_box_z(bm, rx0, rx1, ry_mid - dy_rib, ry_mid + dy_rib, rz_mid - dz_rib, rz_mid + dz_rib, 0.001, 0.0005, mat_idx=mat_alu)

    # Flange M8 bolt rings on both end-bells
    for bx, sign in [(x_core0 - 0.003, -1.0), (x_core1 + 0.003, 1.0)]:
        for bi in range(8):
            ang = bi * (2.0 * math.pi / 8.0) + 0.2
            bm_add_hex_bolt(
                bm,
                (bx, cy + r_bell * 0.94 * math.cos(ang), cz + r_bell * 0.94 * math.sin(ang)),
                (sign, 0.0, 0.0),
                r_head=0.0035,
                h_head=0.003,
                mat_idx=mat_steel,
            )

    # Twin CNC coolant fittings protruding cleanly toward forward lower edge
    for cx_fit in [x0 + L * 0.30, x0 + L * 0.70]:
        bm_add_hex_bolt(bm, (cx_fit, cy - r_core + 0.002, cz + 0.015), (0.0, -1.0, 0.25), r_head=0.007, h_head=0.014, mat_idx=mat_steel)

    # Integrated top HV phase lug terminal turret
    if add_terminal_top:
        tcx = (x0 + x1) * 0.5
        bm_add_chamfered_box_z(bm, tcx - 0.036, tcx + 0.036, cy - 0.022, cy + 0.030, cz + r_core * 0.75, cz + r_fin + 0.020, 0.008, 0.003, mat_idx=mat_dark)
        for bx in [tcx - 0.026, tcx + 0.026]:
            for by in [cy - 0.014, cy + 0.022]:
                bm_add_hex_bolt(bm, (bx, by, cz + r_fin + 0.020), (0.0, 0.0, 1.0), r_head=0.0028, h_head=0.0025, mat_idx=mat_steel)


def create_hq_object(name, bm, mats, smooth=True):
    """Convert bmesh to Blender mesh with explicit sharp split edges (>38 deg), weighted normals, and UVChannel_1."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    sharp_thresh = math.radians(38.0)
    for f in bm.faces:
        f.smooth = bool(smooth)
    if smooth:
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > sharp_thresh:
                e.smooth = False
            else:
                e.smooth = True

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()

    mat_order = [
        "etk800_ev_aluminum_cast",   # 0
        "etk800_ev_aluminum_dark",   # 1
        "etk800_ev_satin_chrome",    # 2
        "etk800_ev_hv_orange",       # 3
        "etk800_ev_rubber_seal",     # 4
        "etk800_ev_matte_plastic",   # 5
        "etk800_ev_blue_accent",     # 6
        "etk800_ev_perf_red",        # 7
        "etk800_ev_hv_label",        # 8
    ]
    for mname in mat_order:
        me.materials.append(mats[mname])

    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)

    if smooth:
        wn = obj.modifiers.new(name="WeightedNormals", type="WEIGHTED_NORMAL")
        wn.keep_sharp = True

    return obj


def uv_triplanar_fill(bm, uv_layer, scale=3.5):
    """Assign clean box-projected UVs to any face lacking custom UVs."""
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


# ---------------------------------------------------------------------------
# Build the 6 Rear E-Axle HQ Meshes
# ---------------------------------------------------------------------------

def add_rear_diff_and_inverter(bm, uv_layer, dual=False):
    """Build the realistic rear differential carrier, under-crossmember reduction bridge, SiC inverter & HV conduits."""
    cy_d, cz_d = 1.410, 0.330

    # 1. Sculpted differential carrier globe (organic stadium profile along X = -0.068 .. +0.068)
    diff_prof = []
    for x_p, ry, rz in [
        (-0.066, 0.056, 0.056),
        (-0.044, 0.068, 0.066),
        (-0.015, 0.074, 0.072),
        (0.015, 0.074, 0.072),
        (0.044, 0.068, 0.066),
        (0.066, 0.056, 0.056),
    ]:
        diff_prof.append((x_p, circle_yz(cy_d, cz_d, ry, rz, segs=24)))
    bm_add_profile_sweep_x(bm, diff_prof, mat_idx=0, cap_ends=True)

    # Split-case seam collar flange around X = 0.022 with 8 M8 bolts
    seam_r = [
        (0.018, circle_yz(cy_d, cz_d, 0.080, 0.078, segs=24)),
        (0.027, circle_yz(cy_d, cz_d, 0.080, 0.078, segs=24)),
    ]
    bm_add_profile_sweep_x(bm, seam_r, mat_idx=0, cap_ends=True)
    for bi in range(8):
        ang = bi * (math.pi / 4.0) + 0.18
        if abs(math.sin(ang)) < 0.85:  # keep top seam clear under inverter
            bm_add_hex_bolt(
                bm,
                (0.028, cy_d + 0.076 * math.cos(ang), cz_d + 0.075 * math.sin(ang)),
                (1.0, 0.0, 0.0),
                r_head=0.0032,
                h_head=0.0028,
                mat_idx=2,
            )

    # Finned lower aluminum sump belly under differential (Z = 0.252..0.268)
    bm_add_chamfered_box_z(bm, -0.048, 0.048, 1.355, 1.465, 0.252, 0.272, 0.012, 0.004, mat_idx=0)
    for fx in [-0.036, -0.024, -0.012, 0.0, 0.012, 0.024, 0.036]:
        bm_add_chamfered_box_z(bm, fx - 0.0025, fx + 0.0025, 1.362, 1.458, 0.249, 0.254, 0.001, 0.0005, mat_idx=0)

    # Rear bolted inspection cover plate (Y = 1.472..1.488, strictly inside Y<=1.495 cradle clearance)
    bm_add_chamfered_box_z(bm, -0.056, 0.056, 1.470, 1.488, 0.275, 0.378, 0.016, 0.004, mat_idx=1)
    for bx in [-0.044, 0.044]:
        for bz in [0.292, 0.330, 0.364]:
            bm_add_hex_bolt(bm, (bx, 1.488, bz), (0.0, 1.0, 0.0), r_head=0.0030, h_head=0.0025, mat_idx=2)
    # Brass/steel oil fill & drain plugs
    bm_add_hex_bolt(bm, (0.0, 1.488, 0.312), (0.0, 1.0, 0.0), r_head=0.0065, h_head=0.004, mat_idx=2)

    # Dual machined CV output stubs ending cleanly at X = ±0.0965
    bm_add_cv_stub(bm, -1.0, mat_alu=0, mat_steel=2, mat_seal=4, mat_bolt=2)
    bm_add_cv_stub(bm, 1.0, mat_alu=0, mat_steel=2, mat_seal=4, mat_bolt=2)

    # Side structural mounting ears + vibration damper rubber bushings (clear of subframe & halfshafts)
    for sx in [-1.0, 1.0]:
        bm_add_chamfered_box_z(bm, sx * 0.072 - 0.014, sx * 0.072 + 0.014, 1.338, 1.372, 0.352, 0.376, 0.008, 0.003, mat_idx=0)
        bm_add_chamfered_box_z(bm, sx * 0.072 - 0.011, sx * 0.072 + 0.011, 1.342, 1.368, 0.368, 0.379, 0.007, 0.002, mat_idx=4)

    # 2. Forward Reduction Gearbox Bridge passing strictly UNDER front crossmember (Z <= 0.362 < 0.371)
    hw = 0.068 if dual else 0.056
    bridge_x0 = -hw if dual else -0.052
    bridge_x1 = hw if dual else 0.058
    bm_add_chamfered_box_z(bm, bridge_x0, bridge_x1, 1.175, 1.382, 0.255, 0.340, 0.022, 0.006, mat_idx=0)
    # Gusseted structural ribs along both flanks & top edges of gearbox tunnel
    for rz in [0.276, 0.304, 0.330]:
        bm_add_chamfered_box_z(bm, bridge_x0 - 0.005, bridge_x1 + 0.005, 1.185, 1.372, rz - 0.004, rz + 0.004, 0.002, 0.001, mat_idx=0)
    for rx_top in [bridge_x0 + 0.014, bridge_x1 - 0.014]:
        bm_add_chamfered_box_z(bm, rx_top - 0.003, rx_top + 0.003, 1.195, 1.340, 0.339, 0.345, 0.001, 0.0005, mat_idx=0)

    # Forward transfer pinion head housing at Y = 1.03 .. 1.18 (mating cleanly with motor barrel at Y=1.095, Z=0.285)
    if dual:
        # Twin central bolted drive flanges at X = ±0.070 (2.5 mm gasket clearance inside ±0.074 motor flush face)
        bm_add_chamfered_box_z(bm, -0.070, 0.070, 1.032, 1.175, 0.222, 0.346, 0.036, 0.008, mat_idx=0)
        bm_add_chamfered_box_z(bm, -0.050, 0.050, 1.022, 1.160, 0.238, 0.348, 0.018, 0.005, mat_idx=1)
        # Front face cooling ribs & bolted oil inspection boss on dual dark cover
        for rx_c in [-0.024, -0.008, 0.008, 0.024]:
            bm_add_chamfered_box_z(bm, rx_c - 0.0022, rx_c + 0.0022, 1.018, 1.024, 0.252, 0.334, 0.001, 0.0005, mat_idx=1)
        bm_add_hex_bolt(bm, (0.0, 1.018, 0.288), (0.0, -1.0, 0.0), 0.011, 0.006, 2)
        for bx in [-0.036, 0.036]:
            for bz in [0.254, 0.332]:
                bm_add_hex_bolt(bm, (bx, 1.022, bz), (0.0, -1.0, 0.0), 0.0030, 0.0025, 2)
        for sx in [-1.0, 1.0]:
            for bi in range(6):
                ang = bi * (math.pi / 3.0)
                bm_add_hex_bolt(bm, (sx * 0.070, 1.090 + 0.054 * math.cos(ang), 0.285 + 0.054 * math.sin(ang)), (sx, 0.0, 0.0), 0.0032, 0.0024, 2)
    else:
        # Offset single-motor gearbox pinion flange at X = +0.024..+0.076, Y = 1.095, Z = 0.285
        bm_add_chamfered_box_z(bm, 0.024, 0.068, 1.028, 1.180, 0.220, 0.346, 0.032, 0.008, mat_idx=0)
        bm_add_chamfered_box_z(bm, 0.056, 0.076, 1.045, 1.148, 0.238, 0.334, 0.022, 0.005, mat_idx=1)
        bm_add_hex_bolt(bm, (0.076, 1.095, 0.285), (1.0, 0.0, 0.0), 0.012, 0.006, 2)
        for bi in range(6):
            ang = bi * (math.pi / 3.0)
            bm_add_hex_bolt(bm, (0.076, 1.095 + 0.036 * math.cos(ang), 0.285 + 0.036 * math.sin(ang)), (1.0, 0.0, 0.0), 0.0032, 0.003, 2)

    # 3. Top SiC Inverter Penthouse cleanly aft of swaybar_R (Y>=1.338) & below Z=0.432 (<0.438)
    inv_w = 0.148 if dual else 0.118
    inv_y0, inv_y1 = 1.338, 1.482
    bm_add_chamfered_box_z(bm, -inv_w, inv_w, inv_y0, inv_y1, 0.376, 0.405, 0.016, 0.004, mat_idx=0)
    bm_add_chamfered_box_z(bm, -inv_w + 0.006, inv_w - 0.006, inv_y0 + 0.004, inv_y1 - 0.004, 0.403, 0.427, 0.012, 0.003, mat_idx=1)
    for bx in [-inv_w + 0.014, -inv_w * 0.35, inv_w * 0.35, inv_w - 0.014]:
        for by in [inv_y0 + 0.012, inv_y1 - 0.012]:
            bm_add_hex_bolt(bm, (bx, by, 0.427), (0.0, 0.0, 1.0), 0.0028, 0.0024, 2)
    n_ribs = 7
    for sx in [-1.0, 1.0]:
        for ri in range(n_ribs):
            rx = sx * (0.056 + ri * ((inv_w - 0.068) / max(n_ribs - 1, 1)))
            bm_add_chamfered_box_z(bm, rx - 0.0025, rx + 0.0025, inv_y0 + 0.016, inv_y1 - 0.016, 0.426, 0.431, 0.001, 0.0005, mat_idx=1)

    # UV-mapped [0..1] ETK eDRIVE / 800V HIGH VOLTAGE caution placard quad (py0->V=0 bottom, py1->V=1 top)
    px0, px1 = -0.044, 0.044
    py0, py1 = inv_y0 + 0.022, inv_y1 - 0.022
    pz = 0.4285
    bm_add_chamfered_box_z(bm, px0 - 0.003, px1 + 0.003, py0 - 0.003, py1 + 0.003, 0.426, pz - 0.0004, 0.002, 0.0005, mat_idx=2)
    pv = [
        bm.verts.new((px0, py0, pz)),
        bm.verts.new((px1, py0, pz)),
        bm.verts.new((px1, py1, pz)),
        bm.verts.new((px0, py1, pz)),
    ]
    pf = bm.faces.new(pv)
    pf.material_index = 8
    pf.loops[0][uv_layer].uv = (0.0, 0.0)
    pf.loops[1][uv_layer].uv = (1.0, 0.0)
    pf.loops[2][uv_layer].uv = (1.0, 1.0)
    pf.loops[3][uv_layer].uv = (0.0, 1.0)

    # 4. Corrugated Orange HV Phase & DC Conduits (routed strictly below Z=0.362 under front crossmember, clearing motor Y_max=1.124 & fins)
    for sx in ([-1.0, 1.0] if dual else [-1.0]):
        gx = sx * (0.095 if dual else 0.068)
        bm_add_chamfered_box_z(bm, gx - 0.014, gx + 0.014, 1.320, 1.342, 0.376, 0.398, 0.006, 0.002, mat_idx=5)
        target_x = sx * 0.172 if dual else -0.085
        pts = [
            (gx, 1.326, 0.386),
            (gx, 1.300, 0.352),
            (gx * 0.9 + target_x * 0.1, 1.240, 0.344),
            (target_x, 1.175, 0.352),
            (target_x, 1.136, 0.370),
        ]
        bm_add_uv_corrugated_tube(bm, uv_layer, pts, radius=0.0085, segs=12, mat_idx=3)
        bm_add_chamfered_box_z(bm, gx * 0.9 + target_x * 0.1 - 0.012, gx * 0.9 + target_x * 0.1 + 0.012, 1.228, 1.252, 0.332, 0.356, 0.005, 0.002, mat_idx=5)

    # Center HV DC twin-gland bulkhead pair + forward bolted junction block cleanly above Z=0.340 deck
    bm_add_chamfered_box_z(bm, -0.036, 0.036, 1.182, 1.206, 0.338, 0.362, 0.006, 0.002, mat_idx=5)
    for bx in [-0.028, 0.028]:
        bm_add_hex_bolt(bm, (bx, 1.194, 0.362), (0.0, 0.0, 1.0), 0.0026, 0.0022, 2)
    for dx_in in [-0.016, 0.016]:
        bm_add_chamfered_box_z(bm, dx_in - 0.010, dx_in + 0.010, 1.318, 1.342, 0.344, 0.364, 0.004, 0.002, mat_idx=5)
        bm_add_uv_corrugated_tube(
            bm, uv_layer,
            [(dx_in, 1.324, 0.354), (dx_in, 1.260, 0.352), (dx_in, 1.198, 0.352)],
            radius=0.0068, segs=10, mat_idx=3,
        )

    # Molded black rubber coolant hose lines routing along lower gearbox flank from behind motor barrels to inverter base
    cx_hose = 0.064 if not dual else 0.078
    for sx in ([-1.0, 1.0] if dual else [-1.0]):
        hx = sx * cx_hose
        bm_add_uv_corrugated_tube(
            bm, uv_layer,
            [(hx, 1.184, 0.285), (hx * 0.92, 1.245, 0.298), (hx * 0.88, 1.312, 0.334), (hx * 0.85, 1.352, 0.365)],
            radius=0.0055, segs=8, mat_idx=4,
        )


def build_single_eaxle_hq(mats):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVChannel_1")
    add_rear_diff_and_inverter(bm, uv_layer, dual=False)
    uv_triplanar_fill(bm, uv_layer)
    return create_hq_object("etk800_ev_eaxle_R_single_mesh", bm, mats)


def build_dual_eaxle_hq(mats):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVChannel_1")
    add_rear_diff_and_inverter(bm, uv_layer, dual=True)
    uv_triplanar_fill(bm, uv_layer)
    return create_hq_object("etk800_ev_eaxle_R_dual_mesh", bm, mats)


def build_single_motor_hq(name, is_250kw, mats):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVChannel_1")
    cy, cz = 1.095, 0.285
    if is_250kw:
        x0, x1 = -0.238, 0.0215
        r_core, r_fin, fins, accent = 0.070, 0.079, 13, 7  # Perf Red
    else:
        x0, x1 = -0.215, 0.0215
        r_core, r_fin, fins, accent = 0.062, 0.069, 10, 6  # Blue Accent
    bm_add_finned_motor_barrel(
        bm, x0, x1, cy, cz, r_core, r_fin, fins,
        mat_alu=0, mat_dark=1, mat_steel=2, mat_accent=accent,
        drive_on_right=True, add_terminal_top=True, flush_drive_end=True,
    )
    # Match HV lead coupler nipple on motor top terminal aligned to (-0.085, 1.105, 0.362)
    bm_add_chamfered_box_z(bm, -0.100, -0.070, 1.084, 1.124, cz + r_fin * 0.9, 0.368, 0.006, 0.002, mat_idx=5)
    uv_triplanar_fill(bm, uv_layer)
    return create_hq_object(name, bm, mats)


def build_dual_motor_hq(name, is_500kw, mats):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVChannel_1")
    cy, cz = 1.090, 0.285
    if is_500kw:
        inner_x, outer_x = 0.074, 0.298
        r_core, r_fin, fins, accent = 0.069, 0.077, 11, 7
    else:
        inner_x, outer_x = 0.074, 0.276
        r_core, r_fin, fins, accent = 0.061, 0.068, 9, 6

    # Left (-X) motor (drive flange faces +X toward center gearbox)
    bm_add_finned_motor_barrel(
        bm, -outer_x, -inner_x, cy, cz, r_core, r_fin, fins,
        mat_alu=0, mat_dark=1, mat_steel=2, mat_accent=accent,
        drive_on_right=True, add_terminal_top=True, flush_drive_end=True,
    )
    # Right (+X) motor (drive flange faces -X toward center gearbox)
    bm_add_finned_motor_barrel(
        bm, inner_x, outer_x, cy, cz, r_core, r_fin, fins,
        mat_alu=0, mat_dark=1, mat_steel=2, mat_accent=accent,
        drive_on_right=False, add_terminal_top=True, flush_drive_end=True,
    )
    # Symmetric HV terminal collars aligned with dual inverter harnesses (±0.172, 1.105, 0.362)
    for sx in [-1.0, 1.0]:
        tx = sx * 0.172
        bm_add_chamfered_box_z(bm, tx - 0.015, tx + 0.015, 1.084, 1.124, cz + r_fin * 0.85, 0.368, 0.006, 0.002, mat_idx=5)

    uv_triplanar_fill(bm, uv_layer)
    return create_hq_object(name, bm, mats)


# ---------------------------------------------------------------------------
# BVHTree Clearance Verification Against Vanilla Rear Subframe & Body
# ---------------------------------------------------------------------------

def build_bvh_from_vanilla(vanilla_dict):
    trees = {}
    deps = None
    for name, (pts, by_mat) in vanilla_dict.items():
        bm = bmesh.new()
        vlist = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        for _mname, tris in by_mat.items():
            for i0, i1, i2 in tris:
                if name in ("etk800_body_sedan", "etk800_body"):
                    # Only lower chassis floor & trunk tunnel triangles near rear bay (Z<0.75, Y>0.80)
                    cz = (pts[i0][2] + pts[i1][2] + pts[i2][2]) / 3.0
                    cy = (pts[i0][1] + pts[i1][1] + pts[i2][1]) / 3.0
                    if cz > 0.75 or cy < 0.80:
                        continue
                try:
                    bm.faces.new((vlist[i0], vlist[i1], vlist[i2]))
                except ValueError:
                    pass
        trees[name] = BVHTree.FromBMesh(bm)
        bm.free()
    return trees


def check_clearances(ev_objs, vanilla_trees):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    total_hits = 0
    ev_bvhs = {}
    print("=== BVHTree Clearance Report (Evaluated HQ Meshes vs Vanilla ETK800) ===")
    for obj in ev_objs:
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        me.transform(obj.matrix_world)
        me.calc_loop_triangles()

        bm = bmesh.new()
        bm.from_mesh(me)
        ev_bvh = BVHTree.FromBMesh(bm)
        bm.free()
        ev_bvhs[obj.name] = ev_bvh

        xs = [v.co.x for v in me.vertices]
        ys = [v.co.y for v in me.vertices]
        zs = [v.co.z for v in me.vertices]
        tri_count = len(me.loop_triangles)
        eval_obj.to_mesh_clear()

        hits_by_ref = {}
        for rname, rbvh in vanilla_trees.items():
            pairs = ev_bvh.overlap(rbvh)
            if pairs:
                hits_by_ref[rname] = len(pairs)
                total_hits += len(pairs)

        status = "CLEAR (0 overlaps)" if not hits_by_ref else f"COLLISION: {hits_by_ref}"
        print(
            f"  {obj.name:<32} tris={tri_count:4d}  "
            f"X[{min(xs):+.3f},{max(xs):+.3f}] Y[{min(ys):.3f},{max(ys):.3f}] Z[{min(zs):.3f},{max(zs):.3f}] -> {status}"
        )

    self_pairs = [
        ("etk800_ev_eaxle_R_single_mesh", "etk800_ev_motor_R_100_mesh"),
        ("etk800_ev_eaxle_R_single_mesh", "etk800_ev_motor_R_250_mesh"),
        ("etk800_ev_eaxle_R_dual_mesh", "etk800_ev_motor_R_dual_200_mesh"),
        ("etk800_ev_eaxle_R_dual_mesh", "etk800_ev_motor_R_dual_500_mesh"),
    ]
    for a, b in self_pairs:
        ov = ev_bvhs[a].overlap(ev_bvhs[b])
        if ov:
            total_hits += len(ov)
        print(f"  SELF {a} x {b}: {len(ov)} overlaps")
    return total_hits


# ---------------------------------------------------------------------------
# Studio & In-Subframe Rendering
# ---------------------------------------------------------------------------

def make_ref_material(name, rgba, metallic=0.5, roughness=0.45):
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None and hasattr(mat, "use_nodes"):
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def create_vanilla_preview_objects(vanilla):
    ref_mats = {
        "sub": make_ref_material("_v_subframe", (0.20, 0.23, 0.27, 1.0), 0.72, 0.44),
        "hs": make_ref_material("_v_halfshaft", (0.16, 0.42, 0.74, 1.0), 0.78, 0.28),
        "sway": make_ref_material("_v_sway", (0.82, 0.40, 0.14, 1.0), 0.55, 0.34),
        "arm": make_ref_material("_v_arm", (0.34, 0.37, 0.41, 1.0), 0.65, 0.42),
    }
    col = bpy.data.collections.new("Vanilla_Rear_Reference")
    bpy.context.scene.collection.children.link(col)
    created = []
    map_mat = {
        "etk800_subframe_R": "sub",
        "etk800_halfshaft_R": "hs",
        "etk800_swaybar_R": "sway",
        "etk800_lowerarm_R": "arm",
        "etk800_upperarm_R": "arm",
    }
    for vname, mkey in map_mat.items():
        pts, by_mat = vanilla[vname]
        faces = [t for tris in by_mat.values() for t in tris]
        me = bpy.data.meshes.new(f"_preview_{vname}")
        me.from_pydata(pts, [], faces)
        me.materials.append(ref_mats[mkey])
        obj = bpy.data.objects.new(f"_preview_{vname}", me)
        col.objects.link(obj)
        created.append(obj)
    return created


def setup_studio():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 1280
    sc.render.resolution_y = 800
    sc.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("RearHQStudio")
    if world.node_tree is None and hasattr(world, "use_nodes"):
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.14, 0.16, 0.20, 1.0)
    bg.inputs["Strength"].default_value = 1.4
    sc.world = world

    for lname, loc, eng in [
        ("Key_FL", (-0.9, 0.5, 1.4), 240),
        ("Fill_RR", (1.1, 2.0, 1.2), 190),
        ("Under_Bot", (0.0, 1.25, -0.5), 180),
        ("Rim_Rear", (-0.6, 2.2, 0.7), 160),
    ]:
        ld = bpy.data.lights.new(lname, type="POINT")
        ld.energy = eng
        lo = bpy.data.objects.new(lname, ld)
        lo.location = loc
        sc.collection.objects.link(lo)


def render_cam(out_png, cam_pos, target_pos, visible_objs, lens=42.0):
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.hide_render = obj not in visible_objs

    cam_data = bpy.data.cameras.new("_hq_cam")
    cam_data.lens = lens
    cam_obj = bpy.data.objects.new("_hq_cam", cam_data)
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

    tex_paths = generate_pbr_textures()
    mats = make_hq_materials(tex_paths)

    ev_single = build_single_eaxle_hq(mats)
    ev_dual = build_dual_eaxle_hq(mats)
    ev_m100 = build_single_motor_hq("etk800_ev_motor_R_100_mesh", False, mats)
    ev_m250 = build_single_motor_hq("etk800_ev_motor_R_250_mesh", True, mats)
    ev_d200 = build_dual_motor_hq("etk800_ev_motor_R_dual_200_mesh", False, mats)
    ev_d500 = build_dual_motor_hq("etk800_ev_motor_R_dual_500_mesh", True, mats)

    ev_objs = [ev_single, ev_dual, ev_m100, ev_m250, ev_d200, ev_d500]

    # Verify strict zero-collision clearance against vanilla ETK800 rear assemblies
    vanilla = base3d.load_vanilla_meshes(REAR_VANILLA_CHECK_NAMES)
    vanilla_trees = build_bvh_from_vanilla(vanilla)
    total_hits = check_clearances(ev_objs, vanilla_trees)
    print(f"TOTAL_BVH_COLLISIONS={total_hits}")
    if total_hits > 0:
        raise RuntimeError(f"Rear HQ BVHTree check failed with {total_hits} overlaps!")

    # Export clean COLLADA 1.4.1 containing ONLY the 6 new HQ EV objects
    dae_path = os.path.join(OUT_DIR, "etk800_ev_eaxle_R_hq.dae")
    base3d.export_objects_collada_141(ev_objs, dae_path)

    # Add vanilla rear reference collection for Blender editing + in-subframe preview shots
    ref_objs = create_vanilla_preview_objects(vanilla)

    blend_path = os.path.join(OUT_DIR, "etk800_ev_eaxle_R_hq.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)

    # Render 4 HQ Cycles CPU previews (48 samples + OIDN denoiser)
    setup_studio()
    render_cam(
        os.path.join(OUT_DIR, "preview_rear_single_studio.png"),
        cam_pos=(-0.56, 0.72, 0.62),
        target_pos=(-0.06, 1.26, 0.33),
        visible_objs={ev_single, ev_m250},
    )
    render_cam(
        os.path.join(OUT_DIR, "preview_rear_dual_studio.png"),
        cam_pos=(0.64, 0.68, 0.64),
        target_pos=(0.0, 1.26, 0.33),
        visible_objs={ev_dual, ev_d500},
    )
    render_cam(
        os.path.join(OUT_DIR, "preview_rear_in_subframe_top.png"),
        cam_pos=(0.0, 0.90, 1.02),
        target_pos=(0.0, 1.27, 0.32),
        visible_objs={ev_dual, ev_d500} | set(ref_objs),
        lens=36.0,
    )
    render_cam(
        os.path.join(OUT_DIR, "preview_rear_in_subframe_bottom.png"),
        cam_pos=(-0.48, 0.74, -0.22),
        target_pos=(0.0, 1.27, 0.31),
        visible_objs={ev_single, ev_m250} | set(ref_objs),
        lens=38.0,
    )
    print(f"REAR_HQ_DONE: exported {len(ev_objs)} HQ meshes + 4 previews to {OUT_DIR}")


if __name__ == "__main__":
    main()
