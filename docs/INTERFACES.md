# ETK 800 EV — Teknik Arayüz ve Sözleşme Kaydı (`INTERFACES.md`)

**Tarih:** 20 Kasım 2026  
**Durum:** Faz E Tamamlanmış Sözleşme (3D Dış Aero, Batarya/E-Aks/Motor/HV Kablo Modelleri, 3D Frunk & Kariyer `cargoBox` aktif)

---

## 1. Adlandırma ve İzolasyon Kuralları (`PWR-13`, `BRK-01`)
- **Mod Kökü (Unpacked):** `mods/unpacked/etk800_ev/`
- **Araç Klasörü:** `vehicles/etk800/` (`src/vehicles/common/` altında **sıfır** dosya — `etkc` tam izolasyonu)
- **JBeam / Parça Ön Eki:** `etk800_ev_*`
- **Lua Kontrolcü Dizini:** `lua/vehicle/controller/`
- **Lua Kontrolcü Ön Eki:** `etk800Ev*`
- **Ayrıntılı Ölçü Referansı:** `docs/ETK800_CHASSIS_AND_SLOTS.md` & `docs/validation/etk800_reference_snapshot.json`

## 2. Kesinleşmiş Yuva (Slot) & Düğüm Sözleşmesi
- **Batarya Yuvası (`D14`):** `slotType: "etk800_fueltank"`
  - `energyStorage`: `[["electricBattery", "mainBattery"]]` (`energyType: "electricEnergy"`)
  - Parçalar (9 adet):
    - `etk800_ev_battery_40_liion`, `etk800_ev_battery_40_solidstate`
    - `etk800_ev_battery_65_liion`, `etk800_ev_battery_65_solidstate`
    - `etk800_ev_battery_85_liion`, `etk800_ev_battery_85_solidstate`
    - `etk800_ev_battery_105_liion`, `etk800_ev_battery_105_solidstate`
    - `etk800_ev_battery_55_track` (`55 kWh` Track Silicon-Anode, `148 kg`)
- **Ön Bölme Opsiyonel Yuvası (`EAX-08`, `EXT-09`, `PWR-13`):**
  - `etk800_ev_frontbay` (`slotType: "etk_engine"`, yalnız `vehicles/etk800/` altında + `etk_engine_isolated_allowlist` işaretli): ICE, şanzıman ve egzoz yuvalarını boş bırakır, 3D Frunk + HV İnvertör barındırır.
  - `etk800_ev_track_frontbay` (`slotType: "etk_engine"`): Frunk-iptalli karbon S-Duct ön ısı tahliye bölmesi (`Kurzschluss 500`).
  - **Zorunlu Kural:** Tüm EV çekiş/kontrolcü sistemi `etk_engine` boş (`""`) bırakıldığında da tam çalışır.
- **Elektrikli Aks & Zorunlu `fdiff`/`rdiff` Düğüm Sözleşmesi (`D01`, `BRK-01`):**
  - `etk800_wheeldata_F` / `etk800_wheeldata_R` üzerine asla yazılmaz (`numRays` ezilmez).
  - Arka e-akslar (`slotType: "etk800_differential_R"`, Standart + Wide ortak): `etk800_ev_eaxle_R_single`, `etk800_ev_eaxle_R_dual`. `etk800_wheeldata_R` doğrudan `rdiff` düğümüne bağlandığı için **her iki parça da `(0, 1.41, 0.26)` konumunda `rdiff` düğümünü tanımlamak zorundadır**.
  - Ön e-akslar (`slotType: "etk800_differential_F"`, Standart + Wide ortak): `etk800_ev_eaxle_F_single`, `etk800_ev_eaxle_F_dual`. **Her iki parça da `(0.0, -1.40, 0.36)` konumunda `fdiff` düğümünü tanımlamak zorundadır**.
  - Çıkış mil adları: `wheelaxleFL`, `wheelaxleFR`, `wheelaxleRL`, `wheelaxleRR` (`breakTriggerBeam: halfshaft_FL/FR/RL/RR`); `driveshaft_F`/`driveshaft` yuvaları boş bırakılır (`EAX-08`).
  - Motor modülleri (`D02`):
    - Arka Single (`slotType: "etk800_ev_motor_R"`): `etk800_ev_motor_R_100`, `etk800_ev_motor_R_250`
    - Arka Dual (`slotType: "etk800_ev_motor_R_dual"`): `etk800_ev_motor_R_dual_200`, `etk800_ev_motor_R_dual_500`, `etk800_ev_motor_R_dual_track300`
    - Ön Single (`slotType: "etk800_ev_motor_F"`): `etk800_ev_motor_F_100`, `etk800_ev_motor_F_250`
    - Ön Dual (`slotType: "etk800_ev_motor_F_dual"`): `etk800_ev_motor_F_dual_200`, `etk800_ev_motor_F_dual_500`, `etk800_ev_motor_F_dual_track200`
  - Tek motorlu akslar (`slotType: "etk800_ev_diff_R"` / `"etk800_ev_diff_F"`): `*_open`, `*_lsd`, `*_active_lsd`, `*_welded`.
  - EV Yarım Şaftlar (`EAX-10`): `etk800_ev_halfshafts_R`, `etk800_ev_halfshafts_R_dual`, `etk800_ev_halfshafts_F`, `etk800_ev_halfshafts_F_dual`.
  - Motor `electricsThrottleFactorName` anahtarları: `evThrottleFactorF`, `evThrottleFactorFL`, `evThrottleFactorFR`, `evThrottleFactorR`, `evThrottleFactorRL`, `evThrottleFactorRR`.
- **Havalı Süspansiyon Yuvaları (`etk800_ev_airsuspension.jbeam`, `SUS-01..06`, `SUS-11/12`):**
  - Standart/XC: `etk800_strut_F` → `etk800_ev_air_strut_F` / `etk800_ev_air_strut_F_xc`, `etk800_spring_R` → `etk800_ev_air_spring_R` / `etk800_ev_air_spring_R_xc`, `etk800_shock_R` → `etk800_ev_air_shock_R`.
  - Widebody: `etk800_strut_F_wide` → `etk800_ev_air_strut_F_wide`, `etk800_spring_R_wide` → `etk800_ev_air_spring_R_wide`, `etk800_shock_R_wide` → `etk800_ev_air_shock_R_wide`.
- **Diğer EV Yuvaları (Faz C + Faz D + Faz E Uygulandı):**
  - `etk_DSE` (`etk800_ev_dse.jbeam`): `etk800_ev_DSE` (`etk_DSE_ABS`, `etk800_ev_dse_default_mode`) ve `etk800_ev_DSE_track` (`maxCombinedPowerKw: 500`, `pitLimitKmh: 80`).
  - `etk800_ev_active_aero_F.jbeam` / `etk800_ev_active_aero_R.jbeam` (`etk800_ev_trunk_active_aero` / `etk800_ev_wing_R_active` / `etk800_ev_diffuser_R_*_active`): 4-stage aktif ön/arka aero (`[TEST]` sliderları v1.0.0'da kaldırıldı).
  - `etk800_ev_track_aero.jbeam` & `etk800_ev_track_aero.dae`: `etk800_ev_wing_R_track_cup`, `etk800_ev_splitter_F_track`, `etk800_ev_diffuser_R_wide_track`, `etk800_ev_diffuser_R_track` (`etk800_ev_rain_light` / `etk800_ev_rain_light_on`).
  - `etk800_ev_track_suspension.jbeam`: Track-Air pist havalı süspansiyon parçaları.
  - `etk800_brake_F/R` (`etk800_ev_brakes.jbeam`, `BRK-06`): `etk800_ev_brakepad_F/R`, `etk800_ev_brake_F/R_blue`, `etk800_ev_brake_F/R_yellow`, `etk800_ev_brake_F/R_red`.
  - `etk800_swaybar_F/R[_wide]` (`etk800_ev_swaybars.jbeam`, `SUS-08`): `etk800_ev_swaybar_F_adaptive`, `etk800_ev_swaybar_R_adaptive`, `etk800_ev_swaybar_F_wide_adaptive`, `etk800_ev_swaybar_R_wide_adaptive`.
  - `etk800_radiator` (`etk800_ev_radiators.jbeam`, `THM-02`): `etk800_ev_radiator_standard`, `etk800_ev_radiator_performance`, `etk800_ev_radiator_race` (`rad1`/`rad2` korunur, ICE `e4r`/`e4l` kirişleri yoktur).
  - `skin_gauges` (`etk800_ev_gauges.jbeam`, `UI-01/02`): `etk800_ev_gauges_metric`, `etk800_ev_gauges_imperial`.
  - `etk800_bumper_F` & `etk800_ev_grille_F[_wide]` (`etk800_ev_grille_F.jbeam`, `EXT-01`): `etk800_ev_bumper_F`, `etk800_ev_bumper_F_alt`, `etk800_ev_bumper_F_tt`, `etk800_ev_bumper_F_tt_wide`; alt parçalar: `etk800_ev_grille_F_gloss`, `etk800_ev_grille_F_carbon`, `etk800_ev_grille_F_body`, `etk800_ev_grille_F_wide_gloss`, `etk800_ev_grille_F_wide_carbon`.
  - `etk800_bumper_R` / `etk800_diffuser_R` / `etk800_diffuser_R_tt` / `etk800_ev_diffuser_R_wide` (`etk800_ev_diffuser_R.jbeam`, `EXT-02` & `THM-08` `_cut` uyumlu): `etk800_ev_diffuser_R`, `etk800_ev_diffuser_R_gloss`, `etk800_ev_diffuser_R_body`, `etk800_ev_diffuser_R_tt`, `etk800_ev_diffuser_R_tt_carbon`, `etk800_ev_bumper_R_tt_wide`, `etk800_ev_diffuser_R_wide`, `etk800_ev_diffuser_R_wide_carbon`.
  - `etk800_undertray` (`etk800_ev_undertray.jbeam`, `EXT-03`): `etk800_ev_undertray` (`etk800_ev_undertray_F` + `etk800_ev_undertray_C`).
  - `etk800_ev_frunk` (`etk800_ev_frunk.jbeam`, `EXT-09`): `etk800_ev_frunk` -> `cargo_load_box_S_frunk` (`nodeMove: {x: 0.0, y: -1.46, z: 0.545}`) & `frunk_cargobox_strap` opsiyonel sabitleme kirişleri.
  - **3D DAE & Malzeme Varlıkları (`EXT-10`):** `etk800_ev_parts.materials.json` (11 harici dokusuz BeamNG PBR v1.5 malzeme), `etk800_ev_exterior.dae` (`21` mesh), `etk800_ev_drivetrain.dae` (`18` mesh) — üretim: `scripts/build_ev_3d_assets.py` (Blender `5.2.3 LTS` → COLLADA `1.4.1`).

## 3. Lua Kontrolcüleri (`lua/vehicle/controller/`)
- `etk800EvDrive.lua` *(Uygulandı — Faz B/C/D, `defaultOrder = 510`)* — Dinamik motor & `childWheels` keşfi (`EAX-09`), `updateFixedStep` 100 Hz `dev.torqueCoef` tahrik ölçekleme (`maxRPM - 1500` yumuşak devir sönümleme + termal derating), `P`/`N` sıfır sürtünme & tork (`REG-06`), yazılımsal ön ayırıcı (`EAX-04`), `Eco 130 km/s` hız limitleyici (`DRV-13`), Launch hold, Point Turn ters tork (`±throttleFactor`), menzil hesabı ve yardımcı güç (`THM-07`). Yalnızca `etk800_ev_batteries.jbeam` üzerinde tanımlıdır.
  - Yayınlanan `electrics.values`: `evMotorCount`, `evIsQuad`, `evHasFrontMotor`, `evHasRearMotor`, `evHasFrontDual`, `evHasRearDual`, `evTotalMaxPowerKw`, `evPowerKw`, `evPowerNeedle`, `evBatterySoc`, `evBatteryKwh`, `evRangeKm`, `evFrontDecoupled`, `evSpeedLimitKmh`.
  - Kontrolcü API: `setModeTorqueCap(coef)`, `setTopSpeedLimitKmh(kmh)`, `setLaunchState(active, hold)`, `setTractionMultipliers(tcsTable, espTable)`, `setTorqueVectoringMultipliers(tvTable)`, `setPerMotorThrottleMultipliers(multTable)`, `setThermalDerate(motorTable, globalCoef)`, `setPointTurnCommands(active, cmdTable)`, `setFrontDecoupled(enabled)`, `getDrivetrainState()`, `getMotors()`.
- `etk800EvRegenBrake.lua` *(Uygulandı — Faz C/D, `defaultOrder = 530`)* — 7 kademeli Radial Menü rejen (`Off`, `Auto`, `Level 1..4`, `One-Pedal + Auto-Hold`; `%100` SoC'ta aktif), termal rejen kısıtlaması desteği, ABS/ESC kesintili blended braking (`REG-03`), `P09` temiz pedal (`regenThrottleNeutralPoint = 0`), güçlü rejende otomatik fren lambası (`REG-08`). Yalnızca `etk800_ev_batteries.jbeam` üzerinde tanımlıdır.
  - Yayınlanan `electrics.values`: `regenThrottle`, `regenFromOnePedal`, `regenFromBrake`, `evRegenKw`, `evRegenMode`, `evAutoHoldActive`, `evRegenBrakeLights`.
  - Kontrolcü API: `setRegenMode(idx, silent)`, `cycleRegenUp()`, `cycleRegenDown()`, `getRegenState()`, `setExternalRegenInhibit(inhibit)`, `setThermalRegenCoef(coef)`.
- `etk800EvDriveModes.lua` *(Uygulandı — Faz C/D, `defaultOrder = 100100`; `etk800_ev_DSE` içinde `"name": "driveModes"` takma adıyla yüklenir)* — `P08` mod hafızası, asfalt modları (`eco %40 / 130 km/s`, `comfort %68`, `wet %50`, `sport %90`, `sport_plus %100`, `drift %100`, `off %100` + XC `gravel %80`), Arcade + Realistic uyumlu 2 sn fren+gaz Launch Control (`DRV-10`), adaptif amortisör/swaybar/havalı süspansiyon/dijital kadran/EPS eşgüdümü (`SUS-07/08/10`, `UI-02`), `Ctrl+Q` (`toggleESCMode`/`nextESCMode`/`previousESCMode`) ve `REG-08` fren lambası garantisi.
  - Yayınlanan `electrics.values`: `evDriveMode`, `evDriveModeName`, `evDriveModeColor`, `evDriveModeIndex`, `evLaunchControl`.
  - Kontrolcü API: `setDriveMode(key, silent)`, `nextDriveMode()`, `previousDriveMode()`, `toggleESCMode()`, `nextESCMode()`, `previousESCMode()`, `toggleFrontDecouple()`, `getCurrentMode()`.
- `etk800EvTractionTV.lua` *(Uygulandı — Faz C, `defaultOrder = 75`)* — 100 Hz motor bazlı EV TCS (`DRV-05`), EV ESP/yaw & teker fren müdahalesi (`DRV-06`), seçilebilir TV profilleri (`off`, `street`, `sport`, `race`, `drift`) + `|steer| <= 0.035` merkez koruması (`DRV-07/08`), 30 sn hareketsizlikte kapanan (Arcade `"N"` uyumlu) Quad Point Turn (`DRV-09`). Yalnızca `etk800_ev_DSE` içinde tanımlıdır.
  - Yayınlanan `electrics.values`: `hasTCS`, `hasESC`, `tcsActive`, `escActive`, `tcs`, `esc`, `dseWarningPulse`, `isYCBrakeActive`, `evTcsActive`, `evEspActive`, `evTvProfile`, `evTvDiff`, `evPointTurn`, `evPointTurnTimer`.
  - Kontrolcü API: `setDriveModeProfile(modeConfig)`, `setLaunchControlActive(active)`, `setTvProfile(key, silent)`, `cycleTvProfile()`, `setPointTurn(enabled, silent)`, `togglePointTurn()`.
- `etk800EvAirSuspension.lua` *(Uygulandı — Faz D Revizyon 2, `defaultOrder = 540`)* — Sol/sağ ayrı yükseklik ölçümü & sakin sürüş yük seviyelemesi, `Auto/Low/Normal/High/Off-Road` Radial menü & manuel kırpma, mod değişiminde her zaman belirgin yükseklik güncellemesi (`Gravel +35` .. `Sport+ -32 mm`) + mod bazlı yay/amortisör sertliği (`Comfort 0.65x/0.45x`, `Sport 1.20x/1.00x`, `Sport+ 1.65x/1.75x`, statik denge telafili), otoyol yüksek hız alçaltma (`115/85 km/s`), `Sport+/Drift/Off` dışındaki modlarda `< 20 km/h` ek ayarsız otomatik `+50 mm` ön burun kaldırma, durduğunda `P` / el freni / ayak freni+Auto-Hold'dan biriyle anında en alt yüksekliğe (`-35/-30 mm`) inen park kneel, Launch Control `Ön = Min / Arka = Max` + arka maksimum yay/amortisör sertliği (`2.60x` yay, `2.30x/2.05x` amortisör) senkronu (`isLaunchStanceReady()`), `Sport/Sport+` aktif anti-squat/anti-dive + rampa inişi dayanıklılığı, `Ctrl+R` vs. yeni araç yükseklik ayrımı (`SUS-01..06`, `SUS-11/12`, `THM-08`), pnömatik pompa/boşaltma sesleri. Yalnızca `etk800_ev_batteries.jbeam` üzerinde tanımlıdır.
  - Yayınlanan `electrics.values`: `evAirActive`, `evAirPreset`, `evAirHeightFrontMm`, `evAirHeightRearMm`, `evAirNoseLift`, `evAirKneel`, `evAirAntiSquatActive`.
  - Kontrolcü API: `setPreset(key, silent)`, `cyclePreset()`, `raiseHeight()`, `lowerHeight()`, `toggleParkKneel()`, `setDriveModeProfile(modeConfig)`, `setTrailerAttached(attached)`, `isLaunchStanceReady()`, `getAirState()`, `getState()`, `setState(data)`.
- `etk800EvThermals.lua` *(Uygulandı — Faz D, `defaultOrder = 520`)* — Kalibre motor/çok-kanallı invertör/batarya ısıl modeli & yumuşak termal derating (`THM-01`), `etk800_radiator` sıvı soğutma döngüsü + `Electric_05` fan ses & yük kontrolü (`THM-02`), `Tacho2` uyumlu `watertemp`/`oiltemp` yayını ve `onCouplerAttached/Detached` üzerinden römork çekme algılama & `-8 °C` soğutma marjı + `+180 W` yük (`THM-08`). Yalnızca `etk800_ev_batteries.jbeam` üzerinde tanımlıdır.
  - Yayınlanan `electrics.values`: `evMotorTempC`, `evInverterTempC`, `evBatteryTempC`, `evThermalDerate`, `evCoolingFanDuty`, `evRadiatorDamaged`, `evTrailerAttached`, `evTempGauge`, `watertemp`, `oiltemp`.
  - Kontrolcü API / Geri Çağrımlar: `onCouplerAttached(...)`, `onCouplerDetached(...)`.
- `etk800EvSound.lua` *(Uygulandı — Faz D, `defaultOrder = 560`)* — `<30 km/s` AVAS (`Pedestrian Warning>Version_02`), `<20 km/s` geri vites uyarısı (`Version_01`), HV kontaktor açılış/kapanış sesleri (`Electric_01_Lock/Unlock`) ve mod/Point Turn/Launch Ready onay tıklamaları (`AU5_Click`) (`SND-02/05`). Yalnızca `etk800_ev_batteries.jbeam` üzerinde tanımlıdır.
- `etk800EvTelemetry.lua` *(Planlı — Faz F)* — Eş zamanlı saha kabul testi telemetri kayıtçısı (`QA-04`).

## 4. Kokpit Ekranları & Girdi Sözleşmesi
- **Dijital Gösterge (`UI-01`, `UI-02` — Faz D Uygulandı):** `etk800_ev_gauges.jbeam` (`slotType: "skin_gauges"`, `etk800_ev_gauges_metric` / `etk800_ev_gauges_imperial`), analog iğne props'ları yerine `etk800_ev_digidash.dae` (`2005/11` COLLADA 1.4.1 + `UVChannel_1` + `etk800_ev_digidash_screen` + `etk800_ev_gauges.materials.json`) tam genişlik 3D kokpit ekranı (stok `etk800_gauges_screen` `"invisible"` glowMap ile gizlenir) ve `gauge.configuration_ev` üzerinden `1024 × 512` saf HTML/CSS EV kokpiti (`htmlPath: "local://local/vehicles/etk800/gauges_screen/etk800_ev_gauges.html"`; ortada büyük hız & `P/R/N/D/B` şeridi, sol kanatta pil/menzil/sıcaklık/hava süspansiyon, sağ kanatta `+kW/-kW` & `CHG–PWR` barı & çekiş rozetleri; stok `gauges_screen.html` ezilmez).
- **Kabin Tetikleyicisi (`DRV-09` — Faz C Uygulandı):** `etk800_ev_DSE` içinde `dsh3`, `dsh4`, `dsh2` orta konsol referansında yalnız Point Turn için 1 adet tıklanabilir kokpit tetikleyicisi (`etk800_ev_point_turn_btn` -> `etk800_ev_point_turn_toggle`, `x: 0.115, y: -0.045, z: -0.063`).
- **Girdiler & Radial Menü (`UI-10` — Faz C/D Uygulandı):** `vehicles/etk800/input_actions_etk800_ev.json` (`etk800_ev_regen_up`, `etk800_ev_regen_down`, `etk800_ev_drivemode_next`, `etk800_ev_drivemode_prev`, `etk800_ev_tv_cycle`, `etk800_ev_point_turn_toggle`, `etk800_ev_front_decouple_toggle`, `etk800_ev_air_height_up`, `etk800_ev_air_height_down`) + `/root/playerVehicle/vehicleFeatures/` altında `EV Drive Mode`, `Front E-Axle Decoupler`, `EV Torque Vectoring`, `EV Air Suspension`, `EV Regen`, `EV Point Turn (Quad)` menüleri.
