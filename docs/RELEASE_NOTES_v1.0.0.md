# ETK 800-Series EV (`etk800_ev`) — v1.0.0

**Author:** `Lev00`  
**Target Game:** `BeamNG.drive 0.40.6+`  
**Scope:** Lore-friendly full-electric powertrain, battery, suspension, active aero, digital cockpit, and curated 10-configuration expansion for the **ETK 800-Series** (Sedan, Touring/Wagon, Cross/XC, Widebody, Police, Drift, and Track Prototype). Zero vanilla files overwritten; zero leakage to other ETK vehicles.

---

## Key Features

### 1. Modular EV Powertrain & Batteries (`100 / 150 / 250 kW`)
- **8 Street Battery Packs** (`40 / 65 / 85 / 105 kWh` in **Li-Ion** and **ETK Solid-State** chemistries, `250 Wh/L` volumetric density, chassis-distributed node mass) + **`55 kWh` / `148 kg` Track Silicon-Anode** pack.
- **Single & Dual Front/Rear E-Axles** (`RWD Single`, `RWD Dual`, `AWD Dual`, `AWD Tri`, `AWD Quad`) with `100 kW` & `250 kW` road motors and `26,000 RPM` axial-flux `100 kW` / `150 kW` track motors.
- **Software Front E-Axle Decoupler** for RWD highway cruising or drifting on AWD builds.
- **Career-Compatible 3D Frunk** (`cargo_load_box_S_frunk`) on street builds and **Carbon S-Duct Thermal Extraction Bay** on the `Kurzschluss 500`.

### 2. Dual ESP / DSE Architecture (`etk800_ev_DSE` vs `etk800_ev_DSE_track`)
- **Street EV DSE (`etk800_ev_DSE`):** Clean 6-mode `Ctrl+Q` cycle:
  - **Eco** (`40%` power, `110 km/h` cap, Auto RWD decouple, Aero stowed)
  - **Comfort** *(default)* (`75%` power, `110 km/h` cap, plush ride, Aero stowed)
  - **Sport** (`90%` power, unlimited speed, lively TV, Launch Control ready, progressive Active Aero)
  - **Race** (`100%` power, performance ESP/TV, dynamic Active Aero + Airbrake)
  - **Gravel** (`60%` power, `110 km/h` cap, loose-surface TCS & `+32/+45 mm` ride height)
  - **Off** (`100%` power, ESC & TCS completely OFF, pure mechanical)
- **Track / Race EV DSE (`etk800_ev_DSE_track`):** Dedicated 4-mode `Ctrl+Q` cycle (**Race: Balanced**, **Race: Corner**, **Race: Straight**, **Off**) with `100%` power, unlimited top speed, **`80 km/h` Pit Speed Limiter**, and an optional selectable **`500 kW` Class Power Limiter** sub-slot (`etk800_ev_dse_power_limiter`).
- **Per-Motor 100 Hz EV TCS, EV ESP, Active Torque Vectoring & Quad Point Turn** (30 s idle timeout, cockpit switch + QuickAccess).

### 3. Adaptive Street & Track Air Suspension + Tire Fitment Offset
- **Street Air (`Auto`, `Low`, `High`):**
  - `Auto` follows the active drive mode, restores highway auto-lowering (`>85 km/h` in `Eco`/`Comfort`, `>120 km/h` in `Sport`/`Race`), and applies `Sport`/`Race` anti-squat & anti-dive pitch control.
  - `Low` (`-25 mm`) and `High` (`+40 mm` / `+55 mm` XC, auto-drops above `80 km/h`) act as clean overrides without mode stacking.
  - **Park Kneel (`-22 mm`):** Engages smoothly only after `>= 1.5 s` stationary in `P` or handbrake post-drive (never on fresh spawn or traffic lights).
  - **Manual Front Nose Lift (`+45 mm`):** OFF by default; toggles via QuickAccess or keybind below `40 km/h` and auto-retracts above `45 km/h`.
  - **Tire Fitment Ride-Height Offset:** Separate `$airHeightOffset_F` / `$airHeightOffset_R` (`-25..+35 mm`, `1 mm` steps) Tuning sliders with mass-based static-sag compensation for `17x9` through `19x12` (`345/35R19`) wheel/tire fitments.
- **Track Air (`Kurzschluss 500`):** `TRACK`, `AERO DROP`, `KERB`, and `PIT JACK` presets, `ACTIVE TRACK PLATFORM` vs `PURE PNEUMATIC`, 5-position Blade ARBs, and `-45..+35 mm` (`1 mm` steps) ride-height tuning.

### 4. Deceleration-Calibrated Regenerative Braking
- Physics-based target deceleration (`0.00 g` Off, `Auto Adaptive`, `Level 1` `0.06 g`, `Level 2` `0.11 g`, `Level 3` `0.17 g`, `Level 4` `0.22 g`, `One-Pedal + AutoHold` `0.25 g`) scaled dynamically to vehicle mass and wheel radius.
- Smooth RWD slip guard (`>4%` slip) and additive-free ABS-safe blended hydraulic braking.

### 5. Active Front/Rear Aero & Track Cup Aero
- **ETK 3-Stage Flush Active Wing, Active Front Splitter & Active Rear Diffuser:** `1.2 mm` flush closed trunk seam, `145 mm` swept folding endplates, asymmetric low-pass anti-oscillation filtering, and `46°` Airbrake deployment.
- **Kurzschluss 500 Track Cup Aero:** Swan-neck DRS + Airbrake rear wing, extended front splitter with dual-tier canards, 5-channel Venturi diffuser with **Race Rain Light**, and carbon S-Duct front bay.

### 6. 3D Digital EV Cockpit, AVAS & Thermal Management
- Full-width `1024×512` 3D digital gauge cluster (Metric, Imperial, and Track layouts) displaying `kW` power/regen arc, `% SoC`, live range, `P/R/N/D/B`, drive mode theme, air suspension height/rake, and conditional `LIMIT` indicator.
- Calibrated 3-stage EV liquid cooling + `Cryo-Chiller` track radiator, trailer-aware thermal & rear-leveling coordination, `<30 km/h` AVAS & reverse tone, and HV contactor audio.

---

## Official 10-Configuration Catalog

| Config | Body | Drivetrain | Power | Torque | Weight | Role |
|---|---|---|---:|---:|---:|---|
| **840e Sedan EV (RWD)** | Sedan | RWD | 136 PS | 212 Nm | 1,815 kg | Daily base EV (`65 kWh` Li-Ion) |
| **850e Touring EV (RWD)** | Wagon | RWD | 340 PS | 430 Nm | 1,961 kg | Long-range Touring (`85 kWh` Li-Ion, LSD) |
| **840xe Sedan EV (Dual AWD)** | Sedan | AWD | 272 PS | 424 Nm | 1,977 kg | All-season Dual AWD Sedan (`85 kWh` Li-Ion) |
| **850xe Touring EV (Dual AWD)** | Wagon | AWD | 272 PS | 424 Nm | 2,025 kg | Cargo-ready Touring w/ tow hitch (`85 kWh` Li-Ion) |
| **850xce Cross EV (AWD)** | Wagon XC | AWD | 272 PS | 424 Nm | 1,994 kg | Raised XC Touring (`+55 mm` High, Gravel-ready) |
| **848xe Quad EV (400 kW)** | Sedan | AWD | 544 PS | 848 Nm | 1,724 kg | Sport Quad AWD w/ Active Aero & TV (`85 kWh` Solid-State) |
| **Rennspecht 8e-R Quad EV** | Widebody Sedan | AWD | 1,360 PS | 1,720 Nm | 1,781 kg | Flagship `1,000 kW` Quad AWD (`105 kWh` Solid-State) |
| **858e Drift EV (RWD Dual)** | Widebody Wagon | RWD | 680 PS | 860 Nm | 1,558 kg | Dedicated drift wagon w/ Rear Dual TV (`65 kWh` Solid-State) |
| **854e Polizei EV (Dual AWD)** | Wagon | AWD | 680 PS | 860 Nm | 1,769 kg | EU Police intercept wagon w/ lightbar (`105 kWh` Solid-State) |
| **Kurzschluss 500 (500 kW Track)** | Widebody Track | AWD | 680 PS | 1,060 Nm | 1,493 kg | `500 kW` class-capped GT-E circuit prototype (`55 kWh` Track Silicon) |

---

## Controls & Usage Notes
- **Drive Modes:** `Ctrl+Q` or QuickAccess (`Vehicle Features -> EV Drive Mode` / `Track Drive Map`).
- **EV Regen, Torque Vectoring, Point Turn, Front Decouple, Air Suspension & Active Aero:** Accessible via Radial Menu (`Vehicle Features`) and custom keybindings under **Controls -> ETK 800 EV**.
- **Manual Vanilla ETK 800 Conversion:** Open Parts Selector on any vanilla ETK 800, set `Engine` to `etk800_ev_frontbay` (or `etk800_ev_track_frontbay`), `Fuel Tank` to an `etk800_ev_battery_*` pack, `Differential` to `etk800_ev_eaxle_*`, `DSE` to `etk800_ev_DSE` (or `_track`), `Radiator` to `etk800_ev_radiator_*`, and `Gauges` to `etk800_ev_gauges_*`.

## Credits
- **Mod Author:** `Lev00`
- **Base Platform:** BeamNG.drive `etk800` (`0.40.6.0.312033`)
