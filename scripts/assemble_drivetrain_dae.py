import json
import os
import sys
import tempfile
import xml.etree.ElementTree as ET

import bmesh
import bpy
from mathutils.bvhtree import BVHTree

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import build_ev_3d_assets as base3d

PROJECT_ROOT = r"C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
FRONT_HQ_DAE = os.path.join(PROJECT_ROOT, "assets", "blender", "front_eaxle_hq", "etk800_ev_front_eaxle_family.dae")
REAR_HQ_DAE = os.path.join(PROJECT_ROOT, "assets", "blender", "rear_eaxle_hq", "etk800_ev_eaxle_R_hq.dae")
EXTERIOR_DAE = os.path.join(PROJECT_ROOT, "src", "vehicles", "etk800", "etk800_ev_exterior.dae")
OUT_DRIVETRAIN_DAE = os.path.join(PROJECT_ROOT, "src", "vehicles", "etk800", "etk800_ev_drivetrain.dae")
REPORT_JSON = os.path.join(PROJECT_ROOT, "docs", "validation", "bvh_drivetrain_report.json")
PREVIEW_DIR = os.path.join(PROJECT_ROOT, "docs", "validation", "previews")

COLLADA_NS = "http://www.collada.org/2005/11/COLLADASchema"
XSI_NS = "http://www.w3.org/2001/XMLSchema-instance"
NS = {"c": COLLADA_NS}

BASE_MATERIALS_RGBA = {
    "etk800_ev_aluminum_cast": (0.54, 0.56, 0.59, 1.0),
    "etk800_ev_aluminum_dark": (0.14, 0.15, 0.17, 1.0),
    "etk800_ev_satin_chrome": (0.74, 0.77, 0.81, 1.0),
    "etk800_ev_hv_orange": (0.95, 0.28, 0.02, 1.0),
    "etk800_ev_rubber_seal": (0.032, 0.034, 0.036, 1.0),
    "etk800_ev_matte_plastic": (0.055, 0.058, 0.064, 1.0),
    "etk800_ev_blue_accent": (0.06, 0.52, 0.92, 1.0),
    "etk800_ev_perf_red": (0.72, 0.06, 0.07, 1.0),
    "etk800_ev_hv_label": (0.92, 0.72, 0.05, 1.0),
    "etk800_ev_hv_label_R": (0.92, 0.72, 0.05, 1.0),
    "etk800_ev_gloss_black": (0.02, 0.02, 0.025, 1.0),
}

VANILLA_FRONT_NAMES = [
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
]

VANILLA_REAR_NAMES = [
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
]

VANILLA_FRUNK_NAMES = [
    "etk800_radiator",
    "etk_radtube_i4",
    "etk_radtube_i6",
    "etk_radtube_v8",
    "etk800_hood",
    "etk800_hood_sport",
    "etk800_strutbrace_F",
    "etk800_strutbrace_F_extra",
]


def canon_mat_name(raw_name, remap=None):
    base = raw_name[:-9] if raw_name.endswith("-material") else raw_name
    if remap and base in remap:
        return remap[base]
    return base


def generate_base_ev_dae(tmp_path, floor_bvhs):
    """Build floor-contoured batteries + shifted front inverter + trimmed frunk tub."""
    base3d.clear_scene()
    mats = base3d.ensure_materials()
    base_objs = [
        base3d.build_battery_pack("etk800_ev_battery_40_mesh", 40, mats, floor_bvhs=floor_bvhs),
        base3d.build_battery_pack("etk800_ev_battery_65_mesh", 65, mats, floor_bvhs=floor_bvhs),
        base3d.build_battery_pack("etk800_ev_battery_85_mesh", 85, mats, floor_bvhs=floor_bvhs),
        base3d.build_battery_pack("etk800_ev_battery_105_mesh", 105, mats, floor_bvhs=floor_bvhs),
        base3d.build_front_inverter(mats),
        base3d.build_frunk_tub(mats),
    ]
    base3d.export_objects_collada_141(base_objs, tmp_path)


def extract_source_entries(dae_path, remap=None):
    """Parse <geometry> and <node> entries from a COLLADA file, canonicalizing materials."""
    with open(dae_path, "rb") as fh:
        raw = fh.read()
    if raw.startswith(b"\xef\xbb\xbf"):
        raise ValueError(f"UTF-8 BOM detected in source DAE: {dae_path}")
    src_root = ET.fromstring(raw.decode("utf-8"))

    geoms_by_id = {}
    for g in src_root.findall(".//c:library_geometries/c:geometry", NS):
        geoms_by_id[g.attrib["id"]] = g

    used_mats = []
    seen_mats = set()
    entries = []

    for node in src_root.findall(".//c:library_visual_scenes/c:visual_scene/c:node", NS):
        ig = node.find("c:instance_geometry", NS)
        if ig is None:
            continue
        geom_id = ig.attrib["url"].lstrip("#")
        geom_el = geoms_by_id[geom_id]

        node_mats = []
        for tr in geom_el.findall(".//c:triangles", NS):
            cmat = canon_mat_name(tr.attrib.get("material", ""), remap=remap)
            sym = f"{cmat}-material"
            tr.attrib["material"] = sym
            if cmat not in seen_mats:
                seen_mats.add(cmat)
                used_mats.append(cmat)
            if sym not in node_mats:
                node_mats.append(sym)

        bm_el = ig.find("c:bind_material", NS)
        if bm_el is not None:
            ig.remove(bm_el)
        bm_new = ET.SubElement(ig, f"{{{COLLADA_NS}}}bind_material")
        tc_new = ET.SubElement(bm_new, f"{{{COLLADA_NS}}}technique_common")
        for sym in node_mats:
            im_new = ET.SubElement(tc_new, f"{{{COLLADA_NS}}}instance_material", {"symbol": sym, "target": f"#{sym}"})
            ET.SubElement(im_new, f"{{{COLLADA_NS}}}bind_vertex_input", {
                "semantic": "UVChannel_1",
                "input_semantic": "TEXCOORD",
                "input_set": "0",
            })

        if node.find("c:matrix", NS) is None:
            m_el = ET.Element(f"{{{COLLADA_NS}}}matrix", {"sid": "transform"})
            m_el.text = "1 0 0 0 0 1 0 0 0 0 1 0 0 0 0 1"
            node.insert(0, m_el)

        entries.append((geom_el, node))

    return entries, used_mats


def merge_collada_141(sources_spec, out_path):
    """Merge multiple COLLADA 1.4.1 sources losslessly into one BeamNG-safe COLLADA 1.4.1 XML."""
    ET.register_namespace("", COLLADA_NS)
    ET.register_namespace("xsi", XSI_NS)

    all_entries = []
    all_mats = []
    seen_mats = set()
    seen_node_names = set()

    for src_path, remap in sources_spec:
        entries, src_mats = extract_source_entries(src_path, remap=remap)
        for m in src_mats:
            if m not in seen_mats:
                seen_mats.add(m)
                all_mats.append(m)
        for geom_el, node_el in entries:
            nname = node_el.attrib.get("name", "")
            if nname in seen_node_names:
                raise ValueError(f"Duplicate mesh node during merge: {nname}")
            seen_node_names.add(nname)
            all_entries.append((geom_el, node_el))

    root = ET.Element(
        f"{{{COLLADA_NS}}}COLLADA",
        {
            "version": "1.4.1",
            f"{{{XSI_NS}}}schemaLocation": f"{COLLADA_NS} http://www.khronos.org/files/collada_schema_1_4_1.xsd",
        },
    )

    asset = ET.SubElement(root, f"{{{COLLADA_NS}}}asset")
    contrib = ET.SubElement(asset, f"{{{COLLADA_NS}}}contributor")
    ET.SubElement(contrib, f"{{{COLLADA_NS}}}author").text = "Lev00"
    ET.SubElement(contrib, f"{{{COLLADA_NS}}}authoring_tool").text = "ETK800 EV Integrated HQ Pipeline"
    ET.SubElement(asset, f"{{{COLLADA_NS}}}created").text = "2026-11-27T20:15:00Z"
    ET.SubElement(asset, f"{{{COLLADA_NS}}}modified").text = "2026-11-27T20:15:00Z"
    ET.SubElement(asset, f"{{{COLLADA_NS}}}unit", {"name": "meter", "meter": "1"})
    ET.SubElement(asset, f"{{{COLLADA_NS}}}up_axis").text = "Z_UP"

    lib_eff = ET.SubElement(root, f"{{{COLLADA_NS}}}library_effects")
    for mname in all_mats:
        r, g, b, a = BASE_MATERIALS_RGBA.get(mname, base3d.MATERIALS_SPEC.get(mname, (0.5, 0.5, 0.5, 1.0)))
        eff = ET.SubElement(lib_eff, f"{{{COLLADA_NS}}}effect", {"id": f"{mname}-effect"})
        prof = ET.SubElement(eff, f"{{{COLLADA_NS}}}profile_COMMON")
        tech = ET.SubElement(prof, f"{{{COLLADA_NS}}}technique", {"sid": "common"})
        lamb = ET.SubElement(tech, f"{{{COLLADA_NS}}}lambert")
        emis = ET.SubElement(lamb, f"{{{COLLADA_NS}}}emission")
        ET.SubElement(emis, f"{{{COLLADA_NS}}}color", {"sid": "emission"}).text = "0 0 0 1"
        diff = ET.SubElement(lamb, f"{{{COLLADA_NS}}}diffuse")
        ET.SubElement(diff, f"{{{COLLADA_NS}}}color", {"sid": "diffuse"}).text = f"{r:.4f} {g:.4f} {b:.4f} {a:.4f}"
        ior = ET.SubElement(lamb, f"{{{COLLADA_NS}}}index_of_refraction")
        ET.SubElement(ior, f"{{{COLLADA_NS}}}float", {"sid": "ior"}).text = "1.45"

    lib_mat = ET.SubElement(root, f"{{{COLLADA_NS}}}library_materials")
    for mname in all_mats:
        mat_el = ET.SubElement(lib_mat, f"{{{COLLADA_NS}}}material", {"id": f"{mname}-material", "name": mname})
        ET.SubElement(mat_el, f"{{{COLLADA_NS}}}instance_effect", {"url": f"#{mname}-effect"})

    lib_geom = ET.SubElement(root, f"{{{COLLADA_NS}}}library_geometries")
    for geom_el, _node_el in all_entries:
        lib_geom.append(geom_el)

    lib_vs = ET.SubElement(root, f"{{{COLLADA_NS}}}library_visual_scenes")
    vs = ET.SubElement(lib_vs, f"{{{COLLADA_NS}}}visual_scene", {"id": "Scene", "name": "Scene"})
    for _geom_el, node_el in all_entries:
        vs.append(node_el)

    scene = ET.SubElement(root, f"{{{COLLADA_NS}}}scene")
    ET.SubElement(scene, f"{{{COLLADA_NS}}}instance_visual_scene", {"url": "#Scene"})

    ET.indent(root, space="  ")
    xml_body = ET.tostring(root, encoding="utf-8", xml_declaration=False)
    full_bytes = b'<?xml version="1.0" encoding="utf-8"?>\n' + xml_body + b"\n"
    full_bytes = full_bytes.replace(b"\r\n", b"\n")

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as fh:
        fh.write(full_bytes)

    return list(seen_node_names), all_mats


def parse_dae_bvhs(dae_path):
    """Build world-space BVHTree, tri count, and bounds for every mesh inside a COLLADA file."""
    root = ET.fromstring(open(dae_path, "rb").read().decode("utf-8"))
    geom_to_node = {}
    for node in root.findall(".//c:library_visual_scenes/c:visual_scene/c:node", NS):
        nname = node.attrib["name"]
        m_el = node.find("c:matrix", NS)
        m = [float(x) for x in m_el.text.split()] if (m_el is not None and m_el.text) else [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
        for ig in node.findall("c:instance_geometry", NS):
            geom_to_node[ig.attrib["url"].lstrip("#")] = (nname, m)

    out = {}
    for geom in root.findall(".//c:library_geometries/c:geometry", NS):
        gid = geom.attrib["id"]
        nname, m = geom_to_node[gid]
        fa = geom.find(".//c:mesh/c:source/c:float_array", NS)
        vals = [float(x) for x in fa.text.split()]
        pts = [
            (
                m[0] * vals[i] + m[1] * vals[i + 1] + m[2] * vals[i + 2] + m[3],
                m[4] * vals[i] + m[5] * vals[i + 1] + m[6] * vals[i + 2] + m[7],
                m[8] * vals[i] + m[9] * vals[i + 1] + m[10] * vals[i + 2] + m[11],
            )
            for i in range(0, len(vals), 3)
        ]
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        tc = 0
        for tr in geom.findall(".//c:triangles", NS):
            inps = tr.findall("c:input", NS)
            st = max(int(inp.attrib.get("offset", "0")) for inp in inps) + 1
            idxs = [int(x) for x in tr.find("c:p", NS).text.split()]
            vi = idxs[0::st]
            for k in range(0, len(vi), 3):
                tc += 1
                try:
                    bm.faces.new((vl[vi[k]], vl[vi[k + 1]], vl[vi[k + 2]]))
                except ValueError:
                    pass
        tree = BVHTree.FromBMesh(bm)
        bm.free()
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        zs = [p[2] for p in pts]
        out[nname] = (tree, tc, (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))
    return out


def build_vanilla_trees(vanilla_dict, body_mode=None):
    trees = {}
    for name, (pts, by_mat) in vanilla_dict.items():
        bm = bmesh.new()
        vl = [bm.verts.new(p) for p in pts]
        bm.verts.ensure_lookup_table()
        for tris in by_mat.values():
            for i0, i1, i2 in tris:
                if name in ("etk800_body_sedan", "etk800_body"):
                    cy = (pts[i0][1] + pts[i1][1] + pts[i2][1]) / 3.0
                    cz = (pts[i0][2] + pts[i1][2] + pts[i2][2]) / 3.0
                    if body_mode == "front" and cy > -0.70:
                        continue
                    if body_mode == "rear" and (cy < 0.80 or cz > 0.75):
                        continue
                try:
                    bm.faces.new((vl[i0], vl[i1], vl[i2]))
                except ValueError:
                    pass
        trees[name] = BVHTree.FromBMesh(bm)
        bm.free()
    return trees


def verify_assembled_drivetrain(dae_path, floor_bvhs):
    """Verify exact 18 meshes, bounds, and 0 BVHTree overlaps across ALL EV & vanilla ETK800 assemblies."""
    ev_data = parse_dae_bvhs(dae_path)
    if len(ev_data) != 18:
        raise RuntimeError(f"Expected 18 meshes in {dae_path}, got {len(ev_data)}: {sorted(ev_data.keys())}")

    ext_data = parse_dae_bvhs(EXTERIOR_DAE) if os.path.isfile(EXTERIOR_DAE) else {}

    all_van_names = sorted(set(VANILLA_FRONT_NAMES + VANILLA_REAR_NAMES + VANILLA_FRUNK_NAMES + ["etk800_body_sedan", "etk800_body"]))
    vanilla = base3d.load_vanilla_meshes(all_van_names)
    front_vanilla = build_vanilla_trees({k: vanilla[k] for k in VANILLA_FRONT_NAMES + ["etk800_body_sedan", "etk800_body"]}, "front")
    rear_vanilla = build_vanilla_trees({k: vanilla[k] for k in VANILLA_REAR_NAMES + ["etk800_body_sedan", "etk800_body"]}, "rear")
    full_vanilla = build_vanilla_trees(vanilla, None)

    front_hq_names = [
        "etk800_ev_eaxle_F_single_mesh",
        "etk800_ev_eaxle_F_dual_mesh",
        "etk800_ev_motor_F_100_mesh",
        "etk800_ev_motor_F_250_mesh",
        "etk800_ev_motor_F_dual_200_mesh",
        "etk800_ev_motor_F_dual_500_mesh",
    ]
    rear_hq_names = [
        "etk800_ev_eaxle_R_single_mesh",
        "etk800_ev_eaxle_R_dual_mesh",
        "etk800_ev_motor_R_100_mesh",
        "etk800_ev_motor_R_250_mesh",
        "etk800_ev_motor_R_dual_200_mesh",
        "etk800_ev_motor_R_dual_500_mesh",
    ]
    battery_names = [
        "etk800_ev_battery_40_mesh",
        "etk800_ev_battery_65_mesh",
        "etk800_ev_battery_85_mesh",
        "etk800_ev_battery_105_mesh",
    ]

    total_hits = 0
    mesh_reports = {}
    print("=== Integrated Drivetrain DAE BVHTree Gate (18 meshes) ===")
    for name in sorted(ev_data.keys()):
        tree, tc, bnd = ev_data[name]
        targets = {}
        if name in front_hq_names:
            targets.update(front_vanilla)
            targets["etk800_ev_front_inverter_mesh"] = ev_data["etk800_ev_front_inverter_mesh"][0]
            targets["etk800_ev_frunk_tub_mesh"] = ev_data["etk800_ev_frunk_tub_mesh"][0]
            for bn in battery_names:
                targets[bn] = ev_data[bn][0]
        elif name in rear_hq_names:
            targets.update(rear_vanilla)
            for bn in battery_names:
                targets[bn] = ev_data[bn][0]
        elif name in battery_names:
            targets.update(floor_bvhs)
            for vn in ("etk800_underbody_cladding", "etk800_subframe_F", "etk800_subframe_F_wide", "etk800_subframe_R", "etk800_subframe_R_wide"):
                targets[vn] = full_vanilla[vn]
            for un in ("etk800_ev_undertray_F", "etk800_ev_undertray_C"):
                if un in ext_data:
                    targets[un] = ext_data[un][0]
            targets["etk800_ev_front_inverter_mesh"] = ev_data["etk800_ev_front_inverter_mesh"][0]
            for an in front_hq_names + rear_hq_names:
                targets[an] = ev_data[an][0]
        elif name == "etk800_ev_front_inverter_mesh":
            for vn in ("etk800_body", "etk800_body_sedan", "etk800_steeringbox", "etk800_subframe_F", "etk800_subframe_F_wide"):
                targets[vn] = full_vanilla[vn]
            targets["etk800_ev_frunk_tub_mesh"] = ev_data["etk800_ev_frunk_tub_mesh"][0]
            for an in front_hq_names + battery_names:
                targets[an] = ev_data[an][0]
        elif name == "etk800_ev_frunk_tub_mesh":
            for vn in ["etk800_body", "etk800_body_sedan"] + VANILLA_FRUNK_NAMES:
                targets[vn] = full_vanilla[vn]
            targets["etk800_ev_front_inverter_mesh"] = ev_data["etk800_ev_front_inverter_mesh"][0]
            for an in front_hq_names:
                targets[an] = ev_data[an][0]

        hits = {}
        for tn, tt in targets.items():
            ov = tree.overlap(tt)
            if ov:
                hits[tn] = len(ov)
                total_hits += len(ov)

        status = "CLEAR (0 overlaps)" if not hits else f"COLLISION: {hits}"
        print(
            f"  {name:<32} tris={tc:5d} "
            f"X[{bnd[0]:+.4f},{bnd[1]:+.4f}] Y[{bnd[2]:+.4f},{bnd[3]:+.4f}] Z[{bnd[4]:+.4f},{bnd[5]:+.4f}] -> {status}"
        )
        mesh_reports[name] = {
            "tris": tc,
            "bounds": [round(v, 5) for v in bnd],
            "overlaps": hits,
        }

    self_pairs = [
        ("etk800_ev_eaxle_F_single_mesh", "etk800_ev_motor_F_100_mesh"),
        ("etk800_ev_eaxle_F_single_mesh", "etk800_ev_motor_F_250_mesh"),
        ("etk800_ev_eaxle_F_dual_mesh", "etk800_ev_motor_F_dual_200_mesh"),
        ("etk800_ev_eaxle_F_dual_mesh", "etk800_ev_motor_F_dual_500_mesh"),
        ("etk800_ev_eaxle_R_single_mesh", "etk800_ev_motor_R_100_mesh"),
        ("etk800_ev_eaxle_R_single_mesh", "etk800_ev_motor_R_250_mesh"),
        ("etk800_ev_eaxle_R_dual_mesh", "etk800_ev_motor_R_dual_200_mesh"),
        ("etk800_ev_eaxle_R_dual_mesh", "etk800_ev_motor_R_dual_500_mesh"),
    ]
    self_report = {}
    for a, b in self_pairs:
        ov_len = len(ev_data[a][0].overlap(ev_data[b][0]))
        self_report[f"{a}__x__{b}"] = ov_len
        if ov_len > 0:
            total_hits += ov_len
        print(f"  SELF {a} x {b}: {ov_len}")

    report = {
        "status": "PASSED" if total_hits == 0 else "FAILED",
        "meshCount": len(ev_data),
        "totalOverlaps": total_hits,
        "selfPairs": self_report,
        "meshes": mesh_reports,
    }
    os.makedirs(os.path.dirname(REPORT_JSON), exist_ok=True)
    with open(REPORT_JSON, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(report, fh, indent=2)
        fh.write("\n")

    print(f"INTEGRATED_BVH_COLLISIONS={total_hits} (report: {REPORT_JSON})")
    if total_hits > 0:
        raise RuntimeError(f"BVHTree detected {total_hits} overlapping triangle pairs!")


def _import_dae_for_preview(dae_path, mats_dict):
    root = ET.parse(dae_path).getroot()
    g2n = {}
    for node in root.findall(".//c:library_visual_scenes/c:visual_scene/c:node", NS):
        nname = node.attrib["name"]
        m_el = node.find("c:matrix", NS)
        m = [float(x) for x in m_el.text.split()] if (m_el is not None and m_el.text) else [1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]
        for ig in node.findall("c:instance_geometry", NS):
            g2n[ig.attrib["url"].lstrip("#")] = (nname, m)
    objs = {}
    for geom in root.findall(".//c:library_geometries/c:geometry", NS):
        nname, m = g2n[geom.attrib["id"]]
        fa = geom.find(".//c:mesh/c:source/c:float_array", NS)
        vals = [float(x) for x in fa.text.split()]
        pts = [(m[0]*vals[i]+m[1]*vals[i+1]+m[2]*vals[i+2]+m[3],
                m[4]*vals[i]+m[5]*vals[i+1]+m[6]*vals[i+2]+m[7],
                m[8]*vals[i]+m[9]*vals[i+1]+m[10]*vals[i+2]+m[11]) for i in range(0, len(vals), 3)]
        faces, mat_idxs, mat_list = [], [], []
        for tr in geom.findall(".//c:triangles", NS):
            mname = canon_mat_name(tr.attrib.get("material", ""))
            if mname not in mat_list:
                mat_list.append(mname)
            midx = mat_list.index(mname)
            inps = tr.findall("c:input", NS)
            st = max(int(inp.attrib.get("offset", "0")) for inp in inps) + 1
            idxs = [int(x) for x in tr.find("c:p", NS).text.split()]
            vi = idxs[0::st]
            for k in range(0, len(vi), 3):
                faces.append((vi[k], vi[k + 1], vi[k + 2]))
                mat_idxs.append(midx)
        me = bpy.data.meshes.new(nname)
        me.from_pydata(pts, [], faces)
        for mname in mat_list:
            me.materials.append(mats_dict.get(mname, mats_dict["etk800_ev_aluminum_dark"]))
        for pi, poly in enumerate(me.polygons):
            poly.material_index = mat_idxs[pi]
        obj = bpy.data.objects.new(nname, me)
        bpy.context.scene.collection.objects.link(obj)
        objs[nname] = obj
    return objs


def render_drivetrain_previews(floor_bvhs):
    """Render updated underbody, contoured battery clearance, and frunk bay verification PNGs."""
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    base3d.clear_scene()
    mats = base3d.ensure_materials()
    dt_map = _import_dae_for_preview(OUT_DRIVETRAIN_DAE, mats)

    base3d.setup_render_studio()

    # 1. Underbody preview (105 kWh + Dual F/R E-Axles & 500 kW Motors + Front Inverter)
    under_set = {
        dt_map["etk800_ev_battery_105_mesh"],
        dt_map["etk800_ev_eaxle_F_dual_mesh"],
        dt_map["etk800_ev_motor_F_dual_500_mesh"],
        dt_map["etk800_ev_eaxle_R_dual_mesh"],
        dt_map["etk800_ev_motor_R_dual_500_mesh"],
        dt_map["etk800_ev_front_inverter_mesh"],
    }
    base3d.render_preview(
        os.path.join(PREVIEW_DIR, "preview_underbody.png"),
        (2.35, 0.25, -2.85),
        (0.0, 0.0, 0.28),
        under_set,
    )

    # 2. Contoured 105 kWh battery + translucent cabin floor/carpet/seat clearance check
    van_floor = base3d.load_vanilla_meshes(["etk800_intcarpet_sedan", "etk800_seat_FL_sport", "etk800_seat_FR_sport"])
    ref_floor_objs = base3d.import_vanilla_preview_meshes(
        van_floor, ["etk800_intcarpet_sedan", "etk800_seat_FL_sport", "etk800_seat_FR_sport"], mats
    )
    glass_ref = bpy.data.materials.new("_ref_translucent_floor")
    glass_ref.use_nodes = True
    bsdf = glass_ref.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.35, 0.55, 0.85, 1.0)
        bsdf.inputs["Alpha"].default_value = 0.28
        bsdf.inputs["Roughness"].default_value = 0.35
    for ro in ref_floor_objs:
        ro.data.materials.clear()
        ro.data.materials.append(glass_ref)

    base3d.render_preview(
        os.path.join(PREVIEW_DIR, "preview_battery_clearance.png"),
        (1.65, -0.35, 1.05),
        (0.0, 0.15, 0.28),
        {dt_map["etk800_ev_battery_105_mesh"]} | set(ref_floor_objs),
    )

    # 3. Frunk bay + front inverter + vanilla radiator/radtube context
    van_front = base3d.load_vanilla_meshes(["etk800_radiator", "etk_radtube_i4"])
    ref_front_objs = base3d.import_vanilla_preview_meshes(van_front, ["etk800_radiator", "etk_radtube_i4"], mats)
    bm_cargo = bmesh.new()
    base3d.bm_add_box(bm_cargo, 0.0, -1.46, 0.6075, 0.250, 0.295, 0.125, mat_idx=0)
    cargo_vis = base3d.create_mesh_object("_vis_cargo_S", bm_cargo, ["etk800_ev_blue_accent"], mats)

    base3d.render_preview(
        os.path.join(PREVIEW_DIR, "preview_frunk_bay.png"),
        (0.95, -2.20, 1.38),
        (0.0, -1.36, 0.58),
        {
            dt_map["etk800_ev_frunk_tub_mesh"],
            dt_map["etk800_ev_front_inverter_mesh"],
            dt_map["etk800_ev_eaxle_F_dual_mesh"],
            dt_map["etk800_ev_motor_F_dual_500_mesh"],
            cargo_vis,
        } | set(ref_front_objs),
    )


def main():
    floor_bvhs = base3d.build_floor_clearance_bvhs()
    with tempfile.TemporaryDirectory() as tmpdir:
        base_dae = os.path.join(tmpdir, "base_ev.dae")
        generate_base_ev_dae(base_dae, floor_bvhs)
        nodes, mats = merge_collada_141(
            [
                (base_dae, None),
                (FRONT_HQ_DAE, None),
                (REAR_HQ_DAE, {"etk800_ev_hv_label": "etk800_ev_hv_label_R"}),
            ],
            OUT_DRIVETRAIN_DAE,
        )
        print(f"MERGED_DAE_OK: {OUT_DRIVETRAIN_DAE} (nodes={len(nodes)}, mats={mats})")

    verify_assembled_drivetrain(OUT_DRIVETRAIN_DAE, floor_bvhs)
    render_drivetrain_previews(floor_bvhs)


if __name__ == "__main__":
    main()
