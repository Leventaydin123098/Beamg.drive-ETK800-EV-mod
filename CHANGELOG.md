# Changelog

All notable changes to the **ETK 800-Series EV (`etk800_ev`)** mod by **Lev00** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html). Every release build (`v1.0.0`, `v1.0.1`, `v1.1.0`, `v2.0.0`, etc.) must update this file prior to `.zip` packaging.

---

## [Unreleased]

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
