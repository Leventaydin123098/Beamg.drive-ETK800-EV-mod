# Changelog

All notable changes to the **ETK 800-Series EV (`etk800_ev`)** mod by **Lev00** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Every release build (`v1.0.0`, `v1.0.1`, `v1.1.0`, `v2.0.0`, etc.) must update this file prior to `.zip` packaging.

---

## [Unreleased]

### Added
- **Active Rear Wing Mechanical Redesign & 4-Bar Coupler Head (`build_active_rear_aero_hq.py`, `assemble_active_aero_dae.py`, `etk800_ev_active_aero_R.jbeam`, `etk800EvActiveAero.lua`):** Replaced the disconnected/clipping rear wing linkage with a rigid non-pitching 4-bar coupler head (`evAeroWingHead`), moved `REAR_WING_PIVOT` to the coincident front 4-bar upper trunnion `(0.0, 1.96754, 0.97270)`, added curved pitch-arc sector guide brackets (`-46°..+8°`) engaging `evAeroWingHead` U-guides, terminated `arm_L/R` and `strut_L/R` strictly below `z_car`, and expanded the Blender `BVHTree` gate to 13 poses including `head`, `arm_L/R`, and `strut_L/R` (`overlaps=0`).
- **In-Place Airbrake (`etk800EvActiveAero.lua`, `scripts/verify_v111_wing_redesign.ps1`):** When the active rear wing is already deployed in `Stage 1`, `Stage 2`, or `Stage 3`, braking now pitches directly into airbrake (`46°`) in the current deployment stage without forcing a jump to `Stage 3`; verified in-game across all three stages (`Stage 1/2/3 -> Stage 4`) with 7 multi-angle screenshots.
- **50% Rear-Bias Front Motor Family (`etk800_ev_motors.jbeam`):** Added 5 rear-biased front electric motors (`etk800_ev_motor_F_50`, `etk800_ev_motor_F_125`, `etk800_ev_motor_F_dual_100`, `etk800_ev_motor_F_dual_250`, `etk800_ev_motor_F_dual_track100`) reusing existing front 3D meshes with `0.50×` torque curves (retaining legacy full-power front motors for compatibility).
- **Live EV Front Power Balance (`etk800EvDrive.lua`, `etk800EvDriveModes.lua`):** Added QuickAccess Radial Menu submenu (`100% Full`, `75% Sport`, `50% Rear-Bias`, `25% Drift-Bias`) with `Ctrl+R` persistence (`serialize`/`deserialize`), plus automatic cornering front-axle balance trim (`50–62%`) on `kurzschluss_500` (`trackOnly`) while preserving full `500 kW` straight-line acceleration.
- **Launch Control Active Aero (`etk800EvActiveAero.lua`):** Street Active Aero (`848xe_quad_400`, `rennspecht_8eR_quad`) now deploys immediately to Stage 3 full-width low-drag launch stance (`rPitchDeg = 7.0°`, diffuser `10°`, front upper flaps `2°`) when `evLaunchControl >= 1`; `kurzschluss_500` Track Cup Wing opens full `DRS (0°)` during launch staging/acceleration.
- **Full-Animation BVH Self-Collision Gate (`scripts/assemble_active_aero_dae.py`) & Automated v1.1.0 Telemetry Suite (`scripts/verify_v110_ingame.ps1`):** Added 11-pose Blender `BVHTree` verification (Stowed, Stage 1/2/3, Fin Unfold `225°..0°`, Airbrake `46°`, `0` overlaps) and automated 10-config spawn/control/height/regen/launch/cornering verification on `smallgrid`.

### Changed
- **Street AWD Catalog Rear-Bias Balance:** Switched 6 street AWD configs (`840xe_sedan_AWD`, `850xe_wagon_AWD`, `850xce_cross` → `204 PS / 318 Nm`; `848xe_quad_400` → `408 PS / 636 Nm`; `854e_police_eu` → `510 PS / 645 Nm`; `rennspecht_8eR_quad` → `1020 PS / 1290 Nm`) to the new 50% front motors for natural 33/67 rear-biased handling; kept `kurzschluss_500` at `500 kW` class limit.
- **Street Air Suspension Calibration (`etk800_ev_airsuspension.jbeam`, `etk800EvAirSuspension.lua`):** Fixed Street Air `discoverBeams()` `baseRatio` bug (`1.0` for Street Air so `precompressionRange` and `$airHeightOffset_F/R` take effect across spawns/resets while keeping `kurzschluss_500` Track Air untouched at `restBatteryWorldZ = 0.183 m`); replaced 50/50 weight assumption with true per-axle node-weight calculation (`computeAxleCornerForcesN`) and automatic self-leveling across sedan/wagon/battery weights; calibrated static `precompressionRange` against vanilla ETK 800 baselines (`844_150_A` `0.790 / 0.536 m`, `856xc_300_A` `0.814 / 0.541 m`, `rennspecht_8r_A` `0.774 / 0.512 m`) so standard EVs sit at `0.794 / 0.538–0.539 m` and `850xce_cross` sits at `0.825 / 0.553 m` (`+31 mm F / +15 mm R` over `850xe_wagon_AWD`); raised widebody bumpstop `shortBoundRange` (`0.068 / 0.096 m` F, `0.068 / 0.095 m` R); enforced safe `-15 mm` minimum height floor (`Low -15 mm`, `Park Kneel -12 mm`, `High +45/+55 mm`, `Comfort` spring mult `0.78×`, `Race 2.05×`); added Sport/Race street active aero-heave (`+22 mm`, `+0.35×` spring); removed legacy `$airHeightOffset_F/R` wagon patch offsets; updated all 10 official showroom thumbnails.
- **250 km/h High-Speed Cornering Optimization (`etk800EvActiveAero.lua`, `etk800_ev_swaybars.jbeam`, `etk800EvTractionTV.lua`, `etk800EvDriveModes.lua`):** Fixed `etk800EvActiveAero.lua` physics loop export (`M.updateFixedStep` 100 Hz → `M.update` 2000 Hz) so `obj:applyForceVector` delivers 100% of calculated aero downforce/drag every physics substep (previously only 5% duty cycle) and hardened `applyDistributedForce` against sparse node lists; calibrated Street & Track `ClA` (`47.3% F / 52.7% R` on `848xe_quad_400`, `47.4% F / 52.6% R` on `rennspecht_8eR_quad`, `47.1% F / 52.9% R` on `kurzschluss_500`) and physical 2000 Hz weathervane (`finAlignCoef 0.04–0.06` with `0.018` straight-line deadband, `vLatRear` yaw arm `1.15`); stiffened street rear adaptive ARBs (`1650`/`1850`), softened widebody front ARB (`4900`), updated camber/toe on `kurzschluss_500`, `rennspecht_8eR_quad`, and `848xe_quad_400` (with vanilla `tire_F/R_245_35_19_sport_plus`), and raised high-speed ESP/TV thresholds (`charSq 0.00075/0.0012`, `tvHighSpeedMin 0.32–0.54`, `tcsCornerTrimF 0.020`).

### Fixed
- **Street Air `precompressionRange` Cancellation Bug (`etk800EvAirSuspension.lua`):** `discoverBeams()` previously read `obj:getBeamLengthRefRatio(bm.cid)` (`bL / (bL + precompressionRange)`) as `baseRatio`, which cancelled out `precompressionRange` and `$airHeightOffset_F/R` on Street Air and left street configs sitting ~85–100 mm low on their bumpstops. Setting `baseRatio = 1.0` for Street Air (`not state.trackAirEnabled`) restored full static ride-height calibration and `Low`/`High` stroke while keeping `kurzschluss_500` Track Air height untouched.
- **Active Aero 5% Duty-Cycle Bug (`etk800EvActiveAero.lua`):** Exporting `M.updateFixedStep` (100 Hz) instead of `M.update` (2000 Hz) caused `obj:applyForceVector` to fire on only 1 of every 20 physics substeps (`5%` actual downforce). Moving force application to `M.update` restored 100% aerodynamic downforce, lifting steady-state high-speed cornering grip from `1.04–1.22 G` to `1.55 G` (`848xe_quad_400`, `47.3% F`), `1.71 G` (`rennspecht_8eR_quad`, `47.4% F`), and `2.23 G` (`kurzschluss_500`, `47.1% F`).
- **Motor Braking / Regeneration `-20 PS` Bug (`etk800EvRegenBrake.lua`):** Fixed inverted `getMotorWheelGearRatio` (`dev.cumulativeGearRatio` direct), removed `Race` mode `82%` speed and `75%` steering regen cutoffs, hardened `isAbsOrEscIntervening()` against Lua numeric `0` truthiness, raised RWD coast cap (`0.24 g`) and Race blended brake regen share (`0.60` AWD / `0.38` RWD), and recalibrated levels (`L4 Max 2.65 m/s²`, `One-Pedal 2.95 m/s²`). Verified `-104.1 PS` (`840e` Race L4 at 157 km/h), `-220.4 PS` (`850e` Race One-Pedal at 178 km/h), and `-174.5 PS` (`850xe` Race/Sport at 170–176 km/h).
- **848xe Active Rear Wing Self-Collision (`build_active_rear_aero_hq.py`, `assemble_active_aero_dae.py`, `etk800_ev_active_aero_R.jbeam`, `etk800EvActiveAero.lua`):** Lowered carriage rails below wing underside and pitched `evAeroWingCar` together with the wing; removed baked `-CENTER_STOW_DROP` from `wing_C` so all 3 wing sections rotate coplanar around `REAR_WING_PIVOT`; relocated endplate hinges outboard (`±0.5435, 2.05535, 0.984`) with `270° → 0°` outboard unfold sweep (`0` BVH overlaps across all 11 animation poses, `finHeightM = 0.145 m`, verified in live `225°/180°/90°/0°` unfold and `46°` airbrake close-up screenshots).

### Verification
- Blender 5.2 `assemble_active_aero_dae.py`: `ACTIVE_AERO_DAE_OK`, `objects=31`, `finHeightM=0.1450`, `totalOverlaps=0` across 11 animation poses.
- `node scripts/validate_mod.mjs`: `LOCAL VALIDATION PASSED` (`120` JBeam parts, `10` configs, `0` errors).
- `scripts/run_qa_acceptance.ps1`: `QA_ACCEPTANCE_PASSED: 5/5 gates (QA-05..QA-09), 0 mod errors in beamng.log` (`QA-07`: `kurzschluss_500` `restBatteryWorldZ = 0.183 m`, `minBatteryWorldZ = 0.081 m`, `2.17 G`; `rennspecht_8eR_quad` `restBatteryWorldZ = 0.208 m`, `minBatteryWorldZ = 0.069 m`, `2.13 G`; `0` broken beams).
- `scripts/verify_v110_ingame.ps1` (`smallgrid`): **ALL 4 TESTS PASSED** — Test A (10/10 configs + vanilla stock baselines `844_150_A` / `856xc_300_A` / `rennspecht_8r_A` + `Ctrl+R` front-balance persistence) PASSED; Test B (`149–178 km/h` Sport & Race regen `-104..-220 PS`, `1.45..2.30 m/s²`) PASSED; Test C (Launch Control `848xe` Stage 3 `7.0°` & `kurzschluss_500` DRS `0.0°`) PASSED; Test D (high-speed cornering `848xe` `1.55 G` / `47.3% F`, `rennspecht` `1.71 G` / `47.4% F`, `kurzschluss_500` `2.23 G` / `47.1% F`, `0` broken beams) PASSED.
- Visual proofs (`docs/validation/v110_visual_proofs/`, all `< 2 MB`): live `848xe_quad_400` rear-wing fin-unfold (`225°/180°/90°/0°`) + `46°` full airbrake close-up + `840e`/`850e`/`850xe`/`850xce` `Auto`/`Low`/`High` side profiles inspected and verified; all 10 official showroom thumbnails regenerated via `scripts/capture_config_thumbnails.ps1`.

---

## [1.0.0] - 2026-11-28

> First publishable BeamNG Official Mod Repository release (`76` deliverable files, `115` JBeam parts, `10` official configs, `0` Blender `BVHTree` overlaps, `QA-05..QA-09` in-game acceptance passed). Specification in [V1_RELEASE_PLAN.md](docs/V1_RELEASE_PLAN.md).

### Added
- **Dual ESP / DSE Architecture (`etk800_ev_dse.jbeam`, `etk800EvDriveModes.lua`, `etk800EvTractionTV.lua`):**
  - Street EV DSE (`etk800_ev_DSE`): 6-mode `Ctrl+Q` cycle (`Eco`, `Comfort`, `Sport`, `Race`, `Gravel`, `Off`) with native `Gravel` support.
  - Track / Race EV DSE (`etk800_ev_DSE_track`): Dedicated 4-mode `Ctrl+Q` cycle (`Race: Balanced` default, `Race: Corner`, `Race: Straight`, `Off`) with 100% power, unlimited speed, `80 km/h` Pit Speed Limiter, selectable `etk800_ev_dse_power_limiter` sub-slot (`500 kW` class cap on `kurzschluss_500`), and cockpit `LIMIT` indicator gated on `evPowerLimitKw > 0`.
- **4 New Curated Official Configs (10-Config v1.0.0 Catalog):** `850xe_wagon_AWD`, `850xce_cross`, `858e_drift_EV` (Widebody Wagon), and `854e_police_eu`, all with full Official Repo `info_*.json` metadata and `800×448` showroom thumbnails.
- **Manual Nose Lift Control (`SUS-04`):** QuickAccess toggle and `etk800_ev_nose_lift_toggle` keybind (`+45 mm` front lift `< 40 km/h`, auto-retract `> 45 km/h`, OFF by default).
- **Tire Fitment Ride-Height Offset (Tuning Menu):** Separate Front/Rear `$airHeightOffset_F` / `$airHeightOffset_R` sliders (`-25..+35 mm`, `1 mm` steps) on all Street Air parts with mass-based static-sag compensation and travel-stop margin alignment (supporting `17x9` through `19x12` `345/35R19` race tires without altering suspension rates/presets), plus expanding Track Air `$springheight_F/R` to `-45..+35 mm` in `1 mm` steps.
- **Automated Quality & Packaging Gates:** World-space Blender `BVHTree` zero-clipping verification, strict lore/trademark validator checks in `scripts/validate_mod.mjs`, `scripts/run_qa_acceptance.ps1` (`QA-05..QA-09` automated BeamNG acceptance suite), `scripts/package_release_zip.ps1` (`dist/etk800_ev_v1.0.0.zip`), and `docs/RELEASE_NOTES_v1.0.0.md`.

### Changed
- **Author & Lore-Friendly Branding:** Updated `"authors"` to `Lev00`; replaced `CATL` → `ETK Solid-State`, `Panamera` → `ETK 3-Stage Flush`, `FIA` → `Race Rain Light`, `GT3` / `etk800_ev_wing_R_track_gt3` → `Track Cup` / `GT-E` / `etk800_ev_wing_R_track_cup`; renamed `848xe_quad_800` → `848xe_quad_400`.
- **Street Air Suspension (`etk800EvAirSuspension.lua`):** Streamlined to 3 distinct presets (`Auto`, `Low` `-25 mm`, `High` `+40/+55 mm` with `>80 km/h` auto-drop); decoupled preset overrides from drive-mode height stacking; restored highway auto-lowering (`SUS-03`: `>85 km/h` in `Eco`/`Comfort`, `>120 km/h` in `Sport`/`Race`) and Sport/Race anti-squat/anti-dive (`SUS-11`); differentiated spring/damper/height profiles across all 6 street modes.
- **Deceleration-Calibrated Regen (`etk800EvRegenBrake.lua`):** Replaced raw torque-coefficient scaling with vehicle-mass and wheel-radius target deceleration (`0.00 g` Off through `0.25 g` One-Pedal + AutoHold); added smooth RWD coast cap (`0.18 g` + proportional slip fade `>4%` slip) and additive-free Race blended braking.
- **Active Rear Wing Kinematics & Panel Gaps:** Tightened stowed trunk pocket perimeter seam to `1.2 mm` with `0.000 mm` top-surface continuity and recessed weatherstrip lip; refined endplates to `145 mm` swept profile; smoothed hydraulic actuation rates, kept Active Aero stowed in `Eco` & `Comfort`, calmed speed deployment thresholds, and installed asymmetric low-pass anti-oscillation filtering.
- **3D Zero-Clip Geometry Polish:** Re-contoured `40/65/85/105 kWh` batteries below floor/footwells/seat rails, cleared all 8 e-axle↔motor flange intersections, shifted front inverter `-22 mm` Y, trimmed frunk rim/corners, and cleared Track S-Duct behind `etk800_radiator`.

### Fixed
- **Park Kneel (`SUS-05`):** Prevented immediate kneel on showroom/fresh spawn and at traffic lights (now triggers only after `>= 1.5 s` stationary in `P` or handbrake post-drive, targeting a gentle `-22 mm`).
- **Kurzschluss 500 Front Splitter:** Corrected carbon splitter UV/normal winding and `etk800_ev_carbon` specular/roughness balance to eliminate blown-out white glare.
- **`Ctrl+R` Air Suspension Persistence (`SUS-06` / `QA-08`):** Exported `serialize()` / `deserialize(data)` in `etk800EvAirSuspension.lua` so `Ctrl+R` preserves selected air preset, trim, and blade ARB while fresh spawns start cleanly at `Comfort` / `Auto` (`kneel = 0`).
- **Straight-Line Torque Vectoring Center Deadzone (`DRV-08` / `QA-06`):** Guarded `etk800EvTractionTV.lua` `oversteerYawErr` TV intervention inside `|steerInput| <= 0.035` so straight-line WOT launches track dead straight (`maxAbsTvDiff = 0`).
- **Measured Catalog Weights & Wagon/XC Stance:** Updated all 10 `info_*.json` `Weight` fields to measured in-game weights (`1,493–2,025 kg`), calibrated `$airHeightOffset_F/R` on the 4 Wagon/XC configs (`850e_wagon_RWD`, `850xe_wagon_AWD`, `850xce_cross`, `854e_police_eu`), and finalized satin-matte `etk800_ev_carbon` (`clearCoatFactor: 0.0`, `roughnessFactor: 0.72`).

### Removed
- Removed temporary `[TEST]` aero scale sliders (`$aeroScaleFront`, `$aeroScaleRearWing`, `$aeroScaleDiffuser`) from JBeam tuning menus.
- Removed redundant street modes (`Wet/Snow`, `Drift`, `Race-1..4`), legacy `etk800_ev_dse_xc_pack` / `etk800_ev_dse_xc_gravel` slot/part, and redundant air suspension presets (`Normal`, `Off-Road`).

---

## Pre-Release Internal Development History

### [0.5.0-dev] - 2026-11-23
- Added **ETK 800 Kurzschluss 500** (`kurzschluss_500.pc`) `500 kW` track prototype (Aşama 1–4): 40/60 axial-flux `26,000 RPM` quad motors, `9.60:1` magnesium e-axles, `55 kWh` / `148 kg` silicon-anode battery, `Cryo-Chiller` radiator, `2000 Hz` `500 kW` feed-forward limiter, Track Air suspension (`TRACK`/`AERO DROP`/`KERB`/`PIT JACK`, `ACTIVE TRACK PLATFORM` vs `PURE PNEUMATIC`), Blade ARBs (1–5), `400/380 mm` CCM-R brakes, swan-neck DRS + Airbrake wing, carbon S-Duct, and track telemetry cockpit.

### [0.4.0-dev] - 2026-11-23
- Added **Active Aero v2** (`etk800_ev_active_aero.dae`, `etk800EvActiveAero.lua`): 3x larger active front splitter with louvers, 4-bar swing-arm rear wing, parallel vertical endplates, zero-gap active rear diffuser, dual-UV livery compatibility, and continuous pitch/weathervane control.

### [0.3.0-dev] - 2026-11-20
- Completed **Faz E (Aşama 14–15)** Blender 5.2 COLLADA 1.4.1 3D exterior & drivetrain assets (`etk800_ev_exterior.dae`, `etk800_ev_drivetrain.dae`), 11 PBR v1.5 materials, closed EV grilles, exhaustless diffusers, flat undertray, e-axle/motor/battery/HV cable meshes, and Career `cargo_load_box_S_frunk`-compatible 3D Frunk.

### [0.2.0-dev] - 2026-11-20
- Completed **Faz D (Aşama 10–13 + Revizyon 2)**: EV Adaptive Air Suspension, 3-stage EV radiator & calibrated thermal management, AVAS/HV contactor/EV motor audio (`etk800EvSound.lua`), and repaired `1024×512` full-width 3D Digital Cockpit (`etk800_ev_digidash.dae`, `gauges_screen/etk800_ev_gauges.*`).

### [0.1.0-dev] - 2026-11-20
- Completed **Faz A–C (Aşama 00–09 + Hotfix)**: Scope lock, `etk_engine` isolation (`PWR-13`), `40/65/85/105 kWh` battery packs, `100/250 kW` motor family, Single/Dual F/R e-axles, 7-stage Radial regen + One-Pedal Auto-Hold, EV DSE drive modes, per-motor EV TCS/ESP/TV, 30s Quad Point Turn, and initial 5 `.pc` configurations (`840e_sedan_RWD`, `850e_wagon_RWD`, `840xe_sedan_AWD`, `848xe_quad_800`, `rennspecht_8eR_quad`).
