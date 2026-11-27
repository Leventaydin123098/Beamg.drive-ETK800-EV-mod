(function () {
  var REGEN_LABELS = {
    0: "REGEN OFF",
    1: "REGEN AUTO",
    2: "REGEN R1",
    3: "REGEN R2",
    4: "REGEN R3",
    5: "REGEN R4",
    6: "ONE-PEDAL"
  };

  var AIR_LABELS = {
    auto: "AUTO",
    low: "LOW",
    high: "HIGH",
    track: "TRK",
    aero_drop: "AERO",
    kerb: "KERB",
    pit_jack: "JACK"
  };

  var TRACK_NOMINAL_MM = {
    track: [0, 0],
    aero_drop: [-14, -10],
    kerb: [15, 15],
    pit_jack: [55, 55]
  };

  var units = {
    uiUnitLength: "metric",
    uiUnitTemperature: "c",
    unit: "metric",
    displayMode: "street"
  };

  var isTrackConfig = false;

  function el(id) {
    return document.getElementById(id);
  }

  function clamp(val, lo, hi) {
    return val < lo ? lo : (val > hi ? hi : val);
  }

  function applyModeVisuals(name, color) {
    if (color && typeof color === "string") {
      document.documentElement.style.setProperty("--mode-color", color);
      var pb = el("powerBar");
      if (pb) pb.style.background = color;
    }
    var banner = el("modeBanner");
    if (banner && name) {
      banner.textContent = String(name).toUpperCase();
    }
  }

  window.setup = function (setupData) {
    if (!setupData || typeof setupData !== "object") return;
    if (setupData.uiUnitLength) units.uiUnitLength = setupData.uiUnitLength;
    if (setupData.uiUnitTemperature) units.uiUnitTemperature = setupData.uiUnitTemperature;
    if (setupData.unit) units.unit = setupData.unit;
    if (setupData.displayMode) units.displayMode = setupData.displayMode;
    isTrackConfig = units.displayMode === "track";

    var cockpitEl = el("cockpit");
    if (cockpitEl) cockpitEl.classList.toggle("is-track", isTrackConfig);

    var isImperial = units.uiUnitLength === "imperial" || units.unit === "imperial";
    var su = el("speedUnit");
    if (su) su.textContent = isImperial ? "mph" : "km/h";
  };

  window.updateMode = function (params) {
    if (!params) return;
    applyModeVisuals(params.modeName, params.modeColor);
  };

  window.updateData = function (data) {
    if (!data || !data.electrics) return;
    var e = data.electrics;

    if (e.evDriveModeName || e.evDriveModeColor) {
      applyModeVisuals(e.evDriveModeName, e.evDriveModeColor);
    }

    var isImperial = units.uiUnitLength === "imperial" || units.unit === "imperial";

    // Turn indicators & parking brake
    var indL = el("indLeft");
    var indR = el("indRight");
    if (indL) indL.classList.toggle("is-on", (Number(e.signal_L) || 0) > 0.5);
    if (indR) indR.classList.toggle("is-on", (Number(e.signal_R) || 0) > 0.5);

    var parkInd = el("parkInd");
    if (parkInd) {
      parkInd.textContent = (Number(e.parkingbrake) || 0) > 0.4 ? "PARK" : ((Number(e.highbeam) || 0) > 0.5 ? "HI-BM" : "");
    }

    // Large Speedometer
    var rawSpeed = Math.abs(Number(e.wheelspeed) || 0);
    var speedDisp = Math.round(rawSpeed * (isImperial ? 2.23694 : 3.6));
    var sv = el("speedVal");
    if (sv) sv.textContent = String(speedDisp);

    // Gear Strip (P R N D / B)
    var gearStr = typeof e.gear === "string" && e.gear.length > 0 ? e.gear : "P";
    var regenIdx = Number(e.evRegenMode);
    if (isNaN(regenIdx)) regenIdx = 3;
    var isBMode = (gearStr === "D" && regenIdx >= 4);
    var strip = el("gearStrip");
    if (strip) {
      var items = strip.querySelectorAll(".gear-item");
      for (var i = 0; i < items.length; i++) {
        var g = items[i].getAttribute("data-gear");
        items[i].classList.remove("is-active", "is-b-active");
        if (g === "B") {
          if (isBMode) items[i].classList.add("is-b-active");
        } else if (g === gearStr && !isBMode) {
          items[i].classList.add("is-active");
        } else if (g === "D" && gearStr === "D" && isBMode) {
          // B replaces D highlight cleanly
        }
      }
    }

    var isTrack = isTrackConfig || (Number(e.evTrackOnly) || 0) > 0.5 || (Number(e.evAirTrackMode) || 0) > 0.5;
    var cockpitEl = el("cockpit");
    if (cockpitEl) cockpitEl.classList.toggle("is-track", isTrack);

    // Power Flow (kW & dual CHG/PWR bar; shows LIMIT only when evPowerLimitKw > 0)
    var pwrKw = Number(e.evPowerKw) || 0;
    var regKw = Number(e.evRegenKw) || 0;
    var rawLimitKw = Number(e.evPowerLimitKw) || 0;
    var hasPowerLimit = rawLimitKw > 0;
    var totalMaxKw = Math.max(Number(e.evTotalMaxPowerKw) || 200, 90);
    var maxKw = hasPowerLimit ? Math.max(rawLimitKw, 90) : totalMaxKw;
    var isCapped = hasPowerLimit && (Number(e.evPowerLimited) || 0) > 0.5 && pwrKw > 5;
    var netKw = Math.abs(regKw) > 1.5 && pwrKw <= 0 ? regKw : pwrKw;

    var pLbl = el("powerLabel");
    if (pLbl) pLbl.textContent = hasPowerLimit ? ("LIMIT " + Math.round(rawLimitKw) + " kW") : (isTrack ? "TRACK PWR" : "POWER FLOW");
    var pMaxLbl = el("powerMaxLbl");
    if (pMaxLbl) pMaxLbl.textContent = hasPowerLimit ? (Math.round(rawLimitKw) + "kW") : "PWR";
    var capTag = el("powerLimitTag");
    if (capTag) capTag.classList.toggle("is-on", isCapped);
    var pTrack = el("powerTrack");
    if (pTrack) pTrack.classList.toggle("is-capped", isCapped);

    var pn = el("powerNum");
    if (pn) {
      var roundedKw = Math.round(netKw);
      if (roundedKw < -1) {
        pn.textContent = String(roundedKw);
        pn.classList.add("is-regen");
        pn.classList.remove("is-capped");
      } else {
        pn.textContent = (roundedKw > 0 ? "+" : "") + roundedKw;
        pn.classList.remove("is-regen");
        pn.classList.toggle("is-capped", isCapped);
      }
    }

    var pwrPct = clamp((Math.max(0, pwrKw) / maxKw) * 100, 0, 100);
    var chgPct = clamp((Math.abs(Math.min(0, netKw)) / Math.max(maxKw * 0.45, 80)) * 100, 0, 100);
    var pBar = el("powerBar");
    if (pBar) pBar.style.width = pwrPct.toFixed(1) + "%";
    var cBar = el("chargeBar");
    if (cBar) cBar.style.width = chgPct.toFixed(1) + "%";

    // SoC & Range / Track Rake Readout
    var soc = e.evBatterySoc !== undefined ? Number(e.evBatterySoc) : (Number(e.fuel) || 0) * 100;
    soc = clamp(soc, 0, 100);
    var socEl = el("socPct");
    if (socEl) socEl.textContent = Math.round(soc) + "%";

    var kwhEl = el("batKwh");
    if (kwhEl && e.evBatteryKwh !== undefined) {
      kwhEl.textContent = Math.round(Number(e.evBatteryKwh) || 0) + " kWh";
    }

    var fill = el("socFill");
    if (fill) {
      fill.style.width = soc.toFixed(1) + "%";
      fill.classList.toggle("is-low", soc < 15);
      fill.classList.toggle("is-warn", soc >= 15 && soc < 30);
    }

    var batLbl = el("batLabel");
    if (batLbl) batLbl.textContent = isTrack ? "ENERGY / CHASSIS" : "BATTERY";

    var rangeKm = Number(e.evRangeKm);
    if (isNaN(rangeKm)) rangeKm = soc * 4.2;
    var rangeDisp = Math.round(isImperial ? rangeKm * 0.621371 : rangeKm);
    var rngEl = el("rangeVal");
    if (rngEl) {
      if (isTrack) {
        var rakeMm = Math.round(Number(e.evAirRakeMm) || 0);
        rngEl.textContent = "RAKE " + (rakeMm > 0 ? "+" : "") + rakeMm + " mm";
      } else {
        rngEl.textContent = rangeDisp + (isImperial ? " mi" : " km");
      }
    }

    var tHeightEl = el("trackHeightVal");
    if (tHeightEl) {
      var hf = Math.round(Number(e.evAirHeightFrontMm) || 0);
      var hr = Math.round(Number(e.evAirHeightRearMm) || 0);
      tHeightEl.textContent = "F" + (hf >= 0 ? "+" : "") + hf + " / R" + (hr >= 0 ? "+" : "") + hr;
    }

    var bladeEl = el("bladeTag");
    if (bladeEl) {
      var bf = Math.round(Number(e.evBladeArbFrontPos) || 0);
      var br = Math.round(Number(e.evBladeArbRearPos) || 0);
      if (bf > 0 || br > 0) {
        bladeEl.textContent = "BLD " + (bf || "-") + "/" + (br || "-");
        bladeEl.classList.remove("is-hidden");
      } else {
        bladeEl.classList.add("is-hidden");
      }
    }

    // Thermals
    var motC = Math.round(Number(e.evMotorTempC) || 24);
    var batC = Math.round(Number(e.evBatteryTempC) || 24);
    var motEl = el("motTemp");
    if (motEl) {
      motEl.textContent = "MOT " + (isImperial ? Math.round(motC * 1.8 + 32) + "°F" : motC + "°C");
      motEl.classList.toggle("is-hot", motC >= 115);
      motEl.classList.toggle("is-warm", motC >= 90 && motC < 115);
    }
    var batEl = el("batTemp");
    if (batEl) {
      batEl.textContent = "BAT " + (isImperial ? Math.round(batC * 1.8 + 32) + "°F" : batC + "°C");
      batEl.classList.toggle("is-hot", batC >= 52);
      batEl.classList.toggle("is-warm", batC >= 40 && batC < 52);
    }

    // Air Suspension Badge
    var airBadge = el("airBadge");
    if (airBadge) {
      if ((Number(e.evAirActive) || 0) > 0.5) {
        var preset = String(e.evAirPreset || "auto");
        var fMm = Math.round(Number(e.evAirHeightFrontMm) || 0);
        var rMm = Math.round(Number(e.evAirHeightRearMm) || 0);
        var avgMm = Math.round((fMm + rMm) * 0.5);
        var launchState = Number(e.evLaunchControl) || 0;
        var fmtMm = function (v) { return (v > 0 ? "+" : "") + v; };
        if ((Number(e.evAirTrackMode) || 0) > 0.5) {
          var nom = TRACK_NOMINAL_MM[preset] || [0, 0];
          var isTrimmed = Math.abs(fMm - nom[0]) >= 2 || Math.abs(rMm - nom[1]) >= 2;
          if (launchState >= 1) {
            airBadge.textContent = "LC " + fmtMm(fMm) + "/" + fmtMm(rMm);
          } else if (preset === "pit_jack") {
            airBadge.textContent = "PIT JACK";
          } else if (isTrimmed) {
            airBadge.textContent = (AIR_LABELS[preset] || "TRK") + " " + fmtMm(fMm) + "/" + fmtMm(rMm);
          } else {
            var platTag = (Number(e.evAirPlatformActive) || 0) > 0.5 ? "ACTV" : "PNEU";
            airBadge.textContent = (AIR_LABELS[preset] || "TRK") + " " + platTag;
          }
        } else if (launchState >= 1) {
          airBadge.textContent = "LC " + fmtMm(fMm) + "/" + fmtMm(rMm);
        } else if (Math.abs(fMm - rMm) >= 10) {
          airBadge.textContent = "F" + fmtMm(fMm) + " R" + fmtMm(rMm) + "mm";
        } else {
          var mmText = avgMm !== 0 ? (" " + fmtMm(avgMm) + "mm") : "";
          airBadge.textContent = "AIR " + (AIR_LABELS[preset] || "AUTO") + mmText;
        }
      } else {
        airBadge.textContent = "COIL SUSP";
      }
    }

    // Regen Mode Badge
    var regBadge = el("regenBadge");
    if (regBadge) {
      regBadge.textContent = REGEN_LABELS[regenIdx] || "REGEN R2";
    }

    // Center Alerts
    var pitLimiter = (Number(e.evPitLimiter) || 0) > 0.5;
    var alertEl = el("statusAlert");
    if (alertEl) {
      var launch = Number(e.evLaunchControl) || 0;
      var pturn = (Number(e.evPointTurn) || 0) > 0.5;
      var derate = e.evThermalDerate !== undefined ? Number(e.evThermalDerate) : 1;
      var radDmg = (Number(e.evRadiatorDamaged) || 0) > 0.5;
      var hold = (Number(e.evAutoHoldActive) || 0) > 0.5;
      var kneel = (Number(e.evAirKneel) || 0) > 0.5;

      var txt = "READY";
      var clsLaunch = false;
      var clsCrit = false;
      var clsPit = false;
      if (pturn) {
        txt = "POINT TURN ACTIVE";
        clsLaunch = true;
      } else if (launch === 2) {
        txt = "LAUNCH READY";
        clsLaunch = true;
      } else if (launch === 1) {
        txt = "LAUNCH STAGING...";
        clsLaunch = true;
      } else if (launch === 3) {
        txt = "LAUNCH!";
        clsLaunch = true;
      } else if (radDmg) {
        txt = "RADIATOR DAMAGED";
        clsCrit = true;
      } else if (derate < 0.92) {
        txt = "THERMAL DERATE " + Math.round(derate * 100) + "%";
        clsCrit = true;
      } else if (pitLimiter) {
        txt = "PIT LIMITER 80 KM/H";
        clsPit = true;
      } else if (hold) {
        txt = "AUTO-HOLD";
      } else if (kneel) {
        txt = "PARK LOWERED";
      }
      alertEl.textContent = txt;
      alertEl.classList.toggle("is-launch", clsLaunch);
      alertEl.classList.toggle("is-critical", clsCrit);
      alertEl.classList.toggle("is-pit", clsPit);
    }

    // Drive / TCS / ESC / Pit / Aero / Aux tags
    var dTag = el("driveTag");
    if (dTag) dTag.textContent = (Number(e.evFrontDecoupled) || 0) > 0.5 ? "RWD" : "AWD";

    var tcsTag = el("tcsTag");
    if (tcsTag) {
      var tcsActing = Boolean(e.tcsActive) && e.tcsActive !== 0;
      var tcsDisabled = (!tcsActing) && ((Number(e.tcs) || 0) > 0.5);
      tcsTag.classList.toggle("is-active", tcsActing);
      tcsTag.classList.toggle("is-off", tcsDisabled);
    }

    var escTag = el("escTag");
    if (escTag) {
      var escActing = Boolean(e.escActive) && e.escActive !== 0;
      var escDisabled = (!escActing) && ((Number(e.esc) || 0) > 0.5);
      escTag.classList.toggle("is-active", escActing);
      escTag.classList.toggle("is-off", escDisabled);
    }

    var pitTag = el("pitTag");
    if (pitTag) {
      pitTag.classList.toggle("is-hidden", !isTrack);
      pitTag.classList.toggle("is-pit", pitLimiter);
    }

    var auxTag = el("auxTag");
    if (auxTag) {
      if ((Number(e.evTrailerAttached) || 0) > 0.5) {
        auxTag.textContent = "TOW";
        auxTag.classList.remove("is-hidden");
      } else if ((Number(e.evAirNoseLift) || 0) > 0.5) {
        auxTag.textContent = "LIFT";
        auxTag.classList.remove("is-hidden");
      } else {
        auxTag.textContent = "";
        auxTag.classList.add("is-hidden");
      }
    }

    var dfEl = el("trackDfVal");
    var drsEl = el("trackDrsBadge");
    if (dfEl && drsEl) {
      var aeroOn = (Number(e.evAeroInstalled) || 0) > 0.5;
      var tDf = Math.round(Number(e.evAeroDownforceKg) || 0);
      var tStg = Math.round(Number(e.evAeroStage) || 0);
      var tDrs = (Number(e.evAeroDrsActive) || 0) > 0.5;
      var tDeg = Math.round(Number(e.evAeroRearPitchDeg) || 0);
      dfEl.textContent = aeroOn ? ("DF " + tDf + " kg") : "DF OFF";
      drsEl.classList.remove("is-drs", "is-brk", "is-df");
      if (!aeroOn) {
        drsEl.textContent = "NO AERO";
      } else if (tStg >= 4) {
        drsEl.textContent = "BRK " + tDeg + "°";
        drsEl.classList.add("is-brk");
      } else if (tDrs) {
        drsEl.textContent = "DRS " + tDeg + "°";
        drsEl.classList.add("is-drs");
      } else {
        drsEl.textContent = "FLAP " + tDeg + "°";
        drsEl.classList.add("is-df");
      }
    }

    var aeroTag = el("aeroTag");
    if (aeroTag) {
      if ((Number(e.evAeroInstalled) || 0) > 0.5) {
        var st = Math.round(Number(e.evAeroStage) || 0);
        var md = String(e.evAeroMode || "AUTO");
        var dfKg = Math.round(Number(e.evAeroDownforceKg) || 0);
        var drsOn = (Number(e.evAeroDrsActive) || 0) > 0.5;
        aeroTag.classList.remove("is-hidden", "is-aero-active", "is-aero-brk");
        if (st >= 4) {
          aeroTag.textContent = "BRK";
          aeroTag.classList.add("is-aero-brk");
        } else if (drsOn) {
          aeroTag.textContent = "DRS";
          aeroTag.classList.add("is-aero-active");
        } else if (st >= 3) {
          aeroTag.textContent = dfKg >= 10 ? ("MAX " + dfKg) : "AERO MAX";
          aeroTag.classList.add("is-aero-active");
        } else if (st >= 1) {
          aeroTag.textContent = dfKg >= 10 ? ("S1 " + dfKg) : "AERO S1";
          aeroTag.classList.add("is-aero-active");
        } else {
          aeroTag.textContent = md === "STOW" ? "AERO OFF" : "AERO 0";
        }
      } else {
        aeroTag.textContent = "";
        aeroTag.classList.add("is-hidden");
      }
    }

    // Ambient Temp & Odometer
    var tempEl = el("tempVal");
    if (tempEl && data.customModules && data.customModules.environmentData && data.customModules.environmentData.temperatureEnv) {
      var tObj = data.customModules.environmentData.temperatureEnv;
      var tv = Number(tObj.val);
      tempEl.textContent = (!isNaN(tv) && Math.abs(tv) < 99.9) ? (Math.round(tv) + (tObj.unit || "°C")) : "--°C";
    }
    var odoEl = el("odoVal");
    if (odoEl) {
      var odoM = Number(e.odometer) || 0;
      var odoDist = Math.min(999999, Math.round(odoM * (isImperial ? 0.0006215 : 0.001)));
      odoEl.textContent = odoDist + (isImperial ? " mi" : " km");
    }
  };
})();
