"""Procedural 3D modeling and deterministic COLLADA 1.4.1 exporter for ETK 800 EV (Phase E).

Run headless via Blender 5.2+:
  blender.exe --background --python scripts/build_ev_3d_assets.py
"""

import math
import os
import zipfile
import xml.etree.ElementTree as ET
from xml.sax.saxutils import escape

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree

PROJECT_ROOT = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
VANILLA_ZIP = r"C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\content\vehicles\etk800.zip"
SRC_ETK800 = os.path.join(PROJECT_ROOT, "src", "vehicles", "etk800")
BLENDER_DIR = os.path.join(PROJECT_ROOT, "assets", "blender")
PREVIEW_DIR = os.path.join(PROJECT_ROOT, "docs", "validation", "previews")

COLLADA_NS = "http://www.collada.org/2005/11/COLLADASchema"

MATERIALS_SPEC = {
    "etk800_ev_gloss_black": (0.018, 0.020, 0.024, 1.0),
    "etk800_ev_matte_plastic": (0.055, 0.058, 0.064, 1.0),
    "etk800_ev_carbon": (0.042, 0.046, 0.052, 1.0),
    "etk800_ev_satin_chrome": (0.720, 0.750, 0.790, 1.0),
    "etk800_ev_blue_accent": (0.060, 0.520, 0.920, 1.0),
    "etk800_ev_perf_red": (0.680, 0.060, 0.070, 1.0),
    "etk800_ev_aluminum_cast": (0.520, 0.540, 0.570, 1.0),
    "etk800_ev_aluminum_dark": (0.140, 0.150, 0.170, 1.0),
    "etk800_ev_hv_orange": (0.950, 0.280, 0.020, 1.0),
    "etk800_ev_rubber_seal": (0.032, 0.034, 0.036, 1.0),
    "etk800_ev_body_paint": (0.180, 0.280, 0.420, 1.0),
    "etk800_extra": (0.180, 0.280, 0.420, 1.0),
    "etk800": (0.140, 0.145, 0.155, 1.0),
}


# ---------------------------------------------------------------------------
# Vanilla read-only mesh sampler (reads directly from etk800.zip in memory)
# ---------------------------------------------------------------------------

def load_vanilla_meshes(names):
    """Read target meshes (world-space points & material triangle lists) from vanilla etk800.dae."""
    with zipfile.ZipFile(VANILLA_ZIP, "r") as zf:
        dae_bytes = zf.read("vehicles/etk800/etk800.dae")

    ns = {"c": COLLADA_NS}
    root = ET.fromstring(dae_bytes)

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


def load_vanilla_meshes_with_uvs(names):
    """Read target meshes from vanilla etk800.dae preserving UV0 & UV1 coordinates per triangle."""
    with zipfile.ZipFile(VANILLA_ZIP, "r") as zf:
        dae_bytes = zf.read("vehicles/etk800/etk800.dae")

    ns = {"c": COLLADA_NS}
    root = ET.fromstring(dae_bytes)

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

        sources = {}
        for src_el in geom.findall(".//c:mesh/c:source", ns):
            sid = src_el.attrib.get("id", "")
            fa_el = src_el.find("c:float_array", ns)
            if fa_el is None or not fa_el.text:
                continue
            acc_el = src_el.find(".//c:accessor", ns)
            stride = int(acc_el.attrib.get("stride", "2")) if acc_el is not None else 2
            sources[sid] = ([float(x) for x in fa_el.text.split()], stride)

        vert_el = geom.find(".//c:mesh/c:vertices", ns)
        pos_src_id = None
        if vert_el is not None:
            pos_inp = vert_el.find("c:input[@semantic='POSITION']", ns)
            if pos_inp is not None:
                pos_src_id = pos_inp.attrib.get("source", "").lstrip("#")
        if not pos_src_id or pos_src_id not in sources:
            first_fa = geom.find(".//c:mesh/c:source", ns)
            if first_fa is None:
                continue
            pos_src_id = first_fa.attrib.get("id", "")

        vals, _ = sources[pos_src_id]
        pts = [
            (
                m[0] * vals[i] + m[1] * vals[i + 1] + m[2] * vals[i + 2] + m[3],
                m[4] * vals[i] + m[5] * vals[i + 1] + m[6] * vals[i + 2] + m[7],
                m[8] * vals[i] + m[9] * vals[i + 1] + m[10] * vals[i + 2] + m[11],
            )
            for i in range(0, len(vals), 3)
        ]

        by_mat_uvs = {}
        for tr in geom.findall(".//c:triangles", ns):
            mat = tr.attrib.get("material", "")
            inputs = tr.findall("c:input", ns)
            if not inputs:
                continue
            stride = max(int(inp.attrib.get("offset", "0")) for inp in inputs) + 1
            v_off = 0
            uv0_off, uv0_src = None, None
            uv1_off, uv1_src = None, None
            for inp in inputs:
                sem = inp.attrib.get("semantic", "")
                off = int(inp.attrib.get("offset", "0"))
                src_id = inp.attrib.get("source", "").lstrip("#")
                if sem == "VERTEX":
                    v_off = off
                elif sem == "TEXCOORD":
                    tset = inp.attrib.get("set", "0")
                    if tset == "0":
                        uv0_off, uv0_src = off, sources.get(src_id)
                    elif tset == "1":
                        uv1_off, uv1_src = off, sources.get(src_id)
            p_el = tr.find("c:p", ns)
            if p_el is None or not p_el.text:
                continue
            idxs = [int(x) for x in p_el.text.split()]

            def get_uv(uv_pair, idx_val):
                if uv_pair is None:
                    return (0.0, 0.0)
                arr, s_stride = uv_pair
                base_i = idx_val * s_stride
                if base_i + 1 < len(arr):
                    return (arr[base_i], arr[base_i + 1])
                return (0.0, 0.0)

            tri_list = []
            step = stride * 3
            for k in range(0, len(idxs), step):
                if k + step > len(idxs):
                    break
                c0, c1, c2 = k, k + stride, k + 2 * stride
                vi = (idxs[c0 + v_off], idxs[c1 + v_off], idxs[c2 + v_off])
                u0 = (
                    get_uv(uv0_src, idxs[c0 + uv0_off]) if uv0_off is not None else (0.0, 0.0),
                    get_uv(uv0_src, idxs[c1 + uv0_off]) if uv0_off is not None else (0.0, 0.0),
                    get_uv(uv0_src, idxs[c2 + uv0_off]) if uv0_off is not None else (0.0, 0.0),
                )
                u1 = (
                    get_uv(uv1_src, idxs[c0 + uv1_off]) if uv1_off is not None else u0[0],
                    get_uv(uv1_src, idxs[c1 + uv1_off]) if uv1_off is not None else u0[1],
                    get_uv(uv1_src, idxs[c2 + uv1_off]) if uv1_off is not None else u0[2],
                )
                tri_list.append((vi, u0, u1))
            by_mat_uvs[mat] = tri_list
        out[nname] = (pts, by_mat_uvs)
    return out


class SurfacePredictor:
    """Smooth IDW surface interpolator over sampled vanilla points (x, z) -> y."""

    def __init__(self, pts, fallback_y):
        self.pts = pts
        self.fallback_y = fallback_y

    def eval_y(self, x, z, y_offset=0.0):
        if not self.pts:
            return self.fallback_y + y_offset
        best_w = 0.0
        acc = 0.0
        nearest_d2 = 1e9
        nearest_y = self.fallback_y
        for px, py, pz in self.pts:
            dx = px - x
            dz = pz - z
            d2 = dx * dx + dz * dz
            if d2 < nearest_d2:
                nearest_d2 = d2
                nearest_y = py
            if d2 < 0.0025:
                w = 1.0 / (d2 + 1e-6)
                best_w += w
                acc += w * py
        y_val = (acc / best_w) if best_w > 0.0 else nearest_y
        return y_val + y_offset


# ---------------------------------------------------------------------------
# Blender scene & bmesh helpers
# ---------------------------------------------------------------------------

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for col in list(bpy.data.collections):
        bpy.data.collections.remove(col)


def ensure_materials():
    mats = {}
    for name, rgba in MATERIALS_SPEC.items():
        mat = bpy.data.materials.get(name) or bpy.data.materials.new(name=name)
        if hasattr(mat, "use_nodes") and not mat.use_nodes:
            mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.node_tree else None
        if bsdf is not None:
            bsdf.inputs["Base Color"].default_value = rgba
            if "carbon" in name or "gloss" in name or "body" in name:
                bsdf.inputs["Roughness"].default_value = 0.16
            elif "chrome" in name or "aluminum" in name:
                bsdf.inputs["Metallic"].default_value = 0.85
                bsdf.inputs["Roughness"].default_value = 0.28
            elif "orange" in name or "blue" in name or "red" in name:
                bsdf.inputs["Roughness"].default_value = 0.30
            else:
                bsdf.inputs["Roughness"].default_value = 0.65
        mats[name] = mat
    return mats


def create_mesh_object(name, bm, material_names, mats_dict, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if not bm.loops.layers.uv:
        uv_layer = bm.loops.layers.uv.new("UVChannel_1")
    else:
        uv_layer = bm.loops.layers.uv.active

    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x * 0.8 + 0.5, co.y * 0.8 + 0.5)
            elif ay >= ax:
                loop[uv_layer].uv = (co.x * 0.8 + 0.5, co.z * 0.8 + 0.5)
            else:
                loop[uv_layer].uv = (co.y * 0.8 + 0.5, co.z * 0.8 + 0.5)

    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()

    for mname in material_names:
        me.materials.append(mats_dict[mname])

    if smooth:
        for poly in me.polygons:
            poly.use_smooth = True

    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def bm_add_box(bm, cx, cy, cz, sx, sy, sz, mat_idx=0):
    """Add an axis-aligned box with center (cx, cy, cz) and full sizes (sx, sy, sz)."""
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    corners = [
        (cx - hx, cy - hy, cz - hz),
        (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy + hy, cz - hz),
        (cx - hx, cy + hy, cz - hz),
        (cx - hx, cy - hy, cz + hz),
        (cx + hx, cy - hy, cz + hz),
        (cx + hx, cy + hy, cz + hz),
        (cx - hx, cy + hy, cz + hz),
    ]
    verts = [bm.verts.new(c) for c in corners]
    faces_idx = [
        (0, 3, 2, 1),
        (4, 5, 6, 7),
        (0, 1, 5, 4),
        (1, 2, 6, 5),
        (2, 3, 7, 6),
        (3, 0, 4, 7),
    ]
    for fidx in faces_idx:
        f = bm.faces.new([verts[k] for k in fidx])
        f.material_index = mat_idx
    return verts


def bm_add_prism_x(bm, x0, x1, y0, y1, z0_front, z1_front, z0_back, z1_back, mat_idx=0):
    """Add a hexahedral prism along X with independent front/back Z slopes."""
    pts = [
        (x0, y0, z0_front), (x1, y0, z0_front), (x1, y1, z0_back), (x0, y1, z0_back),
        (x0, y0, z1_front), (x1, y0, z1_front), (x1, y1, z1_back), (x0, y1, z1_back),
    ]
    verts = [bm.verts.new(p) for p in pts]
    for fidx in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
        f = bm.faces.new([verts[k] for k in fidx])
        f.material_index = mat_idx


def bm_add_cylinder_x(bm, x0, x1, cy, cz, radius, segs=24, mat_idx=0):
    """Add a closed cylinder oriented along the X axis."""
    ring0 = []
    ring1 = []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        dy = radius * math.cos(ang)
        dz = radius * math.sin(ang)
        ring0.append(bm.verts.new((x0, cy + dy, cz + dz)))
        ring1.append(bm.verts.new((x1, cy + dy, cz + dz)))
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new([ring0[i], ring0[j], ring1[j], ring1[i]])
        f.material_index = mat_idx
    f0 = bm.faces.new(list(reversed(ring0)))
    f0.material_index = mat_idx
    f1 = bm.faces.new(ring1)
    f1.material_index = mat_idx


def bm_add_cylinder_z(bm, cx, cy, z0, z1, radius, segs=16, mat_idx=0):
    """Add a closed vertical cylinder along the Z axis."""
    ring0 = []
    ring1 = []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        dx = radius * math.cos(ang)
        dy = radius * math.sin(ang)
        ring0.append(bm.verts.new((cx + dx, cy + dy, z0)))
        ring1.append(bm.verts.new((cx + dx, cy + dy, z1)))
    for i in range(segs):
        j = (i + 1) % segs
        f = bm.faces.new([ring0[i], ring0[j], ring1[j], ring1[i]])
        f.material_index = mat_idx
    f0 = bm.faces.new(list(reversed(ring0)))
    f0.material_index = mat_idx
    f1 = bm.faces.new(ring1)
    f1.material_index = mat_idx


def bm_add_tube(bm, points, radius, segs=12, mat_idx=0):
    """Sweep a circular tube cleanly along a 3D polyline."""
    if len(points) < 2:
        return
    vecs = [Vector(p) for p in points]
    rings = []
    prev_n = None
    for idx, pt in enumerate(vecs):
        if idx == 0:
            tangent = (vecs[1] - vecs[0]).normalized()
        elif idx == len(vecs) - 1:
            tangent = (vecs[-1] - vecs[-2]).normalized()
        else:
            tangent = (vecs[idx + 1] - vecs[idx - 1]).normalized()
        if tangent.length < 1e-6:
            tangent = Vector((0.0, 1.0, 0.0))

        if prev_n is None:
            up = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.9 else Vector((1.0, 0.0, 0.0))
            n_vec = tangent.cross(up).normalized()
        else:
            n_vec = prev_n - tangent * prev_n.dot(tangent)
            if n_vec.length < 1e-6:
                up = Vector((0.0, 0.0, 1.0)) if abs(tangent.z) < 0.9 else Vector((1.0, 0.0, 0.0))
                n_vec = tangent.cross(up).normalized()
            else:
                n_vec.normalize()
        b_vec = tangent.cross(n_vec).normalized()
        prev_n = n_vec

        ring = []
        for k in range(segs):
            ang = 2.0 * math.pi * k / segs
            pos = pt + (n_vec * math.cos(ang) + b_vec * math.sin(ang)) * radius
            ring.append(bm.verts.new(pos))
        rings.append(ring)

    for r_idx in range(len(rings) - 1):
        r0 = rings[r_idx]
        r1 = rings[r_idx + 1]
        for k in range(segs):
            kn = (k + 1) % segs
            f = bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
            f.material_index = mat_idx

    f_start = bm.faces.new(list(reversed(rings[0])))
    f_start.material_index = mat_idx
    f_end = bm.faces.new(rings[-1])
    f_end.material_index = mat_idx


def bm_add_swept_ribbon(bm, profile_fn, x_samples, y_fn, depth_y, mat_idx=0):
    """Create a closed curved panel extruded along +Y (or -Y) from a top/bottom Z profile."""
    front_top = []
    front_bot = []
    back_top = []
    back_bot = []
    for x in x_samples:
        zb, zt = profile_fn(x)
        yf = y_fn(x, (zb + zt) * 0.5)
        yt = y_fn(x, zt)
        yb = y_fn(x, zb)
        front_bot.append(bm.verts.new((x, yb, zb)))
        front_top.append(bm.verts.new((x, yt, zt)))
        back_bot.append(bm.verts.new((x, yb + depth_y, zb)))
        back_top.append(bm.verts.new((x, yt + depth_y, zt)))

    for i in range(len(x_samples) - 1):
        for quad in [
            (front_bot[i], front_bot[i + 1], front_top[i + 1], front_top[i]),
            (back_bot[i + 1], back_bot[i], back_top[i], back_top[i + 1]),
            (front_top[i], front_top[i + 1], back_top[i + 1], back_top[i]),
            (back_bot[i], back_bot[i + 1], front_bot[i + 1], front_bot[i]),
        ]:
            f = bm.faces.new(quad)
            f.material_index = mat_idx
    f_l = bm.faces.new([front_bot[0], front_top[0], back_top[0], back_bot[0]])
    f_l.material_index = mat_idx
    f_r = bm.faces.new([front_bot[-1], back_bot[-1], back_top[-1], front_top[-1]])
    f_r.material_index = mat_idx


# ---------------------------------------------------------------------------
# Deterministic COLLADA 1.4.1 XML Exporter (BeamNG Torque3D Collada DOM safe)
# ---------------------------------------------------------------------------

def export_objects_collada_141(objects, out_path):
    """Write evaluated meshes cleanly to COLLADA 1.4.1 XML (UTF-8 without BOM)."""
    depsgraph = bpy.context.evaluated_depsgraph_get()

    used_materials = []
    seen_mats = set()
    for obj in objects:
        for slot in obj.material_slots:
            if slot.material and slot.material.name not in seen_mats:
                seen_mats.add(slot.material.name)
                used_materials.append(slot.material.name)

    lines = [
        '<?xml version="1.0" encoding="utf-8"?>',
        f'<COLLADA xmlns="{COLLADA_NS}" version="1.4.1" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">',
        '  <asset>',
        '    <contributor>',
        '      <author>Lev00</author>',
        '      <authoring_tool>ETK800 EV Blender 5.2 Collada 1.4.1 Pipeline</authoring_tool>',
        '    </contributor>',
        '    <created>2026-11-20T23:40:00Z</created>',
        '    <modified>2026-11-20T23:40:00Z</modified>',
        '    <unit name="meter" meter="1"/>',
        '    <up_axis>Z_UP</up_axis>',
        '  </asset>',
        '  <library_effects>',
    ]

    for mname in used_materials:
        r, g, b, a = MATERIALS_SPEC.get(mname, (0.5, 0.5, 0.5, 1.0))
        lines.extend([
            f'    <effect id="{escape(mname)}-effect">',
            '      <profile_COMMON>',
            '        <technique sid="common">',
            '          <lambert>',
            '            <emission><color sid="emission">0 0 0 1</color></emission>',
            f'            <diffuse><color sid="diffuse">{r:.4f} {g:.4f} {b:.4f} {a:.4f}</color></diffuse>',
            '            <index_of_refraction><float sid="ior">1.45</float></index_of_refraction>',
            '          </lambert>',
            '        </technique>',
            '      </profile_COMMON>',
            '    </effect>',
        ])

    lines.extend([
        '  </library_effects>',
        '  <library_materials>',
    ])
    for mname in used_materials:
        lines.extend([
            f'    <material id="{escape(mname)}-material" name="{escape(mname)}">',
            f'      <instance_effect url="#{escape(mname)}-effect"/>',
            '    </material>',
        ])

    lines.extend([
        '  </library_materials>',
        '  <library_geometries>',
    ])

    scene_nodes = []

    for obj in objects:
        eval_obj = obj.evaluated_get(depsgraph)
        me = eval_obj.to_mesh()
        me.transform(obj.matrix_world)
        me.calc_loop_triangles()

        mesh_name = obj.name
        pos_data = []
        for v in me.vertices:
            x, y, z = v.co.x, v.co.y, v.co.z
            if not (math.isfinite(x) and math.isfinite(y) and math.isfinite(z)):
                raise ValueError(f"Non-finite vertex in {mesh_name}")
            pos_data.extend([f"{x:.5f}", f"{y:.5f}", f"{z:.5f}"])

        nrm_data = []
        uv_data = []
        uv1_data = []
        uv0_layer_obj = me.uv_layers.get("UVChannel_1") or me.uv_layers.active
        uv1_layer_obj = me.uv_layers.get("UVChannel_2")
        has_uv1 = uv1_layer_obj is not None and uv1_layer_obj != uv0_layer_obj
        uv_layer = uv0_layer_obj.data if uv0_layer_obj is not None else None
        uv1_layer = uv1_layer_obj.data if has_uv1 else None
        cn_list = me.corner_normals

        for l_idx in range(len(me.loops)):
            nv = cn_list[l_idx].vector
            if nv.length > 1e-8 and math.isfinite(nv.x) and math.isfinite(nv.y) and math.isfinite(nv.z):
                nn = nv.normalized()
                nrm_data.extend([f"{nn.x:.5f}", f"{nn.y:.5f}", f"{nn.z:.5f}"])
            else:
                nrm_data.extend(["0.00000", "0.00000", "1.00000"])
            if uv_layer is not None:
                u, v = uv_layer[l_idx].uv.x, uv_layer[l_idx].uv.y
                uv_data.extend([f"{u:.5f}", f"{v:.5f}"])
            else:
                uv_data.extend(["0.00000", "0.00000"])
            if uv1_layer is not None:
                u1, v1 = uv1_layer[l_idx].uv.x, uv1_layer[l_idx].uv.y
                uv1_data.extend([f"{u1:.5f}", f"{v1:.5f}"])

        tris_by_mat = {}
        for lt in me.loop_triangles:
            v0, v1, v2 = lt.vertices[0], lt.vertices[1], lt.vertices[2]
            p0, p1, p2 = me.vertices[v0].co, me.vertices[v1].co, me.vertices[v2].co
            if (p1 - p0).cross(p2 - p0).length < 1e-11:
                continue
            mat_idx = lt.material_index
            if mat_idx < len(me.materials) and me.materials[mat_idx] is not None:
                mname = me.materials[mat_idx].name
            else:
                mname = used_materials[0]
            l0, l1, l2 = lt.loops[0], lt.loops[1], lt.loops[2]
            if has_uv1:
                tris_by_mat.setdefault(mname, []).extend([
                    str(v0), str(l0), str(l0), str(l0),
                    str(v1), str(l1), str(l1), str(l1),
                    str(v2), str(l2), str(l2), str(l2),
                ])
            else:
                tris_by_mat.setdefault(mname, []).extend([
                    str(v0), str(l0), str(l0),
                    str(v1), str(l1), str(l1),
                    str(v2), str(l2), str(l2),
                ])

        eval_obj.to_mesh_clear()

        if not tris_by_mat:
            raise ValueError(f"Mesh {mesh_name} produced 0 valid triangles")

        lines.extend([
            f'    <geometry id="{escape(mesh_name)}-mesh" name="{escape(mesh_name)}">',
            '      <mesh>',
            f'        <source id="{escape(mesh_name)}-positions">',
            f'          <float_array id="{escape(mesh_name)}-positions-array" count="{len(pos_data)}">{" ".join(pos_data)}</float_array>',
            '          <technique_common>',
            f'            <accessor source="#{escape(mesh_name)}-positions-array" count="{len(pos_data)//3}" stride="3">',
            '              <param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/>',
            '            </accessor>',
            '          </technique_common>',
            '        </source>',
            f'        <source id="{escape(mesh_name)}-normals">',
            f'          <float_array id="{escape(mesh_name)}-normals-array" count="{len(nrm_data)}">{" ".join(nrm_data)}</float_array>',
            '          <technique_common>',
            f'            <accessor source="#{escape(mesh_name)}-normals-array" count="{len(nrm_data)//3}" stride="3">',
            '              <param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/>',
            '            </accessor>',
            '          </technique_common>',
            '        </source>',
            f'        <source id="{escape(mesh_name)}-map-0">',
            f'          <float_array id="{escape(mesh_name)}-map-0-array" count="{len(uv_data)}">{" ".join(uv_data)}</float_array>',
            '          <technique_common>',
            f'            <accessor source="#{escape(mesh_name)}-map-0-array" count="{len(uv_data)//2}" stride="2">',
            '              <param name="S" type="float"/><param name="T" type="float"/>',
            '            </accessor>',
            '          </technique_common>',
            '        </source>',
        ])
        if has_uv1:
            lines.extend([
                f'        <source id="{escape(mesh_name)}-map-1">',
                f'          <float_array id="{escape(mesh_name)}-map-1-array" count="{len(uv1_data)}">{" ".join(uv1_data)}</float_array>',
                '          <technique_common>',
                f'            <accessor source="#{escape(mesh_name)}-map-1-array" count="{len(uv1_data)//2}" stride="2">',
                '              <param name="S" type="float"/><param name="T" type="float"/>',
                '            </accessor>',
                '          </technique_common>',
                '        </source>',
            ])
        lines.extend([
            f'        <vertices id="{escape(mesh_name)}-vertices">',
            f'          <input semantic="POSITION" source="#{escape(mesh_name)}-positions"/>',
            '        </vertices>',
        ])

        bound_mats = []
        tri_stride = 12 if has_uv1 else 9
        for mname, p_list in tris_by_mat.items():
            tri_count = len(p_list) // tri_stride
            mat_sym = f"{escape(mname)}-material"
            bound_mats.append(mat_sym)
            lines.extend([
                f'        <triangles material="{mat_sym}" count="{tri_count}">',
                f'          <input semantic="VERTEX" source="#{escape(mesh_name)}-vertices" offset="0"/>',
                f'          <input semantic="NORMAL" source="#{escape(mesh_name)}-normals" offset="1"/>',
                f'          <input semantic="TEXCOORD" source="#{escape(mesh_name)}-map-0" offset="2" set="0"/>',
            ])
            if has_uv1:
                lines.append(f'          <input semantic="TEXCOORD" source="#{escape(mesh_name)}-map-1" offset="3" set="1"/>')
            lines.extend([
                f'          <p>{" ".join(p_list)}</p>',
                '        </triangles>',
            ])

        lines.extend([
            '      </mesh>',
            '    </geometry>',
        ])
        scene_nodes.append((mesh_name, bound_mats, has_uv1))

    lines.extend([
        '  </library_geometries>',
        '  <library_visual_scenes>',
        '    <visual_scene id="Scene" name="Scene">',
    ])
    for mesh_name, bound_mats, has_uv1 in scene_nodes:
        lines.extend([
            f'      <node id="{escape(mesh_name)}" name="{escape(mesh_name)}" type="NODE">',
            '        <matrix sid="transform">1 0 0 0 0 1 0 0 0 0 1 0 0 0 0 1</matrix>',
            f'        <instance_geometry url="#{escape(mesh_name)}-mesh" name="{escape(mesh_name)}">',
            '          <bind_material>',
            '            <technique_common>',
        ])
        for mat_sym in bound_mats:
            lines.extend([
                f'              <instance_material symbol="{mat_sym}" target="#{mat_sym}">',
                '                <bind_vertex_input semantic="UVChannel_1" input_semantic="TEXCOORD" input_set="0"/>',
            ])
            if has_uv1:
                lines.append('                <bind_vertex_input semantic="UVChannel_2" input_semantic="TEXCOORD" input_set="1"/>')
            lines.append('              </instance_material>')
        lines.extend([
            '            </technique_common>',
            '          </bind_material>',
            '        </instance_geometry>',
            '      </node>',
        ])
    lines.extend([
        '    </visual_scene>',
        '  </library_visual_scenes>',
        '  <scene><instance_visual_scene url="#Scene"/></scene>',
        '</COLLADA>',
        '',
    ])

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))


# ---------------------------------------------------------------------------
# Phase E - Stage 14: Exterior Aerodynamic Parts
# ---------------------------------------------------------------------------

def std_kidney_z_bounds(x):
    """Exact twin-kidney (Z_bot, Z_top) profile matching vanilla etk800_grille with center logo notch."""
    u = abs(x)
    if u < 0.036:
        # Center nose bridge stays below etk800_logo_F (Z >= 0.742)
        t = u / 0.036
        zb = 0.656
        zt = 0.733 + 0.008 * (t * t)
        return zb, zt
    if u <= 0.24:
        t = (u - 0.036) / (0.24 - 0.036)
        zb = 0.656 + 0.004 * (t * t)
        zt = 0.741 + 0.030 * math.sin(min(1.0, t * 1.45) * math.pi * 0.5)
        return zb, zt
    t = min(1.0, (u - 0.24) / (0.323 - 0.24))
    zb = 0.660 + 0.072 * (t ** 1.85)
    zt = 0.771 - 0.015 * (t ** 1.6)
    if zb >= zt - 0.004:
        mid = 0.5 * (zb + zt)
        return mid - 0.002, mid + 0.002
    return zb, zt


def std_grille_y_surface(x, z):
    """Smooth paraboloid fitted to vanilla etk800_grille front bezel surface."""
    return -2.230 + 0.48 * (x * x) + 0.45 * max(0.0, z - 0.660)


def build_std_closed_grille(name, shield_mat_name, bezel_mat_name, accent_mat_name, grille_surf, mats_dict):
    bm = bmesh.new()
    mat_list = [shield_mat_name, bezel_mat_name, accent_mat_name, "etk800_ev_matte_plastic"]

    xs = [-0.322 + i * (0.644 / 44.0) for i in range(45)]

    # 1. Recessed glass-smooth closed aero shield (9mm behind bezel rim, curved cleanly with car nose)
    bm_add_swept_ribbon(
        bm,
        std_kidney_z_bounds,
        xs,
        lambda x, z: std_grille_y_surface(x, z) + 0.009,
        depth_y=0.012,
        mat_idx=0,
    )
    # Deep matte backing box to eliminate any interior light leak
    xs_back = [-0.305 + i * (0.610 / 24.0) for i in range(25)]
    bm_add_swept_ribbon(
        bm,
        lambda x: (std_kidney_z_bounds(x)[0] + 0.008, std_kidney_z_bounds(x)[1] - 0.008),
        xs_back,
        lambda x, z: std_grille_y_surface(x, z) + 0.019,
        depth_y=0.014,
        mat_idx=3,
    )

    # 2. Outer twin-kidney satin chrome / gloss bezel ring
    rim_t = 0.010
    top_front, top_in, top_back, top_in_back = [], [], [], []
    bot_front, bot_in, bot_back, bot_in_back = [], [], [], []
    for x in xs:
        zb, zt = std_kidney_z_bounds(x)
        yt = std_grille_y_surface(x, zt)
        yb = std_grille_y_surface(x, zb)
        top_front.append(bm.verts.new((x, yt - 0.003, zt + 0.002)))
        top_in.append(bm.verts.new((x, yt + 0.010, max(zb + 0.004, zt - rim_t))))
        top_back.append(bm.verts.new((x, yt + 0.032, zt + 0.002)))
        top_in_back.append(bm.verts.new((x, yt + 0.024, max(zb + 0.004, zt - rim_t))))

        bot_front.append(bm.verts.new((x, yb - 0.003, zb - 0.002)))
        bot_in.append(bm.verts.new((x, yb + 0.010, min(zt - 0.004, zb + rim_t))))
        bot_back.append(bm.verts.new((x, yb + 0.032, zb - 0.002)))
        bot_in_back.append(bm.verts.new((x, yb + 0.024, min(zt - 0.004, zb + rim_t))))

    for i in range(len(xs) - 1):
        for quad in [
            (top_in[i], top_in[i + 1], top_front[i + 1], top_front[i]),
            (top_front[i], top_front[i + 1], top_back[i + 1], top_back[i]),
            (top_back[i], top_back[i + 1], top_in_back[i + 1], top_in_back[i]),
            (bot_front[i], bot_front[i + 1], bot_in[i + 1], bot_in[i]),
            (bot_back[i], bot_back[i + 1], bot_front[i + 1], bot_front[i]),
            (bot_in_back[i], bot_in_back[i + 1], bot_back[i + 1], bot_back[i]),
        ]:
            f = bm.faces.new(quad)
            f.material_index = 1

    # 3. Central vertical kidney divider bridge (below etk800_logo_F)
    bm_add_swept_ribbon(
        bm,
        lambda x: (0.654, 0.734),
        [-0.017, -0.008, 0.0, 0.008, 0.017],
        lambda x, z: std_grille_y_surface(x, z) - 0.002,
        depth_y=0.022,
        mat_idx=1,
    )

    # 4. Crisp horizontal aero strakes & blue EV accent line cleanly inset inside each kidney
    for side in (-1.0, 1.0):
        bx_list = sorted([side * u for u in [0.038, 0.10, 0.17, 0.235, 0.275]])
        for z_bar, half_h, m_idx in [(0.728, 0.0026, 1), (0.703, 0.0026, 1), (0.678, 0.0032, 2)]:
            bm_add_swept_ribbon(
                bm,
                lambda x, zb=z_bar, hh=half_h: (zb - hh, zb + hh),
                bx_list,
                lambda x, z: std_grille_y_surface(x, z) + 0.004,
                depth_y=0.007,
                mat_idx=m_idx,
            )

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def wide_kidney_z_bounds(x):
    """Upper kidney opening bounds for Widebody bumper_F_sport (Z >= 0.642)."""
    u = abs(x)
    if u < 0.032:
        return 0.654, 0.768
    if u <= 0.24:
        t = (u - 0.032) / (0.24 - 0.032)
        zb = 0.648 - 0.004 * t
        zt = 0.778 + 0.004 * math.sin(t * math.pi)
        return zb, zt
    t = min(1.0, (u - 0.24) / (0.330 - 0.24))
    zb = 0.644 + 0.088 * (t ** 1.8)
    zt = 0.780 - 0.024 * (t ** 1.5)
    if zb >= zt - 0.004:
        mid = 0.5 * (zb + zt)
        return mid - 0.002, mid + 0.002
    return zb, zt


def wide_grille_y_surface(x, z):
    """Smooth paraboloid sitting 5mm cleanly ahead of widebody grille_hex (upper & lower slots) while behind crossbar & badge."""
    return -2.233 + 0.30 * (x * x) + 0.68 * max(0.0, z - 0.650)


def build_wide_closed_grille(name, shield_mat_name, accent_mat_name, hex_surf, mats_dict):
    bm = bmesh.new()
    mat_list = [shield_mat_name, "etk800_ev_gloss_black", accent_mat_name, "etk800_ev_satin_chrome"]

    xs = [-0.326 + i * (0.652 / 40.0) for i in range(41)]

    # Main closed shield seals upper hex mesh completely while staying behind etk800_logo_F_ttsport
    bm_add_swept_ribbon(
        bm,
        wide_kidney_z_bounds,
        xs,
        lambda x, z: wide_grille_y_surface(x, z),
        depth_y=0.012,
        mat_idx=0,
    )

    # Central EV vertical bridge
    bm_add_swept_ribbon(
        bm,
        lambda x: (0.655, 0.765),
        [-0.018, 0.0, 0.018],
        lambda x, z: wide_grille_y_surface(x, z) - 0.001,
        depth_y=0.010,
        mat_idx=1,
    )

    # Lower full-span EV aero accent trim (Z in [0.656, 0.666], completely below ttSport badge minZ=0.681)
    for side in (-1.0, 1.0):
        wx = sorted([side * u for u in [0.036, 0.12, 0.21, 0.285]])
        bm_add_swept_ribbon(
            bm,
            lambda x: (0.656, 0.666),
            wx,
            lambda x, z: wide_grille_y_surface(x, z) - 0.003,
            depth_y=0.007,
            mat_idx=2,
        )
        # Upper aero brow bar above Z=0.756 (above ttSport badge max Z=0.737!)
        ux = sorted([side * u for u in [0.045, 0.12, 0.20, 0.28]])
        bm_add_swept_ribbon(
            bm,
            lambda x: (0.756, 0.765),
            ux,
            lambda x, z: wide_grille_y_surface(x, z) - 0.003,
            depth_y=0.007,
            mat_idx=3,
        )

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def build_std_diffuser(name, main_mat, trim_mat, cut_tow, diff_surf, mats_dict):
    """Exhaustless Standard Rear Diffuser (etk800_diffuser_R)."""
    bm = bmesh.new()
    mat_list = [main_mat, trim_mat, "etk800_ev_matte_plastic"]

    def y_rear(x, z):
        # Pure smooth quadratic curve matching vanilla diffuser_R_a rear contour
        base = 2.375 - 0.215 * (x * x)
        if z < 0.31:
            base -= (0.31 - z) * 1.15
        return base

    def z_profile(x):
        u = abs(x)
        zt = 0.451 if u < 0.58 else 0.451 - 0.016 * ((u - 0.58) / 0.135) ** 1.6
        zb = 0.265
        if cut_tow and u < 0.088:
            zb = 0.412
        return zb, zt

    xs = sorted(set(
        [-0.712 + i * (1.424 / 36.0) for i in range(37)]
        + ([-0.089, -0.087, 0.087, 0.089] if cut_tow else [])
    ))

    # Build segmented valance panels (split around tow cutout if cut_tow)
    segments = [xs] if not cut_tow else [
        [x for x in xs if x <= -0.087],
        [x for x in xs if x >= 0.087],
        [x for x in xs if -0.089 <= x <= 0.089],
    ]
    for seg in segments:
        if len(seg) < 2:
            continue
        bm_add_swept_ribbon(bm, z_profile, seg, y_rear, depth_y=-0.036, mat_idx=0)

    # Upper trim accent strip across full width (Z = 0.436..0.447)
    bm_add_swept_ribbon(
        bm,
        lambda x: (0.436, 0.448 if abs(x) < 0.60 else 0.439),
        [-0.695 + i * (1.390 / 28.0) for i in range(29)],
        lambda x, z: y_rear(x, z) + 0.004,
        depth_y=-0.012,
        mat_idx=1,
    )

    # Bottom flat under-floor aero blade
    for x0, x1 in ([(-0.69, 0.69)] if not cut_tow else [(-0.69, -0.092), (0.092, 0.69)]):
        bm_add_prism_x(bm, x0, x1, 2.18, 2.275, 0.262, 0.274, 0.264, 0.278, mat_idx=2)

    # 4 vertical aero diffuser strakes (zero exhaust openings)
    for fx in [-0.42, -0.18, 0.18, 0.42]:
        yb_back = 2.342 - 0.215 * (fx * fx)
        bm_add_prism_x(bm, fx - 0.008, fx + 0.008, 2.20, yb_back + 0.005, 0.246, 0.272, 0.252, 0.342, mat_idx=0)

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def build_tt_diffuser(name, main_mat, trim_mat, cut_tow, diff_surf, mats_dict):
    """Exhaustless ttSport Rear Diffuser (etk800_diffuser_R_tt) with license plate recess clearance."""
    bm = bmesh.new()
    mat_list = [main_mat, trim_mat, "etk800_ev_matte_plastic"]

    def y_rear(x, z):
        u = abs(x)
        base = 2.393 - 0.235 * (x * x)
        if z < 0.31:
            base -= (0.31 - z) * 1.10
        # Recess center zone (|X|<=0.29, Z>=0.348) safely behind etk800_licenseplate_R_alt (Y=2.349)
        if u <= 0.29 and z >= 0.348:
            base = min(base, 2.337 - 0.08 * (x * x))
        return base

    def z_profile(x):
        u = abs(x)
        zt = 0.520 if u < 0.58 else 0.520 - 0.025 * ((u - 0.58) / 0.135) ** 1.6
        zb = 0.265
        if cut_tow and u < 0.088:
            zb = 0.415
        return zb, zt

    xs = sorted(set(
        [-0.712 + i * (1.424 / 38.0) for i in range(39)]
        + ([-0.089, -0.087, 0.087, 0.089] if cut_tow else [])
    ))
    segments = [xs] if not cut_tow else [
        [x for x in xs if x <= -0.087],
        [x for x in xs if x >= 0.087],
        [x for x in xs if -0.089 <= x <= 0.089],
    ]
    for seg in segments:
        if len(seg) < 2:
            continue
        bm_add_swept_ribbon(bm, z_profile, seg, y_rear, depth_y=-0.042, mat_idx=0)

    # Lower aero splitter tray & 6 vertical race fins (kept below Z=0.342 near center plate)
    for x0, x1 in ([(-0.70, 0.70)] if not cut_tow else [(-0.70, -0.092), (0.092, 0.70)]):
        bm_add_prism_x(bm, x0, x1, 2.16, 2.285, 0.258, 0.272, 0.262, 0.280, mat_idx=2)

    for fx in [-0.54, -0.34, -0.14, 0.14, 0.34, 0.54]:
        yb_back = 2.360 - 0.235 * (fx * fx)
        top_z = 0.340 if abs(fx) < 0.30 else 0.395
        bm_add_prism_x(bm, fx - 0.008, fx + 0.008, 2.18, yb_back + 0.010, 0.242, 0.270, 0.248, top_z, mat_idx=0)

    # Upper lip accent bar (above license plate Z=0.495..0.512)
    bm_add_swept_ribbon(
        bm,
        lambda x: (0.496, 0.510 if abs(x) < 0.60 else 0.502),
        [-0.68 + i * (1.36 / 28.0) for i in range(29)],
        lambda x, z: 2.393 - 0.235 * (x * x) + 0.003,
        depth_y=-0.012,
        mat_idx=1,
    )

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def build_wide_diffuser(name, main_mat, trim_mat, cut_tow, mats_dict):
    """Exhaustless Widebody Race EV Diffuser (plugs twin exhaust pockets, clears license plate)."""
    bm = bmesh.new()
    mat_list = [main_mat, trim_mat, "etk800_ev_matte_plastic"]

    # 1. Left & right contoured exhaust-pocket aero delete shrouds (X in +-[0.33, 0.675], smooth arch top)
    for side in (-1.0, 1.0):
        pxs = sorted([side * u for u in [0.335, 0.39, 0.45, 0.51, 0.57, 0.63, 0.675]])
        bm_add_swept_ribbon(
            bm,
            lambda x: (0.246, 0.422 - 0.036 * ((abs(x) - 0.49) / 0.185) ** 2),
            pxs,
            lambda x, z: 2.392 - 0.24 * (x * x),
            depth_y=-0.075,
            mat_idx=0,
        )
        # Subtle horizontal accent louver inside each exhaust-delete pod
        bm_add_swept_ribbon(
            bm,
            lambda x: (0.355, 0.369),
            sorted([side * u for u in [0.36, 0.49, 0.62]]),
            lambda x, z: 2.398 - 0.24 * (x * x),
            depth_y=-0.018,
            mat_idx=1,
        )

    # 2. Full-width under-bumper race ground-effect splitter shelf & lower valance (Z <= 0.332, clear below Widebody plate Z=0.39)
    shelf_ranges = [(-0.70, 0.70)] if not cut_tow else [(-0.70, -0.095), (0.095, 0.70)]
    for x0, x1 in shelf_ranges:
        n_steps = max(4, int((x1 - x0) / 0.05))
        sxs = [x0 + i * ((x1 - x0) / n_steps) for i in range(n_steps + 1)]
        bm_add_swept_ribbon(
            bm,
            lambda x: (0.228, 0.252),
            sxs,
            lambda x, z: 2.388 - 0.24 * (x * x),
            depth_y=-0.27,
            mat_idx=2,
        )
        # Lower valance backing skirt (Z=0.250..0.332) wrapping smoothly over stock lower lip (2.378)
        bm_add_swept_ribbon(
            bm,
            lambda x: (0.250, 0.332),
            sxs,
            lambda x, z: 2.386 - 0.24 * (x * x),
            depth_y=-0.052,
            mat_idx=0,
        )

    # 3. 6 vertical race aero strakes + 2 outboard endplates (flush with rear valance line)
    for fx in [-0.68, -0.54, -0.34, -0.14, 0.14, 0.34, 0.54, 0.68]:
        yb_back = 2.386 - 0.24 * (fx * fx)
        top_z = 0.330 if abs(fx) < 0.33 else (0.378 if abs(fx) < 0.66 else 0.392)
        bm_add_prism_x(bm, fx - 0.009, fx + 0.009, 2.12, yb_back + 0.008, 0.224, 0.250, 0.228, top_z, mat_idx=0)

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def build_undertray_F(mats_dict):
    """Flat aero front undertray (etk800_ev_undertray_F) matching etk800_tray_F nodes."""
    bm = bmesh.new()
    mat_list = ["etk800_ev_matte_plastic", "etk800_ev_aluminum_dark"]

    # Longitudinal segmented belly plate staying strictly within front wheel steering envelope
    stations = [
        (-1.93, 0.425, 0.244, 0.256),
        (-1.74, 0.385, 0.194, 0.208),
        (-1.55, 0.335, 0.184, 0.198),
        (-1.35, 0.335, 0.184, 0.198),
        (-1.16, 0.355, 0.184, 0.198),
        (-0.92, 0.415, 0.184, 0.198),
    ]
    rings = []
    for y, hw, zb, zt in stations:
        xs = [-hw, -0.22, -0.09, 0.09, 0.22, hw]
        top_v = [bm.verts.new((x, y, zt)) for x in xs]
        bot_v = [bm.verts.new((x, y, zb)) for x in xs]
        rings.append((top_v, bot_v))

    for i in range(len(rings) - 1):
        t0, b0 = rings[i]
        t1, b1 = rings[i + 1]
        for j in range(len(t0) - 1):
            bm.faces.new([t0[j], t1[j], t1[j + 1], t0[j + 1]]).material_index = 0
            bm.faces.new([b0[j], b0[j + 1], b1[j + 1], b1[j]]).material_index = 0
        bm.faces.new([b0[0], t0[0], t1[0], b1[0]]).material_index = 0
        bm.faces.new([t0[-1], b0[-1], b1[-1], t1[-1]]).material_index = 0

    for j in range(len(rings[0][0]) - 1):
        bm.faces.new([rings[0][1][j], rings[0][0][j], rings[0][0][j + 1], rings[0][1][j + 1]]).material_index = 0
        bm.faces.new([rings[-1][0][j], rings[-1][1][j], rings[-1][1][j + 1], rings[-1][0][j + 1]]).material_index = 0

    # Twin longitudinal stabilizing strakes
    for sx in (-0.24, 0.24):
        bm_add_box(bm, sx, -1.35, 0.180, 0.018, 0.72, 0.010, mat_idx=1)

    return create_mesh_object("etk800_ev_undertray_F", bm, mat_list, mats_dict, smooth=False)


def build_undertray_C(mats_dict):
    """Flat underfloor battery armor shield (etk800_ev_undertray_C)."""
    bm = bmesh.new()
    mat_list = ["etk800_ev_matte_plastic", "etk800_ev_aluminum_dark"]

    stations = [
        (-0.92, 0.44, 0.182, 0.196),
        (-0.80, 0.62, 0.181, 0.196),
        (-0.40, 0.635, 0.180, 0.195),
        (0.05, 0.635, 0.180, 0.195),
        (0.55, 0.635, 0.180, 0.195),
        (0.95, 0.61, 0.181, 0.196),
        (1.18, 0.37, 0.184, 0.198),
    ]
    rings = []
    for y, hw, zb, zt in stations:
        xs = [-hw, -hw * 0.70, 0.0, hw * 0.70, hw]
        top_v = [bm.verts.new((x, y, zt)) for x in xs]
        bot_v = [bm.verts.new((x, y, zb)) for x in xs]
        rings.append((top_v, bot_v))

    for i in range(len(rings) - 1):
        t0, b0 = rings[i]
        t1, b1 = rings[i + 1]
        for j in range(len(t0) - 1):
            bm.faces.new([t0[j], t1[j], t1[j + 1], t0[j + 1]]).material_index = 0
            bm.faces.new([b0[j], b0[j + 1], b1[j + 1], b1[j]]).material_index = 0
        bm.faces.new([b0[0], t0[0], t1[0], b1[0]]).material_index = 0
        bm.faces.new([t0[-1], b0[-1], b1[-1], t1[-1]]).material_index = 0

    for j in range(len(rings[0][0]) - 1):
        bm.faces.new([rings[0][1][j], rings[0][0][j], rings[0][0][j + 1], rings[0][1][j + 1]]).material_index = 0
        bm.faces.new([rings[-1][0][j], rings[-1][1][j], rings[-1][1][j + 1], rings[-1][0][j + 1]]).material_index = 0

    # Brushed dark aluminum center battery protection skid plate + outer venturi strakes
    bm_add_box(bm, 0.0, 0.05, 0.180, 0.84, 1.66, 0.008, mat_idx=1)
    for sx in (-0.49, 0.49):
        bm_add_box(bm, sx, 0.05, 0.178, 0.022, 1.68, 0.012, mat_idx=0)

    return create_mesh_object("etk800_ev_undertray_C", bm, mat_list, mats_dict, smooth=False)


# ---------------------------------------------------------------------------
# Phase E - Stage 15: Drivetrain, Batteries, Motors, HV Cables & Frunk
# ---------------------------------------------------------------------------

_FLOOR_BVHS_CACHE = None

FLOOR_CLEARANCE_MESHES = [
    "etk800_body",
    "etk800_body_sedan",
    "etk800_intcarpet",
    "etk800_intcarpet_sedan",
    "etk800_intcarpet_stripped",
    "etk800_intcarpet_sedan_stripped",
    "etk800_seat_FL",
    "etk800_seat_FL_sport",
    "etk800_seat_FR",
    "etk800_seat_FR_sport",
    "etk800_seats_R",
]


def build_floor_clearance_bvhs():
    """Load and cache world-space BVHTrees for all vanilla floor, carpet, and seat meshes."""
    global _FLOOR_BVHS_CACHE
    if _FLOOR_BVHS_CACHE is not None:
        return _FLOOR_BVHS_CACHE
    van = load_vanilla_meshes(FLOOR_CLEARANCE_MESHES)
    trees = {}
    for name, (pts, by_mat) in van.items():
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        for tris in by_mat.values():
            for i0, i1, i2 in tris:
                try:
                    bm.faces.new((vl[i0], vl[i1], vl[i2]))
                except ValueError:
                    pass
        trees[name] = BVHTree.FromBMesh(bm)
        bm.free()
    _FLOOR_BVHS_CACHE = trees
    return trees


def sample_floor_ceiling_z(x, y, floor_bvhs, margin=0.011, z_cap=0.370):
    """Sample minimum underside Z across body, carpet, and seat meshes on a symmetric 3x3 stencil."""
    z_min = 9.9
    ax = abs(x)
    for dx in (-0.015, 0.0, 0.015):
        for dy in (-0.015, 0.0, 0.015):
            px = ax + dx
            py = y + dy
            for sx in (1.0, -1.0):
                rx = sx * px
                for tree in floor_bvhs.values():
                    loc, _nrm, _idx, _dist = tree.ray_cast((rx, py, 0.05), (0.0, 0.0, 1.0), 1.0)
                    if loc is not None and loc.z < z_min:
                        z_min = loc.z
    if z_min > 5.0:
        return z_cap
    return min(z_cap, z_min - margin)


def _add_lofted_solid(bm, top_grid, bot_grid, mat_top=1, mat_bot=0, mat_side=0):
    """Build a closed watertight manifold solid from aligned top/bot (nx+1 x ny+1) vertex grids."""
    nx = len(top_grid) - 1
    ny = len(top_grid[0]) - 1
    for ix in range(nx):
        for iy in range(ny):
            bm.faces.new((top_grid[ix][iy], top_grid[ix + 1][iy], top_grid[ix + 1][iy + 1], top_grid[ix][iy + 1])).material_index = mat_top
            bm.faces.new((bot_grid[ix][iy], bot_grid[ix][iy + 1], bot_grid[ix + 1][iy + 1], bot_grid[ix + 1][iy])).material_index = mat_bot
    for ix in range(nx):
        bm.faces.new((top_grid[ix][0], bot_grid[ix][0], bot_grid[ix + 1][0], top_grid[ix + 1][0])).material_index = mat_side
        bm.faces.new((top_grid[ix][ny], top_grid[ix + 1][ny], bot_grid[ix + 1][ny], bot_grid[ix][ny])).material_index = mat_side
    for iy in range(ny):
        bm.faces.new((top_grid[0][iy], top_grid[0][iy + 1], bot_grid[0][iy + 1], bot_grid[0][iy])).material_index = mat_side
        bm.faces.new((top_grid[nx][iy], bot_grid[nx][iy], bot_grid[nx][iy + 1], top_grid[nx][iy + 1])).material_index = mat_side


def build_battery_pack(name, capacity_kwh, mats_dict, floor_bvhs=None):
    """Build floor-contoured underbody/tunnel/underseat battery enclosure + HV bus cables inside BAT-12."""
    if floor_bvhs is None:
        floor_bvhs = build_floor_clearance_bvhs()

    bm = bmesh.new()
    mat_list = [
        "etk800_ev_aluminum_dark",
        "etk800_ev_aluminum_cast",
        "etk800_ev_hv_orange",
        "etk800_ev_rubber_seal",
        "etk800_ev_blue_accent",
    ]

    if capacity_kwh == 40:
        # Compact rear under-seat contoured enclosure (X in [-0.47, +0.47], Y in [+0.71, +0.97])
        xs = [-0.47 + (0.94 * i / 24.0) for i in range(25)]
        ys = [0.71 + (0.26 * j / 12.0) for j in range(13)]
        z_bot = 0.212
        top_g, bot_g = [], []
        for x in xs:
            rt, rb = [], []
            for y in ys:
                zt = max(z_bot + 0.012, sample_floor_ceiling_z(x, y, floor_bvhs, margin=0.009, z_cap=0.368))
                rt.append(bm.verts.new((x, y, zt)))
                rb.append(bm.verts.new((x, y, z_bot)))
            top_g.append(rt)
            bot_g.append(rb)
        _add_lofted_solid(bm, top_g, bot_g, mat_top=1, mat_bot=0, mat_side=0)

        # Side mounting brackets tucked strictly below contoured outer floor ceiling
        for sx in (-0.482, 0.482):
            zt_s = sample_floor_ceiling_z(sx, 0.84, floor_bvhs, margin=0.014, z_cap=0.355)
            bm_add_box(bm, sx, 0.84, min(0.285, zt_s - 0.015), 0.024, 0.20, 0.026, mat_idx=1)

        # Front BMS junction tucked inside central tunnel (|X| <= 0.085, Y in [0.60, 0.69])
        bm_add_box(bm, 0.0, 0.645, 0.280, 0.17, 0.08, 0.085, mat_idx=1)
        for sign in (-1.0, 1.0):
            xo = sign * 0.032
            bm_add_tube(bm, [(xo, 0.61, 0.275), (xo, 0.20, 0.265), (xo, -0.60, 0.265), (xo, -1.03, 0.295)], 0.011, 10, mat_idx=2)
            bm_add_tube(bm, [(xo, 0.96, 0.285), (xo, 0.996, 0.310)], 0.011, 10, mat_idx=2)
            bm_add_box(bm, xo, 0.61, 0.275, 0.030, 0.030, 0.030, mat_idx=3)
    else:
        dims = {
            65: (0.54, -0.62, 0.92),
            85: (0.58, -0.72, 0.95),
            105: (0.61, -0.80, 0.97),
        }
        half_x, y_f, y_r = dims[capacity_kwh]
        z_bot = 0.199  # Cleanly above etk800_ev_undertray_C (max Z = 0.196)

        # Non-uniform X grid concentrating resolution across central tunnel walls (|X| = 0.06..0.26)
        base_x = [0.0, 0.04, 0.07, 0.095, 0.115, 0.135, 0.155, 0.175, 0.195, 0.215, 0.24, 0.27, 0.32, 0.38, 0.44, 0.50]
        pos_x = [v for v in base_x if v < half_x - 0.025] + [half_x]
        xs = sorted(set([-v for v in pos_x if v > 0.0] + pos_x))

        # Non-uniform Y grid concentrating resolution across front tunnel slope & rear seat kick-up
        ys_mid = [round(y_f + (0.56 - y_f) * (i / 24.0), 4) for i in range(25)]
        ys_kick = [0.59, 0.62, 0.65, 0.68, 0.71, 0.74, 0.77, 0.80, 0.84]
        ys_rear = [round(0.84 + (y_r - 0.84) * (i / 4.0), 4) for i in range(1, 5)]
        ys = sorted(set(ys_mid + ys_kick + ys_rear))

        top_g, bot_g = [], []
        for x in xs:
            rt, rb = [], []
            m_xy = 0.016 if 0.08 <= abs(x) <= 0.22 else 0.011
            for y in ys:
                zt = max(z_bot + 0.010, sample_floor_ceiling_z(x, y, floor_bvhs, margin=m_xy, z_cap=0.370))
                rt.append(bm.verts.new((x, y, zt)))
                rb.append(bm.verts.new((x, y, z_bot)))
            top_g.append(rt)
            bot_g.append(rb)
        _add_lofted_solid(bm, top_g, bot_g, mat_top=1, mat_bot=0, mat_side=0)

        # Side extruded crash guard rails staying strictly within floor clearance
        len_y = y_r - y_f
        cy = 0.5 * (y_f + y_r)
        for sx in (-1.0, 1.0):
            bm_add_box(bm, sx * (half_x + 0.009), cy, 0.2035, 0.018, len_y, 0.007, mat_idx=1)

        # Underfloor thermal cooling cross-ribs (Z in [0.1970, 0.1990] > undertray_C max Z=0.196)
        n_ribs = 6 if capacity_kwh == 65 else (7 if capacity_kwh == 85 else 8)
        for i in range(n_ribs):
            ry = y_f + 0.10 + i * ((len_y - 0.20) / (n_ribs - 1))
            bm_add_box(bm, 0.0, ry, 0.1980, (half_x * 2.0) - 0.10, 0.026, 0.002, mat_idx=1)

        # Front & rear tunnel-tucked HV junction headers + service disconnect (|X| <= 0.10)
        bm_add_box(bm, 0.0, y_f - 0.025, 0.255, 0.16, 0.06, 0.065, mat_idx=1)
        bm_add_box(bm, 0.0, y_r + 0.015, 0.265, 0.18, 0.05, 0.065, mat_idx=1)
        bm_add_box(bm, 0.06, y_f - 0.02, 0.295, 0.045, 0.045, 0.035, mat_idx=2)
        bm_add_box(bm, -0.06, y_f - 0.02, 0.295, 0.045, 0.045, 0.035, mat_idx=4)

        for sign in (-1.0, 1.0):
            xo = sign * 0.038
            bm_add_tube(bm, [(xo, y_f - 0.05, 0.255), (xo, y_f - 0.16, 0.275), (xo, -1.05, 0.295)], 0.011, 10, mat_idx=2)
            bm_add_tube(bm, [(xo, y_r + 0.035, 0.265), (xo, 0.996, 0.305)], 0.011, 10, mat_idx=2)
            bm_add_box(bm, xo, y_f - 0.05, 0.255, 0.030, 0.024, 0.030, mat_idx=3)
            bm_add_box(bm, xo, y_r + 0.035, 0.265, 0.030, 0.022, 0.030, mat_idx=3)

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def build_eaxle(name, is_front, is_dual, mats_dict):
    """Build detailed front/rear single or dual reduction e-axle with inverter & orange HV cables."""
    bm = bmesh.new()
    mat_list = ["etk800_ev_aluminum_cast", "etk800_ev_aluminum_dark", "etk800_ev_hv_orange", "etk800_ev_rubber_seal"]

    y_ax = -1.40 if is_front else 1.41
    z_hub = 0.328
    dir_bat = 1.0 if is_front else -1.0  # Direction toward mid-body battery / PDU

    if not is_dual:
        # Central reduction gearbox + differential bell + output CV cups
        bm_add_box(bm, 0.05, y_ax, z_hub, 0.16, 0.18, 0.15, mat_idx=0)
        bm_add_cylinder_x(bm, -0.22, 0.22, y_ax, z_hub, 0.055, 20, mat_idx=0)
        bm_add_cylinder_x(bm, -0.25, -0.20, y_ax, z_hub, 0.062, 16, mat_idx=1)
        bm_add_cylinder_x(bm, 0.20, 0.25, y_ax, z_hub, 0.062, 16, mat_idx=1)
        # Mounting cradle ears
        for sx in (-0.18, 0.18):
            bm_add_box(bm, sx, y_ax + dir_bat * 0.07, z_hub + 0.04, 0.06, 0.08, 0.05, mat_idx=0)
        # Top SiC single inverter
        bm_add_box(bm, 0.0, y_ax, z_hub + 0.095, 0.28, 0.16, 0.052, mat_idx=1)
        bm_add_box(bm, 0.0, y_ax, z_hub + 0.123, 0.25, 0.13, 0.010, mat_idx=0)
        # Twin orange HV leads routing toward body / battery
        for sx in (-0.045, 0.045):
            y1 = y_ax + dir_bat * 0.09
            y2 = y_ax + dir_bat * 0.22
            y3 = -1.05 if is_front else 1.05
            z_end = 0.44 if is_front else 0.31
            bm_add_tube(bm, [(sx, y1, z_hub + 0.095), (sx, y2, z_hub + 0.09), (sx, y3, z_end)], 0.010, 10, mat_idx=2)
            bm_add_box(bm, sx, y1, z_hub + 0.095, 0.028, 0.028, 0.028, mat_idx=3)
    else:
        # Dual independent L/R gearboxes + bridge cradle + twin-channel wide inverter
        for sx in (-0.15, 0.15):
            bm_add_box(bm, sx * 0.55, y_ax, z_hub, 0.11, 0.18, 0.145, mat_idx=0)
            bm_add_cylinder_x(bm, sx - 0.12, sx + 0.12, y_ax, z_hub, 0.056, 18, mat_idx=0)
        bm_add_cylinder_x(bm, -0.34, -0.29, y_ax, z_hub, 0.062, 16, mat_idx=1)
        bm_add_cylinder_x(bm, 0.29, 0.34, y_ax, z_hub, 0.062, 16, mat_idx=1)
        bm_add_box(bm, 0.0, y_ax, z_hub - 0.055, 0.42, 0.14, 0.032, mat_idx=0)
        # Wide dual-channel inverter module
        bm_add_box(bm, 0.0, y_ax, z_hub + 0.098, 0.44, 0.17, 0.056, mat_idx=1)
        bm_add_box(bm, 0.0, y_ax, z_hub + 0.128, 0.40, 0.14, 0.012, mat_idx=0)
        for sx in (-0.14, -0.09, 0.09, 0.14):
            y1 = y_ax + dir_bat * 0.09
            y2 = y_ax + dir_bat * 0.22
            y3 = -1.05 if is_front else 1.15
            x_end = (sx * 0.48) if not is_front else sx
            z_end = 0.44 if is_front else 0.305
            bm_add_tube(bm, [(sx, y1, z_hub + 0.098), (sx, y2, z_hub + 0.092), (x_end, y3, z_end)], 0.0095, 10, mat_idx=2)
            bm_add_box(bm, sx, y1, z_hub + 0.098, 0.026, 0.026, 0.026, mat_idx=3)

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def build_motor_unit(bm, x0, x1, cy, cz, radius, accent_mat_idx):
    """Add a ribbed electric motor stator cylinder + end bells + cooling ribs + trim ring."""
    bm_add_cylinder_x(bm, x0, x1, cy, cz, radius, 24, mat_idx=0)
    # Billet end-caps
    bm_add_cylinder_x(bm, x0 - 0.014, x0, cy, cz, radius * 0.88, 24, mat_idx=1)
    bm_add_cylinder_x(bm, x1, x1 + 0.014, cy, cz, radius * 0.88, 24, mat_idx=1)
    # Anodized accent ring (Blue 200kW / Red 450kW)
    mid_x = 0.5 * (x0 + x1)
    bm_add_cylinder_x(bm, mid_x - 0.018, mid_x + 0.018, cy, cz, radius + 0.004, 24, mat_idx=accent_mat_idx)
    # Cooling fins along length
    span = abs(x1 - x0)
    n_fins = 5 if span < 0.20 else 7
    for i in range(n_fins):
        fx = min(x0, x1) + 0.02 + i * ((span - 0.04) / max(1, n_fins - 1))
        if abs(fx - mid_x) > 0.022:
            bm_add_cylinder_x(bm, fx - 0.004, fx + 0.004, cy, cz, radius + 0.005, 24, mat_idx=1)
    # Top 3-phase HV terminal lug block
    bm_add_box(bm, mid_x, cy, cz + radius + 0.010, 0.075, 0.055, 0.024, mat_idx=1)
    bm_add_box(bm, mid_x, cy, cz + radius + 0.024, 0.055, 0.036, 0.010, mat_idx=3)


def build_motor_mesh(name, is_front, is_dual, is_450kw, mats_dict):
    bm = bmesh.new()
    accent_mat = "etk800_ev_perf_red" if is_450kw else "etk800_ev_blue_accent"
    mat_list = ["etk800_ev_aluminum_dark", "etk800_ev_aluminum_cast", accent_mat, "etk800_ev_hv_orange"]

    y_ax = -1.40 if is_front else 1.41
    cz = 0.332
    radius = 0.095 if is_450kw else 0.082

    if not is_dual:
        x_left = -0.265 if is_450kw else -0.240
        build_motor_unit(bm, x_left, -0.025, y_ax, cz, radius, 2)
    else:
        outer_x = 0.305 if is_450kw else 0.275
        build_motor_unit(bm, -outer_x, -0.095, y_ax, cz, radius, 2)
        build_motor_unit(bm, 0.095, outer_x, y_ax, cz, radius, 2)

    return create_mesh_object(name, bm, mat_list, mats_dict, smooth=False)


def build_front_inverter(mats_dict):
    """Build front bay HV PDU / DC-DC / OBC assembly & orange HV harness cleanly tucked clear of firewall & steering."""
    bm = bmesh.new()
    mat_list = [
        "etk800_ev_aluminum_cast",
        "etk800_ev_aluminum_dark",
        "etk800_ev_hv_orange",
        "etk800_ev_rubber_seal",
        "etk800_ev_blue_accent",
    ]

    # Rear firewall HV PDU & DC-DC stack shifted -26 mm forward (Y in [-1.1385, -0.9935], clearing firewall Y=-0.9657)
    bm_add_box(bm, 0.0, -1.066, 0.505, 0.56, 0.145, 0.125, mat_idx=0)
    bm_add_box(bm, 0.0, -1.066, 0.573, 0.50, 0.120, 0.018, mat_idx=1)
    # Cooling fins across PDU top
    for fx in [-0.20 + i * 0.04 for i in range(11)]:
        bm_add_box(bm, fx, -1.066, 0.586, 0.008, 0.110, 0.014, mat_idx=0)
    # EV badge bar on PDU
    bm_add_box(bm, 0.0, -1.132, 0.555, 0.24, 0.015, 0.022, mat_idx=4)

    # Shortened forward HV orange cable exit stub (stays Y >= -1.170, clearing HQ Front E-Axle & Motors)
    for sx in (-0.08, 0.08):
        bm_add_tube(bm, [(sx, -1.138, 0.490), (sx, -1.154, 0.468), (sx, -1.168, 0.445)], 0.011, 10, mat_idx=2)
        bm_add_box(bm, sx, -1.138, 0.490, 0.032, 0.026, 0.032, mat_idx=3)
    # Rear tunnel HV cables dropping cleanly under firewall lip (Y = -0.994 -> -0.935, Z >= 0.340 clears battery HV lines)
    for sx in (-0.045, 0.045):
        bm_add_tube(bm, [(sx, -0.994, 0.455), (sx, -0.988, 0.385), (sx, -0.960, 0.352), (sx, -0.935, 0.340)], 0.011, 10, mat_idx=2)
        bm_add_box(bm, sx, -0.994, 0.455, 0.032, 0.026, 0.032, mat_idx=3)

    return create_mesh_object("etk800_ev_front_inverter_mesh", bm, mat_list, mats_dict, smooth=False)


def build_frunk_tub(mats_dict):
    """Build OEM-grade contoured 3D Frunk tub & engine-bay dress-up shroud (fits cargo_load_box_S_frunk)."""
    bm = bmesh.new()
    mat_list = [
        "etk800_ev_matte_plastic",
        "etk800_ev_rubber_seal",
        "etk800_ev_aluminum_dark",
        "etk800_ev_hv_orange",
        "etk800_ev_satin_chrome",
    ]

    # Inner usable tub dimensions:
    #   Floor: X in [-0.34, +0.34], Y in [-1.68, -1.19], Z = 0.528 (supports cargo box at Z=0.545..0.670)
    #   Upper rim: X in [-0.36, +0.36], Y in [-1.72, -1.16], Z = 0.708 (front, clears radtubes Z>=0.718) .. 0.735 (rear)
    #   Side covers trimmed inboard |X| <= 0.412 (clears etk800_body* apron |X|=0.4337)

    # 1. Tub floor + molded floor mat ribs
    bm_add_box(bm, 0.0, -1.440, 0.522, 0.690, 0.505, 0.014, mat_idx=0)
    for rx in [-0.26, -0.17, -0.085, 0.0, 0.085, 0.17, 0.26]:
        bm_add_box(bm, rx, -1.440, 0.531, 0.014, 0.45, 0.005, mat_idx=1)

    # 2. Sloped perimeter walls (front pulled rearward to Y=-1.716, lower rim Z=0.708..0.735)
    # Front wall
    bm_add_prism_x(bm, -0.345, 0.345, -1.716, -1.685, 0.528, 0.708, 0.522, 0.708, mat_idx=0)
    # Rear wall
    bm_add_prism_x(bm, -0.355, 0.355, -1.190, -1.155, 0.522, 0.735, 0.528, 0.735, mat_idx=0)
    # Left & right side walls
    for side in (-1.0, 1.0):
        x_in = side * 0.340
        x_out = side * 0.362
        pts = [
            (min(x_in, x_out), -1.705, 0.522),
            (max(x_in, x_out), -1.705, 0.522),
            (max(x_in, x_out), -1.170, 0.522),
            (min(x_in, x_out), -1.170, 0.522),
            (min(x_in, x_out), -1.705, 0.708),
            (max(x_in, x_out), -1.705, 0.708),
            (max(x_in, x_out), -1.170, 0.735),
            (min(x_in, x_out), -1.170, 0.735),
        ]
        vs = [bm.verts.new(p) for p in pts]
        for fidx in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
            bm.faces.new([vs[k] for k in fidx]).material_index = 0

    # 3. Left & right OEM engine-bay dress-up side covers (trimmed inboard |X| <= 0.412, clearing apron |X|=0.4337)
    for side in (-1.0, 1.0):
        xc = side * 0.382
        bm_add_prism_x(bm, xc - 0.030, xc + 0.030, -1.705, -1.155, 0.704, 0.716, 0.728, 0.740, mat_idx=0)

    # 4. Rear HV service access cover panel above PDU (|X| <= 0.412, Y in [-1.155, -1.000], Z ~ 0.734..0.750)
    bm_add_prism_x(bm, -0.412, 0.412, -1.155, -1.000, 0.730, 0.744, 0.736, 0.750, mat_idx=2)
    bm_add_box(bm, 0.0, -1.075, 0.748, 0.32, 0.022, 0.008, mat_idx=3)
    bm_add_box(bm, 0.0, -1.120, 0.745, 0.16, 0.036, 0.008, mat_idx=4)

    # 5. Rubber weatherstrip lip seal around tub perimeter (Z <= 0.716 front, <= 0.743 rear)
    bm_add_box(bm, 0.0, -1.712, 0.712, 0.724, 0.022, 0.014, mat_idx=1)
    bm_add_box(bm, 0.0, -1.155, 0.739, 0.744, 0.024, 0.014, mat_idx=1)
    for side in (-1.0, 1.0):
        bm_add_prism_x(bm, side * 0.360 - 0.011, side * 0.360 + 0.011, -1.720, -1.144, 0.705, 0.719, 0.732, 0.746, mat_idx=1)

    return create_mesh_object("etk800_ev_frunk_tub_mesh", bm, mat_list, mats_dict, smooth=False)


# ---------------------------------------------------------------------------
# Headless Preview Renderer (writes 4 inspection PNGs under docs/validation/previews)
# ---------------------------------------------------------------------------

def import_vanilla_preview_meshes(vanilla, names, mats_dict):
    """Create temporary read-only preview objects for visual alignment checks (not exported)."""
    objs = []
    preview_mat = bpy.data.materials.new("vanilla_ref_grey")
    if hasattr(preview_mat, "use_nodes") and not preview_mat.use_nodes:
        preview_mat.use_nodes = True
    bsdf = preview_mat.node_tree.nodes.get("Principled BSDF") if preview_mat.node_tree else None
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.36, 0.39, 0.44, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.45

    hex_mat = bpy.data.materials.new("vanilla_ref_hex")
    if hasattr(hex_mat, "use_nodes") and not hex_mat.use_nodes:
        hex_mat.use_nodes = True
    b2 = hex_mat.node_tree.nodes.get("Principled BSDF") if hex_mat.node_tree else None
    if b2:
        b2.inputs["Base Color"].default_value = (0.04, 0.04, 0.05, 1.0)
        b2.inputs["Roughness"].default_value = 0.70

    badge_mat = bpy.data.materials.new("vanilla_ref_badge")
    if hasattr(badge_mat, "use_nodes") and not badge_mat.use_nodes:
        badge_mat.use_nodes = True
    b3 = badge_mat.node_tree.nodes.get("Principled BSDF") if badge_mat.node_tree else None
    if b3:
        b3.inputs["Base Color"].default_value = (0.85, 0.88, 0.94, 1.0)
        b3.inputs["Metallic"].default_value = 0.95
        b3.inputs["Roughness"].default_value = 0.15

    for n in names:
        if n not in vanilla:
            continue
        pts, by_mat = vanilla[n]
        me = bpy.data.meshes.new(f"_ref_{n}")
        verts = pts
        faces = []
        mat_indices = []
        mat_list = []
        for mname, tris in by_mat.items():
            if "hex" in mname:
                mat_list.append(hex_mat)
            elif "lettering" in mname or "logo" in n:
                mat_list.append(badge_mat)
            else:
                mat_list.append(preview_mat)
            m_idx = len(mat_list) - 1
            for t in tris:
                faces.append(t)
                mat_indices.append(m_idx)
        me.from_pydata(verts, [], faces)
        for m in mat_list:
            me.materials.append(m)
        for p_idx, poly in enumerate(me.polygons):
            poly.material_index = mat_indices[p_idx]
        obj = bpy.data.objects.new(f"_ref_{n}", me)
        bpy.context.scene.collection.objects.link(obj)
        objs.append(obj)
    return objs


def render_preview(out_png, cam_pos, target_pos, visible_objs):
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.hide_render = obj not in visible_objs

    cam_data = bpy.data.cameras.new("_preview_cam")
    cam_obj = bpy.data.objects.new("_preview_cam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(cam_pos)
    direction = Vector(target_pos) - Vector(cam_pos)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj

    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(cam_obj, do_unlink=True)
    bpy.data.cameras.remove(cam_data)


def setup_render_studio():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    sc.render.resolution_x = 960
    sc.render.resolution_y = 600
    sc.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("StudioWorld")
    if hasattr(world, "use_nodes") and not world.use_nodes:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background") if world.node_tree else None
    if bg:
        bg.inputs["Color"].default_value = (0.18, 0.20, 0.24, 1.0)
        bg.inputs["Strength"].default_value = 1.2
    sc.world = world

    for idx, (loc, energy) in enumerate([((-2.5, -4.0, 2.8), 650), ((2.5, 4.0, 2.6), 650), ((0.0, 0.0, -2.5), 420)]):
        ld = bpy.data.lights.new(f"KeyLight_{idx}", type="POINT")
        ld.energy = energy
        lo = bpy.data.objects.new(f"KeyLight_{idx}", ld)
        lo.location = loc
        sc.collection.objects.link(lo)


# ---------------------------------------------------------------------------
# Main build pipeline
# ---------------------------------------------------------------------------

def main():
    os.makedirs(BLENDER_DIR, exist_ok=True)
    os.makedirs(PREVIEW_DIR, exist_ok=True)

    vanilla = load_vanilla_meshes([
        "etk800_grille",
        "etk800_bumper_F_b",
        "etk800_bumper_F_sport",
        "etk800_logo_F",
        "etk800_logo_F_ttsport",
        "etk800_diffuser_R_a",
        "etk800_diffuser_R_b",
        "etk800_bumper_R_a",
        "etk800_bumper_R_b",
        "etk800_bumper_R_sport",
        "etk800_hood",
    ])

    grille_pts = vanilla["etk800_grille"][0]
    grille_surf = SurfacePredictor(grille_pts, fallback_y=-2.18)

    sport_pts, sport_mats = vanilla["etk800_bumper_F_sport"]
    upper_hex_pts = [sport_pts[v] for t in sport_mats.get("grille_hex-material", []) for v in t if sport_pts[v][2] >= 0.64]
    hex_surf = SurfacePredictor(upper_hex_pts, fallback_y=-2.18)

    diff_a_surf = SurfacePredictor(vanilla["etk800_diffuser_R_a"][0], fallback_y=2.34)
    diff_b_surf = SurfacePredictor(vanilla["etk800_diffuser_R_b"][0], fallback_y=2.36)

    # ---- SCENE 1: Exterior Aero (Stage 14) ----
    clear_scene()
    mats = ensure_materials()
    exterior_objs = [
        build_std_closed_grille("etk800_ev_grille_F_gloss", "etk800_ev_gloss_black", "etk800_ev_satin_chrome", "etk800_ev_blue_accent", grille_surf, mats),
        build_std_closed_grille("etk800_ev_grille_F_carbon", "etk800_ev_carbon", "etk800_ev_gloss_black", "etk800_ev_blue_accent", grille_surf, mats),
        build_std_closed_grille("etk800_ev_grille_F_body", "etk800_ev_body_paint", "etk800_ev_satin_chrome", "etk800_ev_satin_chrome", grille_surf, mats),
        build_wide_closed_grille("etk800_ev_grille_F_wide_gloss", "etk800_ev_gloss_black", "etk800_ev_blue_accent", hex_surf, mats),
        build_wide_closed_grille("etk800_ev_grille_F_wide_carbon", "etk800_ev_carbon", "etk800_ev_perf_red", hex_surf, mats),

        build_std_diffuser("etk800_ev_diffuser_R_std_matte", "etk800_ev_matte_plastic", "etk800_ev_matte_plastic", False, diff_a_surf, mats),
        build_std_diffuser("etk800_ev_diffuser_R_std_matte_cut", "etk800_ev_matte_plastic", "etk800_ev_matte_plastic", True, diff_a_surf, mats),
        build_std_diffuser("etk800_ev_diffuser_R_std_gloss", "etk800_ev_gloss_black", "etk800_ev_satin_chrome", False, diff_a_surf, mats),
        build_std_diffuser("etk800_ev_diffuser_R_std_gloss_cut", "etk800_ev_gloss_black", "etk800_ev_satin_chrome", True, diff_a_surf, mats),
        build_std_diffuser("etk800_ev_diffuser_R_std_body", "etk800_ev_body_paint", "etk800_ev_gloss_black", False, diff_a_surf, mats),
        build_std_diffuser("etk800_ev_diffuser_R_std_body_cut", "etk800_ev_body_paint", "etk800_ev_gloss_black", True, diff_a_surf, mats),

        build_tt_diffuser("etk800_ev_diffuser_R_tt_matte", "etk800_ev_matte_plastic", "etk800_ev_satin_chrome", False, diff_b_surf, mats),
        build_tt_diffuser("etk800_ev_diffuser_R_tt_matte_cut", "etk800_ev_matte_plastic", "etk800_ev_satin_chrome", True, diff_b_surf, mats),
        build_tt_diffuser("etk800_ev_diffuser_R_tt_carbon", "etk800_ev_carbon", "etk800_ev_blue_accent", False, diff_b_surf, mats),
        build_tt_diffuser("etk800_ev_diffuser_R_tt_carbon_cut", "etk800_ev_carbon", "etk800_ev_blue_accent", True, diff_b_surf, mats),

        build_wide_diffuser("etk800_ev_diffuser_R_wide_matte", "etk800_ev_matte_plastic", "etk800_ev_satin_chrome", False, mats),
        build_wide_diffuser("etk800_ev_diffuser_R_wide_matte_cut", "etk800_ev_matte_plastic", "etk800_ev_satin_chrome", True, mats),
        build_wide_diffuser("etk800_ev_diffuser_R_wide_carbon", "etk800_ev_carbon", "etk800_ev_perf_red", False, mats),
        build_wide_diffuser("etk800_ev_diffuser_R_wide_carbon_cut", "etk800_ev_carbon", "etk800_ev_perf_red", True, mats),

        build_undertray_F(mats),
        build_undertray_C(mats),
    ]

    export_objects_collada_141(exterior_objs, os.path.join(SRC_ETK800, "etk800_ev_exterior.dae"))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLENDER_DIR, "etk800_ev_exterior.blend"))

    # Render exterior alignment previews with temporary vanilla reference meshes
    setup_render_studio()
    ref_objs = import_vanilla_preview_meshes(
        vanilla, ["etk800_bumper_F_b", "etk800_logo_F", "etk800_bumper_F_sport", "etk800_logo_F_ttsport", "etk800_bumper_R_a", "etk800_bumper_R_sport"], mats
    )
    ref_map = {o.name: o for o in ref_objs}
    ext_map = {o.name: o for o in exterior_objs}

    render_preview(
        os.path.join(PREVIEW_DIR, "preview_front_grille.png"),
        (0.55, -3.05, 0.85),
        (0.0, -2.18, 0.70),
        {ref_map["_ref_etk800_bumper_F_b"], ref_map["_ref_etk800_logo_F"], ext_map["etk800_ev_grille_F_gloss"]},
    )
    render_preview(
        os.path.join(PREVIEW_DIR, "preview_front_grille_wide.png"),
        (0.55, -3.05, 0.85),
        (0.0, -2.18, 0.70),
        {ref_map["_ref_etk800_bumper_F_sport"], ref_map["_ref_etk800_logo_F_ttsport"], ext_map["etk800_ev_grille_F_wide_carbon"]},
    )
    render_preview(
        os.path.join(PREVIEW_DIR, "preview_rear_diffusers.png"),
        (0.65, 3.25, 0.55),
        (0.0, 2.30, 0.35),
        {ref_map["_ref_etk800_bumper_R_sport"], ext_map["etk800_ev_diffuser_R_wide_carbon"]},
    )
    render_preview(
        os.path.join(PREVIEW_DIR, "preview_rear_diffuser_std.png"),
        (0.65, 3.25, 0.55),
        (0.0, 2.30, 0.36),
        {ref_map["_ref_etk800_bumper_R_a"], ext_map["etk800_ev_diffuser_R_std_gloss"]},
    )

    # ---- SCENE 2: Drivetrain, Batteries, HV Cables & Frunk (Stage 15) ----
    clear_scene()
    mats = ensure_materials()
    dt_objs = [
        build_battery_pack("etk800_ev_battery_40_mesh", 40, mats),
        build_battery_pack("etk800_ev_battery_65_mesh", 65, mats),
        build_battery_pack("etk800_ev_battery_85_mesh", 85, mats),
        build_battery_pack("etk800_ev_battery_105_mesh", 105, mats),

        build_eaxle("etk800_ev_eaxle_F_single_mesh", True, False, mats),
        build_eaxle("etk800_ev_eaxle_F_dual_mesh", True, True, mats),
        build_eaxle("etk800_ev_eaxle_R_single_mesh", False, False, mats),
        build_eaxle("etk800_ev_eaxle_R_dual_mesh", False, True, mats),

        build_motor_mesh("etk800_ev_motor_F_200_mesh", True, False, False, mats),
        build_motor_mesh("etk800_ev_motor_F_450_mesh", True, False, True, mats),
        build_motor_mesh("etk800_ev_motor_F_dual_400_mesh", True, True, False, mats),
        build_motor_mesh("etk800_ev_motor_F_dual_900_mesh", True, True, True, mats),

        build_motor_mesh("etk800_ev_motor_R_200_mesh", False, False, False, mats),
        build_motor_mesh("etk800_ev_motor_R_450_mesh", False, False, True, mats),
        build_motor_mesh("etk800_ev_motor_R_dual_400_mesh", False, True, False, mats),
        build_motor_mesh("etk800_ev_motor_R_dual_900_mesh", False, True, True, mats),

        build_front_inverter(mats),
        build_frunk_tub(mats),
    ]

    export_objects_collada_141(dt_objs, os.path.join(SRC_ETK800, "etk800_ev_drivetrain.dae"))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLENDER_DIR, "etk800_ev_drivetrain_frunk.blend"))

    # Render underbody & frunk visual verification PNGs
    setup_render_studio()
    dt_map = {o.name: o for o in dt_objs}
    render_preview(
        os.path.join(PREVIEW_DIR, "preview_underbody.png"),
        (2.35, 0.25, -2.85),
        (0.0, 0.0, 0.28),
        {
            dt_map["etk800_ev_battery_105_mesh"],
            dt_map["etk800_ev_eaxle_F_dual_mesh"],
            dt_map["etk800_ev_motor_F_dual_900_mesh"],
            dt_map["etk800_ev_eaxle_R_dual_mesh"],
            dt_map["etk800_ev_motor_R_dual_900_mesh"],
            dt_map["etk800_ev_front_inverter_mesh"],
        },
    )

    # Create temporary cargo_load_box_S visualization inside frunk (not exported)
    bm_cargo = bmesh.new()
    bm_add_box(bm_cargo, 0.0, -1.46, 0.6075, 0.250, 0.295, 0.125, mat_idx=0)
    cargo_vis = create_mesh_object("_vis_cargo_S", bm_cargo, ["etk800_ev_blue_accent"], mats)

    render_preview(
        os.path.join(PREVIEW_DIR, "preview_frunk_bay.png"),
        (0.85, -2.15, 1.42),
        (0.0, -1.36, 0.60),
        {
            dt_map["etk800_ev_frunk_tub_mesh"],
            dt_map["etk800_ev_front_inverter_mesh"],
            dt_map["etk800_ev_eaxle_F_dual_mesh"],
            dt_map["etk800_ev_motor_F_dual_900_mesh"],
            cargo_vis,
        },
    )

    print(
        f"PHASE_E_BUILD_OK exterior_meshes={len(exterior_objs)} drivetrain_meshes={len(dt_objs)}"
    )


if __name__ == "__main__":
    main()
