# ETK 800 EV — Front E-Axle External Modeling Handoff & Prompt

Bu klasördeki tüm dosyalar, BeamNG.drive **ETK 800 Series (`etk800.dae`)** ön şasi / alt şasi (*front subframe & suspension*) geometrisinin birebir referans ölçüleriyle dışarıda profesyonel bir **Ön E-Axle + Elektrik Motoru** seti modellenmesi için hazırlanmıştır.

## Handoff Dosya Listesi

| Dosya | Açıklama | Koordinat / Not |
|---|---|---|
| `etk800_front_bay_reference.blend` | Blender 5.2 ana sahne (koleksiyonlara ayrılmış, renk kodlu) | BeamNG `Z_UP` (`1.0 = 1 m`) |
| `etk800_front_bay_reference.glb` | glTF 2.0 ikili referans sahne | glTF `+Y Up` (Blender içe aktarımında otomatik düzelir) |
| `etk800_front_bay_reference.obj` (+ `.mtl`) | Evrensel Wavefront OBJ + materyal | BeamNG `Z_UP` (`forward=Y, up=Z`) |
| `etk800_front_bay_reference.dae` | COLLADA `1.4.1` (`2005/11`) sahne | BeamNG `Z_UP`, `1 m` |
| `ref_front_bay_iso.png` | Perspektif ön bölme genel görünümü | Şeffaf gövde kabuğu + mor stok diff |
| `ref_front_bay_top.png` | Üstten ortografik boşluk/eksen görünümü | CV merkezleri ve direksiyon kutusu net görünür |
| `ref_front_bay_side.png` | Yandan ortografik yükseklik/tavan görünümü | Kırmızı frunk tavanı (`Z=0.515`) ve alt taban boşluğu |

### Referans Sahnedeki Renk Kodları & Koleksiyonlar
- **`Ref_Subframe_and_Suspension`**:
  - Mavi çelik aks milleri: `etk800_halfshaft_F` / `_wide`
  - Sarı/pirinç direksiyon kutusu: `etk800_steeringbox` (kesinlikle çarpışmayacak!)
  - Turuncu viraj demiri: `etk800_swaybar_F` (önde kalır)
  - Gri alt şasi & salıncak/amortisörler: `etk800_subframe_F`, `lowerarm_F_a/b`, `strut_F`
- **`Ref_Legacy_Diff`**:
  - Mor `etk800_diff_F`: eski içten yanmalı ön diferansiyel (dışarıda çalışırken gizleyebilirsiniz; sadece konum referansıdır).
- **`Ref_Clearance_Guides`**:
  - Parlak yeşil flanş + pimler: **`_anchor_CV_inner_FL`** ve **`_anchor_CV_inner_FR`** (`X = ±0.3551, Y = -1.4000, Z = +0.3200, R = 0.036 m`). Yeni E-Axle çıkış flanşları tam bu iki pime oturmalıdır.
  - Kırmızı tel kafes tavan: **`_clearance_frunk_ceiling`** (`Z = 0.515..0.525 m`) — tüm parçalar **`Z <= 0.510 m`** altında kalmalıdır.
  - Mint yeşili tel kafes kutu: **`_clearance_front_axle_safe_zone`** (`X ∈ [-0.352, +0.352], Y ∈ [-1.50, -1.12], Z ∈ [+0.275, +0.495]`) — ana güvenli hacim.

---

## Copy-Paste Ready Prompt (İngilizce — 3D Sanatçı / AI 3D / Blender Pipeline İçin)

Aşağıdaki bloğu doğrudan kopyalayıp modelleme yapacağınız yere yapıştırın:

```text
TASK:
Model an OEM-grade, BMW i4 / iX M60 / Porsche PPE inspired Front E-Axle Drive Unit Family for a BeamNG.drive ETK 800 EV conversion mod, fitted strictly inside the supplied vanilla front bay reference package (`etk800_front_bay_reference.blend` / `.glb` / `.obj` / `.dae`).

DO NOT modify any vanilla subframe, steering rack, swaybar, lower arms, halfshafts, or body geometry. Design exclusively the new EV drivetrain meshes inside the existing OEM clearances.

1. COORDINATE SYSTEM, SCALE & ORIENTATION:
- BeamNG right-handed Z-up coordinate system in meters (1.0 unit = 1.0 m).
  - +X = Driver Left | -X = Passenger Right
  - -Y = Vehicle Forward (front bumper) | +Y = Vehicle Rearward
  - +Z = Up | -Z = Down
- All delivered objects must have applied transforms (Location 0,0,0, Rotation 0,0,0, Scale 1,1,1) in world space directly aligned to the reference scene.

2. EXACT MATING ANCHORS & HARD CLEARANCE ENVELOPES:
- Inner CV Joint Coupling Flanges (`etk800_halfshaft_F` / `_wide`):
  - Left Inner CV Center:  X = -0.3551 m, Y = -1.4000 m, Z = +0.3200 m (flange radius R = 0.036 m)
  - Right Inner CV Center: X = +0.3551 m, Y = -1.4000 m, Z = +0.3200 m (flange radius R = 0.036 m)
  - Your axle reduction housing / bolted output cup flanges must meet X = ±0.3551 m cleanly along (Y = -1.4000, Z = +0.3200) with zero gap and without engulfing the tripod CV boot outward of |X| > 0.362 m.
- Hard Non-Intersection Keep-Out Zones (ZERO mesh overlap allowed):
  - Steering Rack (`etk800_steeringbox`): occupies X[-0.373, +0.373], Y[-1.552, -1.440], Z[+0.197, +0.275]. Keep all axle/motor geometry either at Y >= -1.435 or Z >= +0.282 above the rack.
  - Subframe Center Pan (`etk800_subframe_F`): sits at Z[0.189, 0.266] across Y[-1.50, -1.14]. Keep main axle sump Z >= +0.274 m (only sculpted rubber-bushed side mounting lugs may rest cleanly on subframe crossmember tabs without penetrating solid subframe rails).
  - Front Frunk Tub (`etk800_ev_frunk` overhead floor): starts at Z >= +0.515 m across Y[-1.76, -1.14]. Strict hard ceiling: ENTIRE front e-axle + inverter + HV plugs must stay at Z <= +0.510 m.
  - Front Swaybar (`etk800_swaybar_F`): bar crosses at Y[-1.694, -1.667], Z[0.339, 0.366]. Keep everything rearward of Y >= -1.62 m (target envelope: Y ∈ [-1.50, -1.12]).
  - Side Chassis Rails & Control Arms (`lowerarm_F_a/b`, body bay): lateral clearance |X| <= 0.309..0.350 away from halfshaft axis, and max upper width |X| <= 0.360 at Y[-1.25, -1.05]. Only the circular differential output neck + bolted CV flange extends to |X| = 0.3551 at (Y = -1.4000, Z = +0.3200).
- Recommended Main Safe Envelope:
  - X ∈ [-0.352, +0.352] m, Y ∈ [-1.500, -1.120] m, Z ∈ [+0.275, +0.495] m (shown by `_clearance_front_axle_safe_zone`).

3. REQUIRED OBJECT NAMES (EXACT SPELLING — 6 SEPARATE MESH OBJECTS IN ONE FILE):
Notice the updated power ratings (100 kW and 250 kW per motor):
  A. `etk800_ev_eaxle_F_single_mesh`  (target ~1,800–2,800 tris)
     - Single-motor parallel-axis / concentric front transaxle housing:
       - Ribbed die-cast aluminum reduction gearcase bridging to both output CV flanges at (±0.3551, -1.4000, +0.3200)
       - Machined 6-bolt output adapter rings & oil seal collars
       - Structural subframe mounting arms with black rubber bushing sleeves
       - Top-mounted SiC Power Inverter module (`Z <= 0.495`) with anodized dark finned lid, recessed caution placard area, 2× orange HV DC input glands (pointing toward -X/+Y firewall route), 3-phase copper/orange busbar bridge down to motor slot, black aluminum coolant spigots + hoses.
  B. `etk800_ev_eaxle_F_dual_mesh`    (target ~2,200–3,200 tris)
     - Symmetric Twin-Motor Front Drive Unit housing:
       - Central twin-chamber ribbed cast aluminum helical gearbox + torque-vectoring dual output shafts reaching (±0.3551, -1.4000, +0.3200)
       - Wide low-profile upper dual-SiC inverter penthouse (`Z <= 0.495`) spanning cleanly over the twin gearcase
       - Symmetric Left & Right orange HV Y-conduit looms + coolant T-manifold feeding both motors.
  C. `etk800_ev_motor_F_100_mesh`     (target ~900–1,400 tris)
     - 100 kW Compact Front Traction Motor that mates cleanly to the motor flange of `etk800_ev_eaxle_F_single_mesh`:
       - Compact cylindrical/octagonal-ribbed stator barrel (radius ~0.070–0.074 m, length ~0.23–0.25 m), rear/top-offset so it clears steering rack, radiator, and frunk (`Z <= 0.495`)
       - Circumferential + axial cooling fins with beveled tips, cast end-bell with perimeter M8 flange bolts, terminal block with orange HV lead & ETK blue badge accent band.
  D. `etk800_ev_motor_F_250_mesh`     (target ~1,100–1,600 tris)
     - 250 kW Performance Front Traction Motor mating to `etk800_ev_eaxle_F_single_mesh`:
       - Larger, wider, heavier-finned high-output stator barrel (radius ~0.078–0.082 m, length ~0.26–0.28 m) staying strictly inside X[-0.30, +0.30], Y[-1.49, -1.13], Z[+0.278, +0.495]
       - Deep CNC-style cooling jacket ribs, dual coolant nipple ports, reinforced bolted end-caps, red performance accent ring, thick orange HV busbar lug housing.
  E. `etk800_ev_motor_F_dual_200_mesh` (target ~1,600–2,400 tris)
     - Symmetric Left + Right Twin 100 kW Motors (200 kW combined) mating cleanly into both sides/ports of `etk800_ev_eaxle_F_dual_mesh`, mirrored symmetrically in X, staying cleanly inside the safe envelope.
  F. `etk800_ev_motor_F_dual_500_mesh` (target ~1,800–2,600 tris)
     - Symmetric Left + Right Twin 250 kW Performance Motors (500 kW combined) mating cleanly into `etk800_ev_eaxle_F_dual_mesh` with performance red trim, twin orange HV phase feeds, and zero clearance violations.

4. DETAILING & TOPOLOGY QUALITY STANDARD (NO BOXY PRIMITIVES):
- Every major casing must look genuinely automotive-engineered (like BeamNG Vivace / Cherrier EV / BMW i4 M50 eDrive teardown quality, NOT bare blocks or smooth raw cylinders):
  - Multi-section drafted aluminum housings with triangular structural web ribs
  - Visible split-case mating flanges studded with hex bolt heads
  - Chamfered/beveled mechanical edges (0.8–2.5 mm chamfers) with clean smooth shading + sharp splits (~35°) — zero faceted flat shading, zero zero-area/degenerate triangles
  - Distinct orange corrugated HV cables with black Amphenol-style Strain Relief & Locking Collars + molded cable P-clips
  - Black rubber anti-vibration bushing inserts in mounting brackets
  - Clean water-tight manifold or neatly capped flanges (no open holes/backfaces visible from underneath or above).

5. MATERIALS & UV CHANNELS:
- Assign one clean non-overlapping UV map named `UVChannel_1` (TEXCOORD set 0) to every mesh.
- Prefer BeamNG ETK800 EV PBR v1.5 material names so integration is automatic:
  - `etk800_ev_aluminum_cast`   (sand-cast raw aluminum gearbox & stator casing)
  - `etk800_ev_aluminum_dark`   (anodized dark slate inverter body & fins)
  - `etk800_ev_satin_chrome`    (machined CV flanges, M8/M10 bolts, shafts)
  - `etk800_ev_hv_orange`       (high-voltage 800V orange conduits & connector shrouds)
  - `etk800_ev_rubber_seal`     (matte black subframe mount bushings & O-ring boots)
  - `etk800_ev_matte_plastic`   (connector housings, HV terminal covers, cable clips)
  - `etk800_ev_blue_accent`     (ETK eDRIVE anodized blue trim band for 100/200 kW tiers)
  - `etk800_ev_perf_red`        (ETK Performance anodized red trim ring for 250/500 kW tiers)
  - `etk800_ev_hv_label`        (high-voltage caution sticker plate UV-mapped [0..1])
- If you also supply bespoke baked 1024x1024 textures (`_b.color.png`, `_n.normal.png`, `_r.data.png`), bundle them in a `textures/` folder alongside the model.

6. DELIVERABLE FORMAT FOR BEAMNG.DRIVE IMPORT:
- Primary deliverable: `.dae` (COLLADA 1.4.1, `http://www.collada.org/2005/11/COLLADASchema`, meters, `Z_UP`, triangulated meshes, baked normals, `TEXCOORD` set `0` bound to `UVChannel_1`, UTF-8 without BOM) containing ONLY the 6 new mesh objects (hide or exclude the reference bay objects upon final export), PLUS `.blend` source file for verification.
```
