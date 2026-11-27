# ETK 800-Series EV Mod (`etk800_ev`) — v1.0.0 Publishable Release Plan

- **Mod ID:** `etk800_ev` (`ETK 800-Series EV`)
- **Author:** `Lev00` (JBeam `"authors"` and BeamNG Official Repository credits)
- **Target Release:** `v1.0.0` — **BeamNG Official Mod Repository** (strict lore-friendly naming, clean `.zip` containing only `lua/` + `vehicles/`, full `info_*.json` metadata, zero vanilla overwrites, zero personal configs per `P15`)
- **Base Game:** `BeamNG.drive 0.40.6.0.312033`
- **Current Baseline:** `64` files in `src/`, `115` JBeam parts, `21.15 MB` unpacked (`1` pending uninstalled diff in `src/lua/vehicle/controller/etk800EvActiveAero.lua`)
- **Scope Status:** **Locked for Execution** (no `src/` or `scripts/` edits performed during planning)

---

## 1. Pre-Release Audit Findings

| Area | Current Issue Found During Audit | v1.0.0 Target Resolution |
|---|---|---|
| **Pending Code** | `src/lua/vehicle/controller/etk800EvActiveAero.lua` has an uninstalled corner-oscillation fix (`DIFF` vs installed mod). | Fold into v1.0.0 active aero polish and deploy via `scripts/install_mod.ps1 -Apply`. |
| **Debug Sliders** | 3 temporary `[TEST]` sliders (`$aeroScaleFront`, `$aeroScaleRearWing`, `$aeroScaleDiffuser`) remain in `etk800_ev_active_aero_F.jbeam` & `etk800_ev_active_aero_R.jbeam`. | Remove all `[TEST]` sliders and lock calibrated aerodynamic `ClA`/`CdA` values in `etk800EvActiveAero.lua`. |
| **Repo Trademarks** | Real-world brand terms (`CATL`, `Panamera`, `FIA`, `GT3`) appear across JBeams, Lua, and `info_*.json`. | Replace with lore-friendly ETK terminology everywhere and enforce via `validate_mod.mjs`. |
| **Docs / Filename Drift** | Legacy docs list `200/450 kW` motors while JBeam uses `100/250 kW`; `848xe_quad_800.pc` is actually `400 kW`. | Rename `848xe_quad_800` → `848xe_quad_400`; sync `docs/*` and `KURULACAKLAR.md` to actual v1.0.0 specs. |
| **3D Clipping (Measured)** | World-space Blender `BVHTree` audit detected:<br>• `etk800_ev_battery_{40,65,85,105}_mesh`: `95–307` tris vs `etk800_body*`, `65–307` tris vs `etk800_intcarpet*`, `74–150` tris vs `etk800_seat_FL/FR*`<br>• E-axle ↔ motor self-clipping: `74–512` tris across all 8 single/dual front & rear pairs (`eaxle_R_dual × motor_R_dual_500 = 512`, `eaxle_R_dual × motor_R_dual_200 = 306`, `eaxle_R_single × motor_R_250 = 235`, `eaxle_R_single × motor_R_100 = 199`, `eaxle_F_dual × motor_F_dual_{200,500} = 144`, `eaxle_F_single × motor_F_{100,250} = 74/78`)<br>• `etk800_ev_front_inverter_mesh`: `21` tris vs `etk800_body*` firewall<br>• `etk800_ev_frunk_tub_mesh`: `26` tris vs `etk800_body*` front apron, `7` tris vs `etk_radtube_*`<br>• `etk800_ev_track_sduct_mesh`: `421` tris vs `etk800_radiator`, `16` tris vs `etk800_body_sedan` | Contour battery lids below floor/footwells & use tunnel arch; cleanly mate e-axle/motor flanges; shift inverter `-22 mm` Y; trim frunk rim & corners; shorten Track S-Duct snout `+35 mm` behind radiator & trim cowl `-8 mm`; add automated `0`-overlap BVHTree gate. |
| **Showroom Thumbnails** | Park Kneel triggers immediately on spawn in `P`, slamming street configs into wheel arches; inconsistent front plates; bright white specular glare on Kurzschluss front carbon splitter. | Fix Park Kneel delay/conditions, standardize plates, fix Kurzschluss splitter glare, and re-shoot all 10 official `800×448` thumbnails. |

---

## 2. Locked Technical Specifications (Workstreams 1–8)

### Workstream 1 — Lore-Friendly Branding, Author Update, Slider Cleanup & Docs Sync
- **Author Metadata:** Update `"authors"` from `"ETK800 EV Project"` to **`"Lev00"`** across all 19 JBeam files and release metadata.
- **Lore-Friendly Renames (Official Repo Compliance):**

| Current Term | v1.0.0 Lore-Friendly Replacement | Primary Files |
|---|---|---|
| `Experimental CATL` / `_catl` / `"catl"` | **`ETK Solid-State`** / `_solidstate` / `"solidstate"` | `etk800_ev_batteries.jbeam`, `etk800EvThermals.lua`, `.pc`, `info_*.json` |
| `Panamera 3-Stage Flush Wing` | **`ETK 3-Stage Flush Active Wing`** | `etk800_ev_active_aero_R.jbeam` |
| `FIA Light` / `etk800_ev_fia_light` | **`Race Rain Light`** / `etk800_ev_rain_light` | `etk800_ev_track_aero.jbeam`, `etk800_ev_parts.materials.json`, `scripts/build_track_aero_dae.py`, `info_kurzschluss_500.json` |
| `GT3` / `GT3-E` / `etk800_ev_wing_R_track_gt3` | **`Track Cup`** / **`GT-E`** / `etk800_ev_wing_R_track_cup` | `etk800_ev_track_aero.jbeam`, `kurzschluss_500.pc`, `etk800EvDriveModes.lua`, `info_kurzschluss_500.json`, `scripts/validate_mod.mjs` |
| `848xe_quad_800` | **`848xe_quad_400`** | `.pc`, `.jpg`, `info_*.json`, `scripts/validate_mod.mjs` |

- **Remove Temporary `[TEST]` Sliders:** Strip `$aeroScaleFront`, `$aeroScaleRearWing`, and `$aeroScaleDiffuser` from `etk800_ev_active_aero_F.jbeam` and `etk800_ev_active_aero_R.jbeam`; remove temporary scale variables in `etk800EvActiveAero.lua` and lock final balanced `ClA`/`CdA` values.
- **Documentation Sync:** Update `docs/SCOPE_LOCK.md`, `docs/DECISIONS.md`, `docs/ROADMAP.md`, `docs/PROJECT_STATE.md`, and `KURULACAKLAR.md` to match the `100/250 kW` motor family, `Kurzschluss 500`, and the v1.0.0 specification.

---

### Workstream 2 — Dual ESP / DSE Architecture (`etk800_ev_DSE` vs `etk800_ev_DSE_track`)
Files: `etk800_ev_dse.jbeam`, `etk800EvDriveModes.lua`, `etk800EvTractionTV.lua`, `etk800EvActiveAero.lua`, `etk800_ev_gauges.js`.

#### ESP #1 — Street EV DSE (`etk800_ev_DSE`, for normal road cars)
Clean **6-mode** `Ctrl+Q` cycle (`Wet/Snow`, `Drift`, and `Race-1..4` removed; `Gravel` natively included in the cycle, and legacy `etk800_ev_dse_xc_pack` / `etk800_ev_dse_xc_gravel` sub-slot/part removed from `etk800_ev_dse.jbeam`):

| Order | Key | Display Name | Power Cap | Speed Cap | Front Decouple | ESP / TCS / TV Character | Active Aero Policy | Launch |
|---:|---|---|---:|---:|---|---|---|---|
| 1 | `eco` | **Eco** | `40%` | `110 km/h` | Auto RWD | High stability, early TCS (`0.06` slip) | Stowed (`0`) at all speeds | No |
| 2 | `comfort` *(default)* | **Comfort** | `75%` | `110 km/h` | AWD | Balanced street ESP/TCS (`0.10` slip) | Stowed (`0`) at all speeds | No |
| 3 | `sport` | **Sport** | `90%` | Unlimited | AWD | Sporty slip (`0.15`), lively TV | Progressive Stage 1→3 + Airbrake | **Yes** |
| 4 | `race` | **Race** | `100%` | Unlimited | AWD | Balanced performance ESP/TV | Dynamic Stage 1→3 + Airbrake | **Yes** |
| 5 | `gravel` | **Gravel** | `60%` | `110 km/h` | AWD | Loose-surface TCS (`0.28`), relaxed yaw | Gentle low-angle stability only | No |
| 6 | `off` | **Off** | `100%` | Unlimited | AWD *(manual Front Decoupler available)* | **ESC & TCS completely OFF** (pure mechanical; manual Front Decoupler enables AWD→RWD drifting) | Dynamic by speed/braking (stowed at `0 km/h`) | **Yes** |

#### ESP #2 — Track / Race EV DSE (`etk800_ev_DSE_track`, for race/track cars & swappable onto any EV build)
Dedicated **4-mode** `Ctrl+Q` cycle (**3 Race modes + Off**, starting in `track_balanced`), `100%` power, **NO speed limit**, plus `80 km/h` Pit Speed Limiter toggle:

| Order | Key | Display Name | Power Cap | Speed Cap | ESP / TCS / TV Character | Active / Track Aero Policy | Launch |
|---:|---|---|---:|---:|---|---|---|
| 1 | `track_balanced` *(default)* | **Race: Balanced** | `100%` | Unlimited | All-round GT-E circuit pace ESP/TV | Balanced aero (high-speed straight DRS `>180 km/h` + Airbrake) | **Yes** |
| 2 | `track_corner` | **Race: Corner** | `100%` | Unlimited | Max apex turn-in & technical cornering ESP/TV, agile yaw trim | High-downforce cornering AoA (DRS closed) | **Yes** |
| 3 | `track_straight` | **Race: Straight** | `100%` | Unlimited | High-speed straight stability ESP/TV (yaw-damped tracking, low scrub) | Aggressive low-drag straight DRS (`>125 km/h`) + instant Airbrake | **Yes** |
| 4 | `track_off` | **Off** | `100%` | Unlimited | **ESC & TCS completely OFF** (pure mechanical) | Dynamic speed/brake aero (stowed at `0 km/h`) | **Yes** |

- **Optional Class Power Limiter Sub-Slot:** Move the `500 kW` class limiter on `etk800_ev_DSE_track` into a selectable sub-slot (`etk800_ev_dse_power_limiter`). `kurzschluss_500.pc` equips `etk800_ev_power_limit_500kw`; leaving the slot empty gives unrestricted full power on any race build using Track DSE. Update `etk800_ev_gauges.js` so `"LIMIT <maxKw> kW"` is shown **only when `evPowerLimitKw > 0`** (otherwise display `"POWER FLOW"` / `"TRACK PWR"` so uncapped Track DSE builds are never mislabeled).

---

### Workstream 3 — Street Air Suspension Overhaul
Files: `etk800EvAirSuspension.lua`, `etk800_ev_airsuspension.jbeam`, `etk800_ev_track_suspension.jbeam`, `input_actions_etk800_ev.json`, `etk800_ev_gauges.js`.

1. **3 Distinct Street Presets** (`Normal` and `Off-Road` removed):
   - **`Auto`** *(default)*: Follows active drive mode height, restores highway auto-lowering (`SUS-03`: `>85 km/h` in `Eco`/`Comfort`, `>120 km/h` in `Sport`/`Race`), and applies Sport/Race anti-squat/anti-dive (`SUS-11`).
   - **`Low`**: Fixed **`-25 mm`** clean override. Does **not** stack `+modeMm` and does **not** silently reset to `Auto` on drive-mode change.
   - **`High`**: Fixed **`+40 mm`** (standard/wide) or **`+55 mm`** (XC) clean override. Auto-drops safely to `Auto` above `80 km/h` (`22.2 m/s`) with HUD notice. Clean override (no stacking, no silent reset).
2. **Differentiated Drive-Mode Suspension Profiles (when preset = `Auto`):**

| Mode | Target Height | Highway Drop | Spring Mult | Damper / Swaybar | Anti-Squat / Anti-Dive (`SUS-11`) |
|---|---:|---:|---:|---|---|
| **Comfort** | `+8 mm` | `-8 mm` (to `0`, `>85 km/h`) | `0.62x` (plush) | `soft` / `soft` | Off |
| **Eco** | `-8 mm` | `-12 mm` (to `-20`, `>85 km/h`) | `0.90x` | `regular` / `regular` | Off |
| **Sport** | `-15 mm` | `-8 mm` (to `-23`, `>120 km/h`) | `1.30x` (crisp) | `regular` / `hard` | Moderate (`0.55` gain) |
| **Race** | `-24 mm` | `-4 mm` (to `-28`, `>120 km/h`) | `1.90x` (firm) | `hard` / `hard` | Full (`1.00` gain) |
| **Gravel** | `+32 mm` (`+45` XC) | None | `0.74x` | `soft` slow / high fast-bump | Off |
| **Off** | `-18 mm` | None | `1.50x` | `hard` / `hard` | Off |
| *Track DSE Fallbacks (if paired w/ Street Air)* | `track_balanced`: `-24 mm` (`1.88x`), `track_corner`: `-24 mm` (`1.95x`), `track_straight`: `-26 mm` (`1.80x`), `track_off`: `-18 mm` (`1.50x`) | `-4 mm` (Race modes, `>120 km/h`) | As listed | `race_stiff`/`hard` | Full (Race modes) |

3. **Park Kneel Fix (`SUS-05`):**
   - Triggers **only** when `absSpeed < 0.35 m/s` AND (`gear == "P"` OR `parkingBrake > 0.35`) **sustained for `>= 1.5 s`**, AND only after the vehicle has been driven or shifted since spawn (never on initial spawn or showroom load).
   - **Never triggers on footbrake or One-Pedal Auto-Hold** (no traffic-light kneeling).
   - Gentle **`-22 mm`** kneel target (prevents wheel-arch slamming).
4. **Manual Nose Lift (`SUS-04`):**
   - **OFF by default** (no automatic `+50 mm` jump below `20 km/h`).
   - Controlled via QuickAccess toggle + restored `etk800_ev_nose_lift_toggle` keybind: lifts front **`+45 mm`** below `40 km/h` and auto-retracts above `45 km/h`.
5. **Tire Fitment Ride-Height Offset (Tuning Menu):**
   - **Control Location:** Tuning menu only (saved per `.pc` config; shifts the suspension baseline cleanly without changing live modes/presets or spring/damper stiffness).
   - **Street Air Sliders (`etk800_ev_airsuspension.jbeam`):**
     - Separate Front & Rear sliders: `$airHeightOffset_F` (`Front Tire Height Offset`, `Suspension -> Front`) on `etk800_ev_air_strut_F`, `_xc`, `_wide` and `$airHeightOffset_R` (`Rear Tire Height Offset`, `Suspension -> Rear`) on `etk800_ev_air_spring_R`, `_xc`, `_wide`.
     - Range & resolution: **`-25 mm` to `+35 mm` (`-0.025` to `+0.035 m`), `1 mm` steps (`stepDis: 0.001`), default `0 mm`**.
     - Verified against BeamNG `common.zip` tire radii: `17x9` race (`245/35R17` = `305 mm`, `-20 mm` vs stock `18x9` `325 mm`) through `19x12` race (`345/35R19` = `350 mm`, `+25 mm` vs `18x9` / `+20 mm` vs `19x10` `330 mm`) with `10 mm` extra fender-clearance margin.
     - Applied to `precompressionRange`: front `"$=<base> + $airHeightOffset_F"`, rear `"$=<base> + ($airHeightOffset_R * 0.92)"` (matching rear spring motion ratio `0.92`).
   - **Physics & Travel-Stop Safeguards:**
     - Fix `staticCompM` in `etk800EvAirSuspension.lua` (`discoverBeams()`) to compute static sag physically from corner mass & `baseSpring` instead of `(baseRatio - 1) * refLen`, ensuring `Comfort` (`0.62x`) ↔ `Race` (`1.90x`) spring-stiffness height compensation stays exact at any offset.
     - Shift/adjust progressive & hard bumpstop/droop-stop bounds proportionally (clamped safely within CV/control-arm geometry) so `+35 mm` does not prematurely hit droop stops in `High` and `-25 mm` does not ride on bumpstops in `Comfort`/`Low`. Because rear bumpstop/droop-stop beams live in `etk800_ev_air_shock_R*` (separate from `$airHeightOffset_R` on `etk800_ev_air_spring_R*`), rear shock expressions **must use a `nil` guard** (`$airHeightOffset_R == nil and 0 or $airHeightOffset_R`) so mixing EV shocks with stock springs never throws a JBeam error.
     - Keep dashboard height readouts (`evAirHeightFrontMm` / `evAirHeightRearMm`) relative to the fitted tire baseline (`0 mm` = normal height for fitted tires; `-25 mm` = `Low`, `+40/+55 mm` = `High`).
6. **Track Air (`Kurzschluss 500` — `etk800_ev_track_suspension.jbeam`):**
   - Preserved unchanged in presets/platform (`TRACK`, `AERO DROP`, `KERB`, `PIT JACK`, `ACTIVE TRACK PLATFORM` vs `PURE PNEUMATIC`, Blade ARBs 1–5).
   - Keep existing `$springheight_F` and `$springheight_R` (no duplicate height sliders); expand range from `-45..+30 mm` (`2 mm` steps) to **`-45..+35 mm` in `1 mm` steps (`stepDis: 0.001`)** for clean `19x12` slick fitment.

---

### Workstream 4 — Deceleration-Calibrated Regenerative & Motor Braking
Files: `etk800EvRegenBrake.lua`, `etk800_ev_motors.jbeam`.

- **Physics-Based Target Deceleration Controller:**
  - At `init`/`reset`, measure vehicle mass $m$ (kg), average driven wheel radius $r_w$ (m), and total available wheel regen torque $T_{\text{avail}} = \sum (\text{maxRegenTorque}_i \times \text{gearRatio}_i)$ across active non-decoupled motors.
  - Compute $T_{\text{req}} = m \cdot a_{\text{target}} \cdot r_w$ and $\text{regenCoef} = \text{clamp}(T_{\text{req}} / \max(T_{\text{avail}}, 1),\, 0,\, 1)$, delivering uniform feel from `1×100 kW` up to `4×250 kW`:

| Index | Mode | Target Decel (`g`) | Target Decel (`m/s²`) | Behavior |
|---:|---|---:|---:|---|
| 0 | **Off (Coast)** | `0.00 g` | `0.00` | Free-rolling coast (zero regen command) |
| 1 | **Auto Adaptive** | `0.04–0.16 g` | `0.39–1.57` | Scales smoothly with speed, downhill grade & steering |
| 2 | **Level 1 (Light)** | `0.06 g` | `0.59` | Subtle ICE engine-braking feel |
| 3 | **Level 2 (Medium)** *(default)* | `0.11 g` | `1.08` | Daily EV regen (just under brake-light threshold) |
| 4 | **Level 3 (Strong)** | `0.17 g` | `1.67` | Strong urban deceleration (triggers `REG-08` brake lights) |
| 5 | **Level 4 (Max)** | `0.22 g` | `2.16` | Heavy motor braking (fades smoothly near `0 km/h`) |
| 6 | **One-Pedal + AutoHold** | `0.25 g` | `2.45` | Full stop + smooth hydraulic Auto-Hold at `0 km/h` |

- **RWD Traction Guard & Blended Braking:**
  - On RWD-only setups, smoothly cap coast regen at `0.18 g` with proportional slip reduction above `4%` rear slip (no abrupt on/off chatter).
  - Fix Race-mode brake-pedal blending so hydraulic demand subtracts active regen deceleration (zero double-braking) and allow RWD brake regen smoothly across all speeds while rear slip `< 4%`.

---

### Workstream 5 — Active Rear Wing Movements, Anti-Oscillation & Closed Panel Gaps
Files: `etk800EvActiveAero.lua`, `scripts/build_active_rear_aero_hq.py`, `scripts/assemble_active_aero_dae.py`, `etk800_ev_active_aero_F.jbeam`, `etk800_ev_active_aero_R.jbeam`.

1. **Closed Flush Panel Gaps (3D Geometry):**
   - Tighten trunk pocket cutout vs stowed wing blade edges to a uniform `1.2 mm` hairline perimeter seam.
   - Match `WingC`/`WingL`/`WingR` stowed top surface `Z` and tangent normals to `etk800_ev_trunk_aero_mesh` (`0.000 mm` step seam).
   - Add a recessed dark rubber perimeter weatherstrip lip `2 mm` beneath the seam so no hollow cavity gap is visible at grazing angles.
2. **Mechanical Choreography & Proportions:**
   - Replace `185 mm` boxy endplates with sleek **`145 mm`** swept-leading-edge endplates that fold completely flat inside the bay with zero overhang.
   - Smooth hydraulic actuation slew rates (`arm: 95°/s`, `spread: 1.6/s`, `finFold: 180°/s`, `pitch: 32–55°/s` normal / `180°/s` airbrake) and strict non-overlapping deploy/retract sequencing.
3. **Calm Deployment & Anti-Oscillation:**
   - Install the pending asymmetric low-pass telemetry filter (`latGFilt`/`steerFilt`/`betaFilt`/`yawFilt`), `0.40 s` peak-hold, `0.5°` deadband, and DRS hysteresis/lock timers.
   - Stow cleanly at `0 km/h` in all modes (including `Off`; no parked-open deployment unless manually overridden).
   - Calmer stage speed thresholds:
     - `Eco` & `Comfort`: Stowed (`0`) at all speeds (consistent with `110 km/h` cap).
     - `Off`: Stage 1 `115/90 km/h`, Stage 2 `160/125 km/h`, Stage 3 `200/165 km/h`.
     - `Sport`: Stage 1 `100/75 km/h`, Stage 2 `140/105 km/h`, Stage 3 `175/140 km/h`.
     - `Race` / `track_balanced`: Stage 1 `85/65 km/h`, Stage 2 `120/90 km/h`, Stage 3 `150/115 km/h`.
     - `track_corner`: Stage 1 `80/60 km/h`, Stage 2 `110/85 km/h`, Stage 3 `135/105 km/h` (plus high-load cornering `>= 90 km/h` & `latG >= 3.2 m/s²`).
     - `track_straight`: Low-drag straight DRS `> 125 km/h` + instant `46°` Airbrake on braking `> 75 km/h` & `brake > 0.25`.
   - Lock calibrated `ClA`/`CdA` coefficients (`rear:front` CoP ratio `1.20–1.25`) with `[TEST]` sliders removed.

---

### Workstream 6 — Full-Body 3D Clipping Elimination & Kurzschluss 500 Visual Polish
Files: `scripts/build_ev_3d_assets.py`, `scripts/build_rear_eaxle_hq.py`, `scripts/assemble_drivetrain_dae.py`, `scripts/build_track_aero_dae.py`, `etk800_ev_parts.materials.json`.

1. **Zero-Clip 3D Geometry Fixes (Targeting All Measured BVHTree Overlaps):**
   - **Batteries (`40/65/85/105 kWh`):** Sample `etk800_body_sedan` & `etk800_body` underside BVHTree across `(X, Y)` and contour upper battery lids `>= 6 mm` below floor pan, carpet, and seat rails (utilizing the central tunnel arch for spine cells to preserve `250 Wh/L` volume).
   - **E-Axle ↔ Motor Flanges:** Offset motor mounting faces / recess differential bosses across all 8 front/rear single/dual pairings so flanges mate flush with `0` penetrating triangles and `>= 5 mm` clearance from axle tunnel, subframe, swaybars, and halfshafts.
   - **Front Inverter PDU:** Shift `-22 mm` forward in `Y` to clear firewall & steering column.
   - **Frunk Tub:** Trim top rim `-14 mm` and chamfer front corners to clear front apron and radtubes.
   - **Track S-Duct Front Bay:** Shorten duct inlet snout `+35 mm` rearward behind `etk800_radiator` and trim upper cowl flange `-8 mm`.
   - **Automated Zero-Clip Gate:** Embed world-space BVHTree verification (`0` overlapping triangles across vanilla body/carpet/seats/subframes/swaybars/radiator and EV self-pairs) into `assemble_drivetrain_dae.py` & `build_track_aero_dae.py`, outputting a JSON verification artifact checked by `validate_mod.mjs`.
2. **Kurzschluss 500 Visual Polish:**
   - **Livery:** Keep existing `etk800_skin_race` livery unchanged for `v1.0.0` (custom EV livery deferred to a future update).
   - **Front Carbon Splitter Glare Fix:** Fix UV orientation/normal winding on `etk800_ev_track_splitter_mesh` and calibrate `etk800_ev_carbon` roughness/clearcoat so flat horizontal carbon reads as dark woven satin-gloss carbon rather than blown-out white under overhead lighting.

---

### Workstream 7 — Curated 10-Config Catalog, Repo Metadata & Official Thumbnails
- Every config ships with full Official Repo `info_*.json` metadata (`Brand`, `Country`, `Years`, `Population`, `Config Type`, `Value`, measured `Weight`, `Power`, `Torque`, `Drivetrain`, `Transmission`, `Fuel Type`, `Induction Type`, `Propulsion`, `Description`), consistent license plate policy, and freshly captured `800×448` `showroom_v2_lighting_simple` thumbnails at proper factory ride height (`Park Kneel` inactive on spawn).
- **DSE Assignment:** `kurzschluss_500` equips `etk800_ev_DSE_track` + `etk800_ev_power_limit_500kw`; all 9 road/drift/police configs equip `etk800_ev_DSE` (with `etk800_ev_DSE_track` freely swappable in Parts Selector on any build).

| # | Config ID (`.pc`) | Status | Body | DSE | Powertrain | Battery | Suspension / Aero / Role |
|---:|---|---|---|---|---|---|---|
| 1 | `840e_sedan_RWD` | Polish | Sedan | Street | RWD `1×100 kW` (`136 PS`) | `65 kWh` Li-Ion | Street Air, Blue brakes, Frunk — Daily base EV |
| 2 | `850e_wagon_RWD` | Polish | Wagon | Street | RWD `1×250 kW` (`340 PS`) | `85 kWh` Li-Ion | Street Air, Blue brakes, Frunk — Long-range Touring |
| 3 | `840xe_sedan_AWD` | Polish | Sedan | Street | Dual AWD `100F+100R` (`200 kW` / `272 PS`) | `85 kWh` Li-Ion | Street Air, Yellow brakes, Adaptive swaybars — All-season Sedan |
| 4 | `850xe_wagon_AWD` | **NEW** | Wagon | Street | Dual AWD `100F+100R` (`200 kW` / `272 PS`) | `85 kWh` Li-Ion | Street Air (auto rear leveling), Tow hitch + `_cut` diffuser — Cargo-ready Touring |
| 5 | `850xce_cross` | **NEW** | Wagon XC | Street | Dual AWD `100F+100R` (`200 kW` / `272 PS`) | `85 kWh` Li-Ion | XC Air (`+55 mm` High), XC cladding & tires, Gravel-ready |
| 6 | `848xe_quad_400` | Rename+Polish | Sedan | Street | Quad AWD `4×100 kW` (`400 kW` / `544 PS`) | `85 kWh` Solid-State | Street Air, Active Aero, Yellow brakes, TV + Point Turn — Sport Quad |
| 7 | `rennspecht_8eR_quad` | Polish | Widebody Sedan | Street | Quad AWD `4×250 kW` (`1,000 kW` / `1,360 PS`) | `105 kWh` Solid-State | Wide Air, Active Aero, Red CCM brakes, TV + Point Turn — Flagship |
| 8 | `858e_drift_EV` | **NEW** | Widebody Wagon | Street | RWD Dual `2×250 kW` (`500 kW` / `680 PS`) | `65 kWh` Solid-State | Wide Air (`etk800_suspension_F/R_wide`), `etk800_steering_wide_drift`, Rear Dual TV |
| 9 | `854e_police_eu` | **NEW** | Wagon | Street | Dual AWD `250F+250R` (`500 kW` / `680 PS`) | `105 kWh` Solid-State | EU Police livery + lightbar (`350 W` aux load), HD brakes & cooling |
| 10 | `kurzschluss_500` | Polish | Widebody Track | Track (`500 kW` cap) | Track Quad `2×100F+2×150R` (`500 kW` / `680 PS`) | `55 kWh` Track Silicon | Track Air + Blade ARBs, Track Cup Swan-Neck DRS wing, S-Duct, 400/380 CCM-R |

---

### Workstream 8 — QA Acceptance Suite, Versioned `CHANGELOG.md` & `.zip` Packaging
1. **Validator Upgrade (`scripts/validate_mod.mjs`):**
   - Fail if any `[TEST]` slider or `aeroScale` tuning var exists in `src/`.
   - Fail if any real-world trademark (`CATL`, `Panamera`, `FIA`, `GT3`, `Porsche`, `BMW`, `Tesla`) appears in `src/`.
   - Enforce `"authors": "Lev00"` across all JBeams.
   - Enforce 10 official `.pc` ↔ `info_*.json` ↔ `800×448` `.jpg` 1:1 parity + zero personal configs (`P15`).
   - Enforce updated 6-mode Street DSE, 4-mode Track DSE, and 3-preset Street Air Suspension contracts.
   - Verify Blender BVHTree collision report JSON shows `0` overlaps across all meshes.
2. **In-Game Acceptance Checks (Percheron Lessons #1–#8):**
   - `QA-05`: Stationary `P`/`N` zero residual torque & zero chassis vibration.
   - `QA-06`: Straight-line WOT launch (`|steer| <= 0.035`) tracks dead straight with zero TV pull.
   - `QA-07`: Ramp landing / hard kerb compression without suspension beam breakage or battery ground strike.
   - `QA-08`: `Ctrl+R` preserves drive mode & suspension preset while fresh spawn starts cleanly at `Comfort` / `Auto` (not kneeled).
   - `QA-09`: Manual vanilla ETK-800 → EV conversion from Parts Selector works cleanly.
   - Visual verification via `read_file` of closed/deployed active rear wing, underbody/e-axle clearance, Kurzschluss splitter, and all 10 thumbnails.
3. **Official Repo `.zip` Packager & Versioned Changelog:**
   - Create `scripts/package_release_zip.ps1` producing `dist/etk800_ev_v1.0.0.zip` (`lua/` + `vehicles/` only — zero `.blend`, zero `personal/`, zero backups, zero BOM) + SHA-256 checksum.
   - Create `docs/RELEASE_NOTES_v1.0.0.md` for the BeamNG Official Repository overview page.
   - Maintain `CHANGELOG.md` (Keep-a-Changelog + SemVer) for `v1.0.0` and all future updates (`v1.0.1`, `v1.1.0`, `v2.0.0`, etc.) prior to every release build.

---

## 3. Ordered Execution Roadmap & Verification Gates

> **Incremental Validator Rule (`QA-03`):** `scripts/validate_mod.mjs` contract assertions are updated **alongside each step (Steps 1–4)** rather than deferred until Step 5, ensuring `node scripts/validate_mod.mjs` passes after every single step.

1. **Step 1 — Branding, Author, Sliders, Docs Sync & Validator Update:** Update `"authors": "Lev00"`, apply lore-friendly renames (`CATL` → `ETK Solid-State`, `Panamera` → `ETK 3-Stage Flush`, `FIA` → `Race Rain Light`, `GT3` / `etk800_ev_wing_R_track_gt3` → `Track Cup` / `etk800_ev_wing_R_track_cup`), remove `[TEST]` sliders, rename `848xe_quad_800` → `848xe_quad_400`, sync `docs/*` and `KURULACAKLAR.md`, and update `validate_mod.mjs` Step 1 contracts.
2. **Step 2 — Lua, Suspension, DSE & Validator Update:** Update `etk800_ev_dse.jbeam` (remove `etk800_ev_dse_xc_pack`/`xc_gravel`, add `etk800_ev_dse_power_limiter`), `etk800_ev_airsuspension.jbeam` (Front/Rear Tire Height Offset sliders & `nil`-guarded travel-stop margins), `etk800_ev_track_suspension.jbeam` (`-45..+35 mm`, `1 mm` steps), `etk800EvDriveModes.lua`, `etk800EvTractionTV.lua`, `etk800EvAirSuspension.lua` (including mass-based `staticCompM` fix), `etk800EvRegenBrake.lua`, `etk800EvActiveAero.lua`, `etk800EvThermals.lua`, `etk800_ev_gauges.js` (`LIMIT` only when `evPowerLimitKw > 0`), `input_actions_etk800_ev.json`, and `validate_mod.mjs` Step 2 contracts.
3. **Step 3 — 3D Geometry & Material Polish (Blender):** Fix all BVHTree clipping (batteries, e-axle/motor pairs, inverter, frunk, Track S-Duct), close rear wing panel gaps & refine `145 mm` endplates, fix Kurzschluss splitter glare; run BVHTree zero-clip gate (`0` overlaps) and `validate_mod.mjs`.
4. **Step 4 — Curated 10-Config Catalog & Validator Update:** Create the 4 new configs (`850xe_wagon_AWD`, `850xce_cross`, `858e_drift_EV` Widebody Wagon, `854e_police_eu`), polish all 6 existing configs, populate complete Official Repo `info_*.json` metadata, and update `validate_mod.mjs` 10-config parity checks.
5. **Step 5 — Final Validator, Install & Visuals:** Run full-suite `node scripts/validate_mod.mjs`, deploy via `scripts/install_mod.ps1 -Apply` (with BeamNG closed), re-shoot all 10 `800×448` showroom thumbnails + in-game verification shots, and visually inspect every image.
6. **Step 6 — In-Game QA, Changelog & Release `.zip`:** Run `QA-05..09` acceptance checks, finalize `CHANGELOG.md` (`[1.0.0]`) and `docs/RELEASE_NOTES_v1.0.0.md`, and build + verify `dist/etk800_ev_v1.0.0.zip`.

---

## 4. Future Roadmap (Post-v1.0)
- **Custom Kurzschluss 500 EV Livery:** Replace `etk800_skin_race` with a dedicated high-res lore-friendly EV motorsport skin in a `v1.1.0` update.
- **v2 Expansion Pool (`ROADMAP.md` Aşama 20):** `SUS-09` (4WS), `BRK-07` (EPB), `REG-07` (Creep), `EAX-07` (e-Shift), `UI-04/05/08` (UI App/warnings/ambient), `SND-03`, `EXT-04..07/11`, `PWR-07` (hub motor), and `850e_drag_ludicrous`.
