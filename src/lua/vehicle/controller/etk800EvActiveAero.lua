-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Adaptive Active Front & Rear Aero Controller
-- Drives multi-stage prop kinematics (4-bar rearward+upward swing-arm wing lift, lateral slide,
-- center flush lock, straight parallel corner endplates, rear diffuser Venturi flaps, ~3x front splitter + louvers)
-- and applies speed^2 aerodynamic downforce & airbrake drag at 2000 Hz.

local M = {}
M.type = "auxiliary"
M.defaultOrder = 560

local min = math.min
local max = math.max
local abs = math.abs
local sin = math.sin
local cos = math.cos
local asin = math.asin
local atan2 = math.atan2
local rad = math.rad
local deg = math.deg
local exp = math.exp
local clamp = clamp

local AERO_MODES = {
  auto     = { key = "auto",     name = "Auto (3-Stage)",       badge = "AUTO", order = 10 },
  stow     = { key = "stow",     name = "Stow (Closed)",        badge = "STOW", order = 20 },
  stage1   = { key = "stage1",   name = "Stage 1: Lift Only",   badge = "STG1", order = 30 },
  stage2   = { key = "stage2",   name = "Stage 2: Widen",       badge = "STG2", order = 35 },
  race     = { key = "race",     name = "Stage 3: Full Open",   badge = "STG3", order = 40 },
  airbrake = { key = "airbrake", name = "Airbrake Test",        badge = "BRK",  order = 50 },
}
local AERO_MODE_ORDER = { "auto", "stow", "stage1", "stage2", "race", "airbrake" }
local TRACK_AERO_MODE_NAMES = {
  auto     = "Auto (DRS + Airbrake)",
  stow     = "DRS Open (0 deg)",
  stage1   = "Low Drag (12 deg)",
  stage2   = "Balanced (18 deg)",
  race     = "Max Downforce (26 deg)",
  airbrake = "Airbrake (52 deg)",
}

-- Kinematic stroke constants matching assemble_active_aero_dae.py (meters / degrees)
local REAR_ARM_LEN = 0.172
local REAR_ARM_DZ0 = 0.02300
local REAR_ARM_THETA0 = asin(clamp(REAR_ARM_DZ0 / REAR_ARM_LEN, -0.95, 0.95))
local REAR_ARM_DALPHA_CRUISE = 66.0
local REAR_ARM_DALPHA_WIDEN = 78.0
local REAR_ARM_DALPHA_MAX = 86.0
local REAR_ARM_DALPHA_AIRBRAKE = 88.0
local REAR_SPREAD_MAX = 0.295
local REAR_CENTER_ELEV = 0.026
local REAR_WING_PIVOT_Y = 1.96754
local REAR_WING_PIVOT_Z = 0.97270
local REAR_FIN_L_REST = vec3(-0.5435, 2.05535, 0.984)
local REAR_FIN_R_REST = vec3(0.5435, 2.05535, 0.984)

local FRONT_DROP_MAX = 0.008
local FRONT_CENTER_DROP = 0.014
local FRONT_FWD_STROKE = 0.245
local FRONT_SPREAD_MAX = 0.100
local FRONT_SPLIT_PIVOT_Y = -2.350
local FRONT_SPLIT_PIVOT_Z = 0.171
local FRONT_FIN_L_REST = vec3(-0.831, -1.839, 0.1825)
local FRONT_FIN_R_REST = vec3(0.831, -1.839, 0.1825)
local FRONT_UFLAP_L_REST = vec3(-0.490, -2.045, 0.1835)
local FRONT_UFLAP_R_REST = vec3(0.490, -2.045, 0.1835)
local FRONT_ROD_LOWER_Y_REST = -2.445 + FRONT_FWD_STROKE
local FRONT_ROD_LOWER_Z_REST = 0.1790 + FRONT_DROP_MAX + FRONT_CENTER_DROP + 0.003
local FRONT_ROD_UPPER_Y = -2.172
local FRONT_ROD_UPPER_Z = 0.302
local FRONT_LOUVER_POP_MAX = 0.018

local MAX_FRONT_AXLE_FORCE_N = 26000
local MAX_REAR_AXLE_FORCE_N = 34000

local RACE_AERO_PROFILES = {
  race           = { up1 = 85.0, up2 = 120.0, up3 = 150.0, dn1 = 65.0, dn2 = 90.0, dn3 = 115.0, basePitchLo = 12.0, basePitchHi = 16.0, steerGain = 10.5, rearMinRatio = 1.06, uFlapStraight = 5.0, uFlapCornerAdd = 28.0, uFlapDump = 0.72, uFlapBias = 4.0, finCoef = 0.05, pitchRate = 250.0, brkThresh = 0.14, drsStraight = false },
  track_balanced = { up1 = 85.0, up2 = 120.0, up3 = 150.0, dn1 = 65.0, dn2 = 90.0, dn3 = 115.0, basePitchLo = 13.0, basePitchHi = 18.0, steerGain = 11.0, rearMinRatio = 1.06, uFlapStraight = 5.0, uFlapCornerAdd = 30.0, uFlapDump = 0.70, uFlapBias = 5.0, finCoef = 0.05, pitchRate = 270.0, brkThresh = 0.12, drsStraight = true  },
  track_corner   = { up1 = 80.0, up2 = 110.0, up3 = 135.0, dn1 = 60.0, dn2 = 85.0, dn3 = 105.0, basePitchLo = 15.0, basePitchHi = 20.0, steerGain = 12.0, rearMinRatio = 1.04, uFlapStraight = 8.0, uFlapCornerAdd = 32.0, uFlapDump = 0.66, uFlapBias = 6.0, finCoef = 0.04, pitchRate = 280.0, brkThresh = 0.12, drsStraight = false },
  track_straight = { up1 = 85.0, up2 = 120.0, up3 = 150.0, dn1 = 65.0, dn2 = 90.0, dn3 = 115.0, basePitchLo = 7.0,  basePitchHi = 10.0, steerGain = 16.0, rearMinRatio = 1.08, uFlapStraight = 2.0, uFlapCornerAdd = 32.0, uFlapDump = 0.76, uFlapBias = 4.0, finCoef = 0.06, pitchRate = 300.0, brkThresh = 0.10, drsStraight = true  },
}

-- Persistent preference across Ctrl+R reset() (matches etk800EvAirSuspension pattern)
local persistentPrefs = {
  aeroModeKey = "auto",
}

local AERO_PROP_FUNCS = {
  evAeroWingC = true,
  evAeroWingL = true,
  evAeroWingR = true,
  evAeroWingCar = true,
  evAeroWingHead = true,
  evAeroWingFinL = true,
  evAeroWingFinR = true,
  evAeroWingArmL = true,
  evAeroWingArmR = true,
  evAeroWingStrutL = true,
  evAeroWingStrutR = true,
  evAeroDiffR = true,
  evAeroSplitC = true,
  evAeroSplitL = true,
  evAeroSplitR = true,
  evAeroSplitFinL = true,
  evAeroSplitFinR = true,
  evAeroFrontFlapL = true,
  evAeroFrontFlapR = true,
  evAeroSplitMech = true,
  evAeroSplitRods = true,
  evAeroFlapCHi = true,
  evAeroFlapCLo = true,
  evAeroFlapLHi = true,
  evAeroFlapLLo = true,
  evAeroFlapRHi = true,
  evAeroFlapRLo = true,
  evTrackWingFlap = true,
}

local state = {
  rearWingInstalled = false,
  rearDiffuserInstalled = false,
  frontAeroInstalled = false,
  trackWingInstalled = false,
  trackFrontInstalled = false,
  trackDiffuserInstalled = false,
  frontSductInstalled = false,

  propsByFunc = {},
  nodes = {},
  restDistTaR7 = nil,
  restDistTwR7 = nil,
  restDistDaR7 = nil,
  restDistFaF18 = nil,
  hasRegisteredQuickAccess = false,

  -- Sequenced kinematic smoothers
  rArmDeg = 0,        -- 0 (stowed) .. 88 deg (4-bar rearward+upward swing)
  rSpread = 0,        -- 0 .. 1
  rCenter = 0,        -- 0 .. 1
  rFinFoldDeg = 270.0,-- 270 (stowed under wing) -> 180 -> 90 -> 0 (upright parallel vertical, outboard swing)
  rPitchDeg = 0,      -- 0 .. 48 deg (continuous adaptive AoA / airbrake)
  rDiffDeg = 0,      -- 0 .. 26 deg
  trackFlapDeg = 0,  -- 0 (DRS open) .. 26 (corner) .. 52 (airbrake)
  drsActive = false,

  fDrop = 0,
  fFwd = 0,
  fSpread = 0,
  fCenter = 0,
  fFinFoldDeg = 90.0,-- 90 (stowed flat inward) -> 0 (upright parallel vertical)
  fPitchDeg = 0,
  fUpperFlapL = 0,
  fUpperFlapR = 0,
  fFlapCDeg = 0,
  fFlapSDeg = 0,
  fSidePop = 0,

  -- Adaptive telemetry & 3-stage hysteresis filters
  pitchRelDeg = 0,
  brakeBlend = 0,
  cornerHoldTimer = 0,
  autoMechStage = 0,
  stageHoldTimer = 0,
  targetStage = 0,
  allowWeathervane = true,
  activePitchRate = 185.0,
  activeFinBase = 0.04,
  latGFilt = 0,
  steerFilt = 0,
  betaFilt = 0,
  yawFilt = 0,
  drsLockTimer = 0,
  drsStraightTimer = 0,
  trackCornerHoldTimer = 0,
  trackCornerPeakDeg = 16.0,
  streetCornerHoldTimer = 0,
  streetCornerPeakPitch = 0.0,

  -- Pre-computed fixed-step physics state
  claFront = 0,
  cdaFront = 0,
  claRearWing = 0,
  cdaRearWing = 0,
  claRearDiff = 0,
  cdaRearDiff = 0,
  finAlignCoef = 0,
  frontForceN = 0,
  rearWingForceN = 0,
  rearDiffForceN = 0,
  totalDownforceKg = 0,
  frontIntact = true,
  rearWingIntact = true,
  rearDiffIntact = true,
  trackWingIntact = true,
  trackFrontIntact = true,
  trackDiffIntact = true,
}

local function moveTowards(cur, tgt, rate, dt)
  if cur < tgt then
    return min(tgt, cur + rate * dt)
  elseif cur > tgt then
    return max(tgt, cur - rate * dt)
  end
  return cur
end

local function filterAsymmetric(cur, raw, tauUp, tauDn, dt)
  local tau = (raw >= cur) and tauUp or tauDn
  local alpha = clamp(1.0 - exp(-dt / max(tau, 0.01)), 0.01, 1.0)
  return cur + (raw - cur) * alpha
end

local function updateFilteredTelemetry(dt, latG, absSteer, betaDeg, yawReq)
  state.latGFilt = filterAsymmetric(state.latGFilt, latG, 0.12, 0.42, dt)
  state.steerFilt = filterAsymmetric(state.steerFilt, absSteer, 0.10, 0.38, dt)
  state.betaFilt = filterAsymmetric(state.betaFilt, betaDeg, 0.10, 0.45, dt)
  state.yawFilt = filterAsymmetric(state.yawFilt, yawReq, 0.08, 0.50, dt)
end

local function findNodeCid(name)
  if not v or not v.data or not v.data.nodes then
    return nil
  end
  for cid, nd in pairs(v.data.nodes) do
    if nd.name == name then
      return cid
    end
  end
  return nil
end

local function safeDistBetween(cidA, cidB)
  if not cidA or not cidB then
    return nil
  end
  local pa = obj:getNodePosition(cidA)
  local pb = obj:getNodePosition(cidB)
  if not pa or not pb then
    return nil
  end
  return (pa - pb):length()
end

local function discoverHardware()
  state.propsByFunc = {}
  if v and v.data and v.data.props then
    for _, prop in pairs(v.data.props) do
      if type(prop) == "table" and AERO_PROP_FUNCS[prop.func] then
        prop.translation = vec3(0, 0, 0)
        prop.rotation = vec3(0, 0, 0)
        prop.min = 0
        prop.max = 1
        prop.offset = 0
        prop.multiplier = 1
        state.propsByFunc[prop.func] = prop
        electrics.values[prop.func] = 1
      end
    end
  end

  local nodeNames = {
    "ta_ref", "tw_ref", "da_ref", "fa_ref",
    "r7", "r7ll", "r7rr", "r4ll", "r4rr",
    "t3l", "t3", "t3r",
    "fs1l", "fs1r", "f18", "f18l", "f18r", "f11ll", "f11rr", "f13ll", "f13rr"
  }
  state.nodes = {}
  for _, nname in ipairs(nodeNames) do
    state.nodes[nname] = findNodeCid(nname)
  end

  state.restDistTaR7 = safeDistBetween(state.nodes.ta_ref, state.nodes.r7)
  state.restDistTwR7 = safeDistBetween(state.nodes.tw_ref, state.nodes.r7)
  state.restDistDaR7 = safeDistBetween(state.nodes.da_ref, state.nodes.r7)
  state.restDistFaF18 = safeDistBetween(state.nodes.fa_ref, state.nodes.f18)

  state.rearWingIntact = state.rearWingInstalled and (state.propsByFunc.evAeroWingL ~= nil or state.nodes.t3 ~= nil)
  state.rearDiffIntact = state.rearDiffuserInstalled and (state.nodes.da_ref ~= nil or state.nodes.r7 ~= nil)
  state.frontIntact = state.frontAeroInstalled and (state.nodes.fa_ref ~= nil or state.nodes.f18 ~= nil)
  state.trackWingIntact = state.trackWingInstalled and (state.propsByFunc.evTrackWingFlap ~= nil or state.nodes.t3 ~= nil)
  state.trackDiffIntact = state.trackDiffuserInstalled and (state.nodes.da_ref ~= nil or state.nodes.r7 ~= nil)
  state.trackFrontIntact = state.trackFrontInstalled and (state.nodes.fa_ref ~= nil or state.nodes.f18 ~= nil)
end

local function setPropTransform(funcName, dxCar, dyCar, dzCar, rxCarDeg, ryCarDeg, rzCarDeg, hidden)
  local prop = state.propsByFunc[funcName]
  if not prop then
    return
  end
  electrics.values[funcName] = 1
  if prop.translation then
    prop.translation:set(dxCar, dzCar, dyCar)
  end
  if prop.rotation then
    prop.rotation:set(rad(rxCarDeg), rad(ryCarDeg), rad(rzCarDeg))
  end
  if hidden ~= nil then
    prop.hidden = hidden and true or false
  end
end

local function getDriveModeKey()
  local dm = controller.getController("driveModes")
  if dm and dm.getCurrentMode then
    local mode = dm.getCurrentMode()
    if mode and mode.key then
      return mode.key
    end
  end
  return "comfort"
end

local function readBrakePedal()
  local hydBrake = clamp(electrics.values.brake or 0, 0, 1)
  local mainCtrl = controller.mainController
  local switched = mainCtrl and mainCtrl.isArcadeSwitched or false
  local rawBrake = electrics.values.brakeOverride or clamp(input.brake or 0, 0, 1)
  if switched and electrics.values.throttleOverride == nil and electrics.values.brakeOverride == nil then
    rawBrake = clamp(input.throttle or 0, 0, 1)
  end
  return max(hydBrake, clamp(rawBrake or 0, 0, 1))
end

local function computeAdaptiveTargets(dt)
  local dMode = getDriveModeKey()
  local rProf = RACE_AERO_PROFILES[dMode]
  local isRace = (rProf ~= nil)
  state.allowWeathervane = (dMode ~= "off" and dMode ~= "track_off")
  state.activePitchRate = isRace and rProf.pitchRate or 185.0
  state.activeFinBase = isRace and rProf.finCoef or 0.04

  local modeKey = persistentPrefs.aeroModeKey
  if modeKey == "stow" then
    return {
      stage = 0, deploy = 0.0,
      rArmDeg = 0.0, rSpread = 0.0, rCenter = 0.0, rFinUpright = false, rPitchDeg = 0.0, rDiffDeg = 0.0,
      fFwd = 0.0, fSpread = 0.0, fCenter = 0.0, fFinUpright = false, fPitchDeg = 0.0,
      fUFlapL = 0.0, fUFlapR = 0.0, fFlapCDeg = 0.0, fFlapSDeg = 0.0, fPop = 0.0,
    }
  elseif modeKey == "stage1" then
    return {
      stage = 1, deploy = 1.0,
      rArmDeg = REAR_ARM_DALPHA_CRUISE, rSpread = 0.0, rCenter = 0.0, rFinUpright = false, rPitchDeg = 0.0, rDiffDeg = 8.0,
      fFwd = 0.48, fSpread = 0.0, fCenter = 0.0, fFinUpright = false, fPitchDeg = 0.0,
      fUFlapL = 0.0, fUFlapR = 0.0, fFlapCDeg = 15.0, fFlapSDeg = 12.0, fPop = 0.28,
    }
  elseif modeKey == "stage2" then
    return {
      stage = 2, deploy = 1.0,
      rArmDeg = REAR_ARM_DALPHA_WIDEN, rSpread = 1.0, rCenter = 1.0, rFinUpright = true, rPitchDeg = 14.0, rDiffDeg = 12.0,
      fFwd = 0.94, fSpread = 1.0, fCenter = 1.0, fFinUpright = false, fPitchDeg = 0.0,
      fUFlapL = 22.0, fUFlapR = 22.0, fFlapCDeg = 26.0, fFlapSDeg = 24.0, fPop = 0.56,
    }
  elseif modeKey == "race" then
    return {
      stage = 3, deploy = 1.0,
      rArmDeg = REAR_ARM_DALPHA_MAX, rSpread = 1.0, rCenter = 1.0, rFinUpright = true, rPitchDeg = 22.0, rDiffDeg = 16.0,
      fFwd = 1.0, fSpread = 1.0, fCenter = 1.0, fFinUpright = true, fPitchDeg = 0.0,
      fUFlapL = 36.0, fUFlapR = 36.0, fFlapCDeg = 40.0, fFlapSDeg = 42.0, fPop = 1.0,
    }
  elseif modeKey == "airbrake" then
    return {
      stage = 4, deploy = 1.0,
      rArmDeg = REAR_ARM_DALPHA_AIRBRAKE, rSpread = 1.0, rCenter = 1.0, rFinUpright = true, rPitchDeg = 46.0, rDiffDeg = 24.0,
      fFwd = 1.0, fSpread = 1.0, fCenter = 1.0, fFinUpright = true, fPitchDeg = 1.5,
      fUFlapL = 38.0, fUFlapR = 38.0, fFlapCDeg = 52.0, fFlapSDeg = 50.0, fPop = 1.22,
    }
  end

  -- Launch Control Active Aero: immediately deploy Stage 3 full-width low-drag launch stance during staging & launch
  local launchState = electrics.values.evLaunchControl or 0
  if launchState >= 1 then
    state.autoMechStage = 3
    state.stageHoldTimer = 2.5
    state.brakeBlend = moveTowards(state.brakeBlend, 0.0, 6.0, dt)
    return {
      stage = 3, deploy = 1.0,
      rArmDeg = REAR_ARM_DALPHA_MAX, rSpread = 1.0, rCenter = 1.0, rFinUpright = true, rPitchDeg = 7.0, rDiffDeg = 10.0,
      fFwd = 1.0, fSpread = 1.0, fCenter = 1.0, fFinUpright = true, fPitchDeg = 0.0,
      fUFlapL = 2.0, fUFlapR = 2.0, fFlapCDeg = 18.0, fFlapSDeg = 16.0, fPop = 0.45,
    }
  end

  -- Eco & Comfort stay cleanly stowed at all speeds (consistent with 110 km/h cap)
  if dMode == "eco" or dMode == "comfort" then
    state.autoMechStage = 0
    state.stageHoldTimer = 0.0
    state.brakeBlend = moveTowards(state.brakeBlend, 0.0, 4.0, dt)
    return {
      stage = 0, deploy = 0.0,
      rArmDeg = 0.0, rSpread = 0.0, rCenter = 0.0, rFinUpright = false, rPitchDeg = 0.0, rDiffDeg = 0.0,
      fFwd = 0.0, fSpread = 0.0, fCenter = 0.0, fFinUpright = false, fPitchDeg = 0.0,
      fUFlapL = 0.0, fUFlapR = 0.0, fFlapCDeg = 0.0, fFlapSDeg = 0.0, fPop = 0.0,
    }
  end

  -- Auto mode telemetry
  local vel = obj:getVelocity()
  local dirFwd = obj:getDirectionVector()
  local dirUp = obj:getDirectionVectorUp()
  local dirRight = (dirFwd and dirUp) and dirFwd:cross(dirUp) or nil

  local vFwd = (vel and dirFwd) and vel:dot(dirFwd) or 0
  local speed = abs(electrics.values.airspeed or electrics.values.wheelspeed or vFwd or 0)
  local speedKmh = speed * 3.6
  local vLat = (vel and dirRight) and vel:dot(dirRight) or 0
  local betaDeg = (speedKmh >= 35 and vFwd > 5.0) and deg(abs(atan2(vLat, max(vFwd, 5.0)))) or 0.0

  local velMag = vel and vel:length() or 0
  local velUnitZ = (velMag > 3.0) and (vel.z / velMag) or 0.0
  local rawPitchRelDeg = dirFwd and deg(asin(clamp(dirFwd.z - velUnitZ, -0.5, 0.5))) or 0.0
  local alphaFilt = 1.0 - exp(-dt / 0.12)
  state.pitchRelDeg = state.pitchRelDeg + (rawPitchRelDeg - state.pitchRelDeg) * clamp(alphaFilt, 0.02, 1.0)

  local brake = readBrakePedal()
  local yawReq = clamp(electrics.values.yawControlRequestReduceOversteer or 0, 0, 1)
  local latG = abs((sensors and sensors.gx2) or 0)
  local steerInput = electrics.values.steering_input or 0
  local absSteer = abs(steerInput)
  updateFilteredTelemetry(dt, latG, absSteer, betaDeg, yawReq)
  local fLatG = state.latGFilt
  local fSteer = state.steerFilt
  local fBeta = state.betaFilt
  local fYaw = state.yawFilt

  -- Smooth continuous airbrake blend above 55 km/h (75 km/h & >0.25 brake in Track Straight)
  local brkThresh = (dMode == "track_straight") and 0.25 or (isRace and rProf.brkThresh or 0.20)
  local brkMinKmh = (dMode == "track_straight") and 75.0 or 55.0
  local rawBrk = 0.0
  if dMode ~= "gravel" and speedKmh >= brkMinKmh and brake > brkThresh then
    rawBrk = (dMode == "track_straight") and 1.0 or clamp((brake - brkThresh) / (0.82 - brkThresh), 0.0, 1.0)
  end
  local brkUpRate = isRace and 7.5 or 5.5
  local brkDnRate = isRace and 3.2 or 2.8
  if rawBrk > state.brakeBlend then
    state.brakeBlend = moveTowards(state.brakeBlend, rawBrk, brkUpRate, dt)
  else
    state.brakeBlend = moveTowards(state.brakeBlend, rawBrk, brkDnRate, dt)
  end

  if latG >= 2.4 and speedKmh >= 55.0 then
    state.cornerHoldTimer = 0.75
  else
    state.cornerHoldTimer = max(0.0, state.cornerHoldTimer - dt)
  end

  -- 3-Stage Mechanical Hysteresis State Machine (stowed cleanly at 0 km/h in all modes)
  -- Stage 0: Closed | Stage 1: Lift Only | Stage 2: Widen | Stage 3: Full Open
  if speedKmh < 1.0 then
    state.autoMechStage = 0
    state.stageHoldTimer = 0.0
  else
    state.stageHoldTimer = max(0.0, state.stageHoldTimer - dt)
    local isSport = (dMode == "sport" or isRace)
    local isOff = (dMode == "off" or dMode == "track_off")
    local isGravel = (dMode == "gravel")
    local up1 = isRace and rProf.up1 or (isSport and 100.0 or (isOff and 115.0 or 90.0))
    local up2 = isRace and rProf.up2 or (isSport and 140.0 or (isOff and 160.0 or 999.0))
    local up3 = isRace and rProf.up3 or (isSport and 175.0 or (isOff and 200.0 or 999.0))
    local dn1 = isRace and rProf.dn1 or (isSport and 75.0 or (isOff and 90.0 or 70.0))
    local dn2 = isRace and rProf.dn2 or (isSport and 105.0 or (isOff and 125.0 or 999.0))
    local dn3 = isRace and rProf.dn3 or (isSport and 140.0 or (isOff and 165.0 or 999.0))
    local cornerHighLoad = (dMode == "track_corner") and speedKmh >= 90.0 and fLatG >= 3.2
    local stg = state.autoMechStage
    local steppedUp = false

    -- Hysteresis step UP (latches minimum 2.0s hold timer so opening never oscillates shut)
    if stg < 1 then
      if cornerHighLoad or speedKmh >= up1 or (not isGravel and state.brakeBlend > 0.25) then
        stg = 1
        steppedUp = true
      end
    end
    if stg == 1 and not isGravel then
      if cornerHighLoad or speedKmh >= up2 or (speedKmh >= 75.0 and (fLatG >= 3.8 or fBeta >= 4.5)) then
        stg = 2
        steppedUp = true
      end
    end
    if stg == 2 and not isGravel then
      local sportTurnTrigger = isSport and speedKmh >= (isRace and 90.0 or 145.0) and (fSteer > 0.10 or fLatG >= 3.0)
      if cornerHighLoad or speedKmh >= up3 or sportTurnTrigger or fYaw > 0.35 then
        stg = 3
        steppedUp = true
      end
    end

    if steppedUp then
      state.stageHoldTimer = 2.0
    elseif state.stageHoldTimer <= 0.0 and state.brakeBlend < 0.08 and state.cornerHoldTimer <= 0.0 then
      -- Hysteresis step DOWN (distinct lower thresholds)
      if stg == 3 then
        if speedKmh < dn3 and fLatG < 2.2 and fBeta < 3.0 and (not isSport or fSteer < 0.06) then
          stg = 2
          state.stageHoldTimer = 1.2
        end
      elseif stg == 2 then
        if speedKmh < dn2 and fLatG < 2.0 and fBeta < 2.5 then
          stg = 1
          state.stageHoldTimer = 1.2
        end
      elseif stg == 1 then
        if speedKmh < dn1 and fLatG < 1.8 and fBeta < 2.2 then
          stg = 0
        end
      end
    end
    if isGravel and stg > 1 then
      stg = 1
    end
    state.autoMechStage = stg
  end

  local mechStg = state.autoMechStage
  if mechStg == 0 then
    return {
      stage = 0, deploy = 0.0,
      rArmDeg = 0.0, rSpread = 0.0, rCenter = 0.0, rFinUpright = false, rPitchDeg = 0.0, rDiffDeg = 0.0,
      fFwd = 0.0, fSpread = 0.0, fCenter = 0.0, fFinUpright = false, fPitchDeg = 0.0,
      fUFlapL = 0.0, fUFlapR = 0.0, fFlapCDeg = 0.0, fFlapSDeg = 0.0, fPop = 0.0,
    }
  end

  -- Independent continuous Rear Spoiler Angle + Cornering/Yaw Stability + Safe CoP Floor + Braking Airbrake
  local speedNorm = clamp((speedKmh - 55.0) / 225.0, 0.0, 1.0)
  local basePitch
  if dMode == "gravel" then
    basePitch = 3.5 + 5.5 * speedNorm
  elseif isRace then
    basePitch = rProf.basePitchLo + (rProf.basePitchHi - rProf.basePitchLo) * speedNorm
  elseif dMode == "sport" then
    basePitch = 6.0 + 9.5 * speedNorm
  elseif dMode == "off" or dMode == "track_off" then
    basePitch = 4.0 + 7.5 * speedNorm
  else
    basePitch = 4.0 + 8.0 * speedNorm
  end

  local steerBoost = (isRace and speedKmh >= 50.0) and (clamp((fSteer - 0.05) / 0.26, 0.0, 1.0) * (rProf.steerGain * 0.72)) or 0.0
  local cornerBoost = (speedKmh >= 45.0) and (clamp((fLatG - 1.5) / 7.5, 0.0, 1.0) * 9.5) or 0.0
  local alignBoost = (speedKmh >= 40.0) and (clamp((fBeta - 1.6) / 6.0, 0.0, 1.0) * 11.0 + fYaw * 10.0) or 0.0

  local pitchTrim = 0.0
  if speedKmh >= 65.0 then
    if state.pitchRelDeg > 0.35 then
      pitchTrim = -(state.pitchRelDeg - 0.35) * 4.0
    elseif state.pitchRelDeg < -0.50 then
      pitchTrim = (-state.pitchRelDeg - 0.50) * 3.5
    end
  end

  local drivePitch = clamp(basePitch + steerBoost + cornerBoost + alignBoost + pitchTrim, 4.0, 28.0)
  if state.frontIntact and state.claFront > 0.25 and (isRace or speedKmh >= 130.0) then
    local targetRatio = isRace and rProf.rearMinRatio or 1.06
    if isRace and rProf.drsStraight and fSteer < 0.045 and fLatG < 1.3 and fBeta < 1.3 and state.brakeBlend < 0.04 then
      targetRatio = 1.04
    end
    local reqWingRaw = state.claFront * targetRatio - state.claRearDiff
    local reqAoaN = clamp((reqWingRaw / 1.08 - 0.45) / 1.65, 0.0, 1.0)
    local minBalancedPitch = deg(asin(clamp(reqAoaN * sin(rad(28.0)), 0.0, 0.95)))
    drivePitch = max(drivePitch, clamp(minBalancedPitch, 4.0, 28.0))
  end

  if drivePitch >= state.streetCornerPeakPitch - 0.4 then
    state.streetCornerPeakPitch = drivePitch
    state.streetCornerHoldTimer = 0.40
  elseif state.streetCornerHoldTimer > 0 then
    state.streetCornerHoldTimer = max(0.0, state.streetCornerHoldTimer - dt)
    drivePitch = max(drivePitch, state.streetCornerPeakPitch)
  else
    state.streetCornerPeakPitch = moveTowards(state.streetCornerPeakPitch, drivePitch, 18.0, dt)
    drivePitch = state.streetCornerPeakPitch
  end

  local finalPitch = (mechStg == 1) and (46.0 * state.brakeBlend) or (drivePitch + (46.0 - drivePitch) * state.brakeBlend)

  local rArmDeg, rSpread, rCenter, rFinUpright, fFwd, fSpread, fCenter, fFinUpright
  if mechStg == 1 then
    -- Stage 1: Lift Only (narrow folded stance)
    rArmDeg = REAR_ARM_DALPHA_CRUISE
    rSpread = 0.0
    rCenter = 0.0
    rFinUpright = false
    fFwd = 0.48
    fSpread = 0.0
    fCenter = 0.0
    fFinUpright = false
  elseif mechStg == 2 then
    -- Stage 2: Widen (center flush lock + side panels extended, upright rear fins + adaptive rear AoA)
    rArmDeg = REAR_ARM_DALPHA_WIDEN
    rSpread = 1.0
    rCenter = 1.0
    rFinUpright = true
    fFwd = 0.94
    fSpread = 1.0
    fCenter = 1.0
    fFinUpright = false
  else
    -- Stage 3: Full Open (max rearward/upward wing + max front extension + upright 215 mm front/rear endplates)
    rArmDeg = (state.brakeBlend >= 0.35) and REAR_ARM_DALPHA_AIRBRAKE or REAR_ARM_DALPHA_MAX
    rSpread = 1.0
    rCenter = 1.0
    rFinUpright = true
    fFwd = 1.0
    fSpread = 1.0
    fCenter = 1.0
    fFinUpright = true
  end

  local demand = clamp(0.35 * speedNorm + 0.45 * clamp(fLatG / 8.5, 0.0, 1.0) + 0.55 * clamp(fBeta / 8.0, 0.0, 1.0), 0.0, 1.0)

  -- Dynamic active front upper wing flaps: low-drag straight + corner bite + stability dump only on real braking/oversteer
  local stabDump = clamp(state.brakeBlend * 0.90 + clamp((fBeta - 3.2) / 5.5, 0.0, 1.0) * 0.85 + clamp((fYaw - 0.12) / 0.88, 0.0, 1.0) * 0.90, 0.0, 1.0)
  local cornerDemand = max(clamp((fSteer - 0.04) / 0.26, 0.0, 1.0), clamp((fLatG - 1.4) / 7.5, 0.0, 1.0))
  local uFlapBase = 0.0
  local uFlapBiasL, uFlapBiasR = 0.0, 0.0
  if mechStg == 2 then
    local dumpK = isRace and rProf.uFlapDump or 0.80
    uFlapBase = clamp((6.0 + 18.0 * max(cornerDemand, demand * 0.6)) * (1.0 - dumpK * stabDump), 4.0, 24.0)
  elseif mechStg >= 3 then
    if isRace then
      local rawU = rProf.uFlapStraight + rProf.uFlapCornerAdd * cornerDemand
      local floorDeg = (rProf.drsStraight and cornerDemand < 0.05) and 2.0 or 4.0
      uFlapBase = clamp(rawU * (1.0 - rProf.uFlapDump * stabDump), floorDeg, 38.0)
      if stabDump < 0.25 and speedKmh >= 80.0 and fSteer > 0.05 then
        local steerMag = clamp((fSteer - 0.05) / 0.30, 0.0, 1.0)
        local biasDeg = rProf.uFlapBias * (1.0 - stabDump) * steerMag
        if steerInput < 0 then
          uFlapBiasL = biasDeg
        else
          uFlapBiasR = biasDeg
        end
      end
    else
      uFlapBase = clamp((8.0 + 24.0 * cornerDemand) * (1.0 - 0.82 * stabDump), 4.0, 34.0)
      if stabDump < 0.25 and speedKmh >= 100.0 and fSteer > 0.05 then
        local steerMag = clamp((fSteer - 0.05) / 0.30, 0.0, 1.0)
        local biasDeg = 4.0 * (1.0 - stabDump) * steerMag
        if steerInput < 0 then
          uFlapBiasL = biasDeg
        else
          uFlapBiasR = biasDeg
        end
      end
    end
  end
  local finalUFlapL = clamp(uFlapBase + uFlapBiasL, 0.0, 38.0)
  local finalUFlapR = clamp(uFlapBase + uFlapBiasR, 0.0, 38.0)

  local fFlapBase = (mechStg == 1) and (15.0 + 5.0 * speedNorm) or ((mechStg == 2) and (24.0 + 8.0 * max(speedNorm, demand)) or (32.0 + 10.0 * max(speedNorm, demand)))
  local finalFlapCDeg = clamp(fFlapBase + (54.0 - fFlapBase) * state.brakeBlend, 14.0, 54.0)
  local finalFlapSDeg = clamp(fFlapBase + (50.0 - fFlapBase) * state.brakeBlend, 12.0, 50.0)
  local finalPop = (mechStg == 1) and 0.30 or ((mechStg == 2) and 0.62 or clamp(1.0 + 0.22 * state.brakeBlend, 0.90, 1.22))
  local finalDiffDeg = (mechStg == 1) and 8.0 or ((mechStg == 2) and (12.0 + 6.0 * state.brakeBlend) or clamp(16.0 + 8.0 * state.brakeBlend, 14.0, 24.0))
  local finalFPitch = 0.0

  local stageOut = (mechStg >= 1 and state.brakeBlend >= 0.35) and 4 or mechStg
  return {
    stage = stageOut, deploy = 1.0,
    rArmDeg = rArmDeg, rSpread = rSpread, rCenter = rCenter, rFinUpright = rFinUpright, rPitchDeg = finalPitch, rDiffDeg = finalDiffDeg,
    fFwd = fFwd, fSpread = fSpread, fCenter = fCenter, fFinUpright = fFinUpright, fPitchDeg = finalFPitch,
    fUFlapL = finalUFlapL, fUFlapR = finalUFlapR,
    fFlapCDeg = finalFlapCDeg, fFlapSDeg = finalFlapSDeg, fPop = finalPop,
  }
end

local function updateRearSequencing(tgt, dt)
  local tgtArmDeg = tgt.rArmDeg
  local tgtSpread = tgt.rSpread or 0.0
  local tgtCenter = tgt.rCenter or 0.0
  local tgtFinFoldDeg = (tgt.deploy > 0.5 and tgt.rFinUpright) and 0.0 or 270.0
  local tgtPitchDeg = (tgt.deploy > 0.5) and tgt.rPitchDeg or 0.0
  local tgtDiffDeg = (tgt.deploy > 0.5) and tgt.rDiffDeg or 0.0

  local armNorm = clamp(state.rArmDeg / REAR_ARM_DALPHA_CRUISE, 0.0, 1.2)

  -- Strict non-overlapping hydraulic sequencing (arm: 95 deg/s, spread: 1.6/s, finFold: 340 deg/s outboard swing 270->0, pitch: 32-55/180 deg/s)
  if tgtFinFoldDeg > 135.0 then
    if abs(state.rPitchDeg) <= 0.5 then
      state.rFinFoldDeg = moveTowards(state.rFinFoldDeg, 270.0, 340.0, dt)
    end
  elseif state.rSpread >= 0.92 and abs(state.rPitchDeg) <= 0.5 then
    state.rFinFoldDeg = moveTowards(state.rFinFoldDeg, 0.0, 340.0, dt)
  end

  if tgtSpread < 0.05 then
    if state.rFinFoldDeg >= 269.0 and abs(state.rPitchDeg) <= 0.5 then
      state.rSpread = moveTowards(state.rSpread, 0.0, 1.6, dt)
      state.rCenter = moveTowards(state.rCenter, 0.0, 1.8, dt)
    end
  elseif armNorm >= 0.85 and abs(state.rPitchDeg) <= 0.5 then
    state.rSpread = moveTowards(state.rSpread, tgtSpread, 1.6, dt)
    state.rCenter = moveTowards(state.rCenter, tgtCenter, 1.8, dt)
  end

  local spreadMatches = abs(state.rSpread - tgtSpread) <= 0.02 and abs(state.rCenter - tgtCenter) <= 0.02
  local finMatches = abs(state.rFinFoldDeg - tgtFinFoldDeg) <= 0.5
  local mechReadyForPitch = spreadMatches and finMatches
  if tgt.deploy < 0.5 or not mechReadyForPitch then
    state.rPitchDeg = moveTowards(state.rPitchDeg, 0.0, 140.0, dt)
  elseif armNorm >= 0.85 then
    if tgtPitchDeg <= 0.5 or abs(tgtPitchDeg - state.rPitchDeg) >= 0.50 then
      local pRate
      if tgtPitchDeg > 29.0 then
        pRate = 180.0
      elseif state.rPitchDeg > 29.0 then
        pRate = 90.0
      elseif tgtPitchDeg > state.rPitchDeg then
        pRate = 55.0
      else
        pRate = 32.0
      end
      state.rPitchDeg = moveTowards(state.rPitchDeg, tgtPitchDeg, pRate, dt)
    end
  end

  if tgtArmDeg > state.rArmDeg then
    state.rArmDeg = moveTowards(state.rArmDeg, tgtArmDeg, 95.0, dt)
  elseif tgt.deploy < 0.5 then
    if state.rSpread <= 0.02 and state.rCenter <= 0.02 and abs(state.rPitchDeg) <= 0.5 and state.rFinFoldDeg >= 269.0 then
      state.rArmDeg = moveTowards(state.rArmDeg, 0.0, 95.0, dt)
    end
  else
    state.rArmDeg = moveTowards(state.rArmDeg, tgtArmDeg, 95.0, dt)
  end

  state.rDiffDeg = moveTowards(state.rDiffDeg, tgtDiffDeg, 95.0, dt)
end

local function updateFrontSequencing(tgt, dt)
  local tgtDrop = tgt.deploy
  local tgtFwd = (tgt.deploy > 0.5) and tgt.fFwd or 0.0
  local tgtSpread = (tgt.deploy > 0.5) and (tgt.fSpread or 0.0) or 0.0
  local tgtCenter = (tgt.deploy > 0.5) and (tgt.fCenter or 0.0) or 0.0
  local tgtFinFoldDeg = (tgt.deploy > 0.5 and tgt.fFinUpright) and 0.0 or 90.0
  local tgtPitchDeg = (tgt.deploy > 0.5) and tgt.fPitchDeg or 0.0
  local tgtUFlapL = (tgt.deploy > 0.5) and (tgt.fUFlapL or 0.0) or 0.0
  local tgtUFlapR = (tgt.deploy > 0.5) and (tgt.fUFlapR or 0.0) or 0.0
  local tgtFlapCDeg = (tgt.deploy > 0.5) and tgt.fFlapCDeg or 0.0
  local tgtFlapSDeg = (tgt.deploy > 0.5) and tgt.fFlapSDeg or 0.0
  local tgtPop = (tgt.deploy > 0.5) and tgt.fPop or 0.0

  -- Active front upper wing flaps only open once splitter has cleared apron & widened; flatten FIRST before retracting!
  local canPitchUFlaps = (state.fFwd >= 0.85 and state.fSpread >= 0.78 and state.fDrop >= 0.70)
  if not canPitchUFlaps or (tgtUFlapL <= 0.5 and tgtUFlapR <= 0.5) then
    state.fUpperFlapL = moveTowards(state.fUpperFlapL, 0.0, 220.0, dt)
    state.fUpperFlapR = moveTowards(state.fUpperFlapR, 0.0, 220.0, dt)
  else
    local rateL = (tgtUFlapL >= state.fUpperFlapL) and 120.0 or 65.0
    local rateR = (tgtUFlapR >= state.fUpperFlapR) and 120.0 or 65.0
    state.fUpperFlapL = moveTowards(state.fUpperFlapL, tgtUFlapL, rateL, dt)
    state.fUpperFlapR = moveTowards(state.fUpperFlapR, tgtUFlapR, rateR, dt)
  end
  local uFlapsFlat = (state.fUpperFlapL <= 1.0 and state.fUpperFlapR <= 1.0)

  -- Single-axis interlock on upright front endplates: pitch only non-zero when fFinFoldDeg <= 1.0, fold only when pitch <= 0.5!
  if tgtFinFoldDeg > 45.0 then
    if abs(state.fPitchDeg) <= 0.5 then
      state.fFinFoldDeg = moveTowards(state.fFinFoldDeg, 90.0, 320.0, dt)
    end
  elseif state.fSpread >= 0.75 and state.fFwd >= 0.85 then
    state.fFinFoldDeg = moveTowards(state.fFinFoldDeg, 0.0, 260.0, dt)
  end

  if tgtSpread < 0.05 then
    if state.fFinFoldDeg >= 78.0 and uFlapsFlat then
      state.fSpread = moveTowards(state.fSpread, 0.0, 2.5, dt)
      state.fCenter = moveTowards(state.fCenter, 0.0, 2.8, dt)
    end
  elseif state.fDrop >= 0.65 then
    state.fSpread = moveTowards(state.fSpread, tgtSpread, 2.5, dt)
    state.fCenter = moveTowards(state.fCenter, tgtCenter, 2.8, dt)
  end

  if tgtFwd < state.fFwd then
    if state.fFinFoldDeg >= 78.0 and uFlapsFlat then
      state.fFwd = moveTowards(state.fFwd, tgtFwd, 2.6, dt)
    elseif tgtFwd >= 0.85 and uFlapsFlat then
      state.fFwd = moveTowards(state.fFwd, tgtFwd, 2.6, dt)
    end
  elseif state.fDrop >= 0.65 then
    state.fFwd = moveTowards(state.fFwd, tgtFwd, 2.4, dt)
  end

  if tgtDrop > state.fDrop then
    state.fDrop = moveTowards(state.fDrop, tgtDrop, 2.8, dt)
  elseif state.fFwd <= 0.05 and state.fSpread <= 0.05 and state.fCenter <= 0.05 and uFlapsFlat then
    state.fDrop = moveTowards(state.fDrop, 0.0, 2.4, dt)
  end

  if tgtPitchDeg > 0.1 and state.fFinFoldDeg > 1.0 then
    state.fPitchDeg = moveTowards(state.fPitchDeg, 0.0, 24.0, dt)
  else
    state.fPitchDeg = moveTowards(state.fPitchDeg, tgtPitchDeg, 24.0, dt)
  end
  state.fFlapCDeg = moveTowards(state.fFlapCDeg, tgtFlapCDeg, 160.0, dt)
  state.fFlapSDeg = moveTowards(state.fFlapSDeg, tgtFlapSDeg, 160.0, dt)
  state.fSidePop = moveTowards(state.fSidePop, tgtPop, 3.0, dt)
end

local function applyRearProps()
  local alpha = REAR_ARM_THETA0 + rad(state.rArmDeg)
  local dyRear = REAR_ARM_LEN * (cos(REAR_ARM_THETA0) - cos(alpha))
  local dzRear = REAR_ARM_LEN * (sin(alpha) - sin(REAR_ARM_THETA0))
  local spreadM = state.rSpread * REAR_SPREAD_MAX
  local centerDzM = -(1.0 - state.rCenter) * REAR_CENTER_ELEV
  local pitchDeg = state.rPitchDeg
  local pitchRad = rad(pitchDeg)

  local cp, sp = cos(pitchRad), sin(pitchRad)
  local dyC = -centerDzM * sp
  local dzC = centerDzM * cp

  setPropTransform("evAeroWingC", 0.0, dyRear + dyC, dzRear + dzC, pitchDeg, 0.0, 0.0)
  setPropTransform("evAeroWingL", -spreadM, dyRear, dzRear, pitchDeg, 0.0, 0.0)
  setPropTransform("evAeroWingR", spreadM, dyRear, dzRear, pitchDeg, 0.0, 0.0)
  setPropTransform("evAeroWingCar", 0.0, dyRear, dzRear, pitchDeg, 0.0, 0.0)
  setPropTransform("evAeroWingHead", 0.0, dyRear, dzRear, 0.0, 0.0, 0.0)

  -- Already-upright parallel vertical endplates: NEVER mix rx and ry simultaneously!
  local finFoldDeg = state.rFinFoldDeg
  for _, spec in ipairs({
    { func = "evAeroWingFinL", rest = REAR_FIN_L_REST, sx = -1.0 },
    { func = "evAeroWingFinR", rest = REAR_FIN_R_REST, sx = 1.0 },
  }) do
    if finFoldDeg >= 269.5 and abs(pitchDeg) > 0.5 then
      local vy = spec.rest.y - REAR_WING_PIVOT_Y
      local vz = spec.rest.z - REAR_WING_PIVOT_Z
      local pyRot = REAR_WING_PIVOT_Y + (vy * cp - vz * sp)
      local pzRot = REAR_WING_PIVOT_Z + (vy * sp + vz * cp)
      local dx = spec.sx * spreadM
      local dy = (pyRot - spec.rest.y) + dyRear
      local dz = (pzRot - spec.rest.z) + dzRear
      setPropTransform(spec.func, dx, dy, dz, 0.0, spec.sx * finFoldDeg, -spec.sx * pitchDeg)
    elseif finFoldDeg > 0.5 then
      local dx = spec.sx * spreadM
      setPropTransform(spec.func, dx, dyRear, dzRear, 0.0, spec.sx * finFoldDeg, 0.0)
    else
      local vy = spec.rest.y - REAR_WING_PIVOT_Y
      local vz = spec.rest.z - REAR_WING_PIVOT_Z
      local pyRot = REAR_WING_PIVOT_Y + (vy * cp - vz * sp)
      local pzRot = REAR_WING_PIVOT_Z + (vy * sp + vz * cp)
      local dx = spec.sx * spreadM
      local dy = (pyRot - spec.rest.y) + dyRear
      local dz = (pzRot - spec.rest.z) + dzRear
      setPropTransform(spec.func, dx, dy, dz, pitchDeg, 0.0, 0.0)
    end
  end

  -- Parallel 4-bar swing arms pivoted at floor clevises (rotate -rArmDeg around +X -> upward & rearward)
  setPropTransform("evAeroWingArmL", 0.0, 0.0, 0.0, -state.rArmDeg, 0.0, 0.0)
  setPropTransform("evAeroWingArmR", 0.0, 0.0, 0.0, -state.rArmDeg, 0.0, 0.0)
  setPropTransform("evAeroWingStrutL", 0.0, 0.0, 0.0, -state.rArmDeg, 0.0, 0.0)
  setPropTransform("evAeroWingStrutR", 0.0, 0.0, 0.0, -state.rArmDeg, 0.0, 0.0)

  -- Rear Active Diffuser Flaps drop downward around +X hinge
  setPropTransform("evAeroDiffR", 0.0, 0.0, 0.0, -state.rDiffDeg, 0.0, 0.0)
end

local function applyFrontProps()
  local dropLrM = state.fDrop * FRONT_DROP_MAX
  local dropCM = dropLrM + state.fCenter * FRONT_CENTER_DROP
  local fwdM = state.fFwd * FRONT_FWD_STROKE
  local spreadM = state.fSpread * FRONT_SPREAD_MAX
  local pitchDeg = state.fPitchDeg
  local pitchRad = rad(pitchDeg)
  local cp, sp = cos(pitchRad), sin(pitchRad)

  setPropTransform("evAeroSplitC", 0.0, -fwdM, -dropCM, pitchDeg, 0.0, 0.0)
  setPropTransform("evAeroSplitL", -spreadM, -fwdM, -dropLrM, pitchDeg, 0.0, 0.0)
  setPropTransform("evAeroSplitR", spreadM, -fwdM, -dropLrM, pitchDeg, 0.0, 0.0)
  setPropTransform("evAeroSplitMech", 0.0, -fwdM, -dropLrM, 0.0, 0.0, 0.0)

  -- Already-upright parallel front vertical endplates: strict single-axis rotation!
  local finFoldDeg = state.fFinFoldDeg
  for _, spec in ipairs({
    { func = "evAeroSplitFinL", rest = FRONT_FIN_L_REST, sx = -1.0 },
    { func = "evAeroSplitFinR", rest = FRONT_FIN_R_REST, sx = 1.0 },
  }) do
    if finFoldDeg > 0.5 then
      local dx = spec.sx * spreadM
      setPropTransform(spec.func, dx, -fwdM, -dropLrM, 0.0, -spec.sx * finFoldDeg, 0.0)
    else
      local vy = spec.rest.y - FRONT_SPLIT_PIVOT_Y
      local vz = spec.rest.z - FRONT_SPLIT_PIVOT_Z
      local pyRot = FRONT_SPLIT_PIVOT_Y + (vy * cp - vz * sp)
      local pzRot = FRONT_SPLIT_PIVOT_Z + (vy * sp + vz * cp)
      local dx = spec.sx * spreadM
      local dy = (pyRot - spec.rest.y) - fwdM
      local dz = (pzRot - spec.rest.z) - dropLrM
      setPropTransform(spec.func, dx, dy, dz, pitchDeg, 0.0, 0.0)
    end
  end

  -- Deployable adjustable front upper wing flaps ride on L/R splitter blades and pitch around local +X hinge
  for _, spec in ipairs({
    { func = "evAeroFrontFlapL", rest = FRONT_UFLAP_L_REST, sx = -1.0, udeg = state.fUpperFlapL },
    { func = "evAeroFrontFlapR", rest = FRONT_UFLAP_R_REST, sx = 1.0,  udeg = state.fUpperFlapR },
  }) do
    local vy = spec.rest.y - FRONT_SPLIT_PIVOT_Y
    local vz = spec.rest.z - FRONT_SPLIT_PIVOT_Z
    local pyRot = FRONT_SPLIT_PIVOT_Y + (vy * cp - vz * sp)
    local pzRot = FRONT_SPLIT_PIVOT_Z + (vy * sp + vz * cp)
    local dx = spec.sx * spreadM
    local dy = (pyRot - spec.rest.y) - fwdM
    local dz = (pzRot - spec.rest.z) - dropLrM
    setPropTransform(spec.func, dx, dy, dz, pitchDeg + spec.udeg, 0.0, 0.0)
  end

  local rodsVisible = state.fFwd >= 0.62 and state.fDrop >= 0.70
  if rodsVisible then
    local pLowY0 = FRONT_ROD_LOWER_Y_REST - FRONT_SPLIT_PIVOT_Y
    local pLowZ0 = FRONT_ROD_LOWER_Z_REST - FRONT_SPLIT_PIVOT_Z
    local lowY = FRONT_SPLIT_PIVOT_Y + (pLowY0 * cp - pLowZ0 * sp) - fwdM
    local lowZ = FRONT_SPLIT_PIVOT_Z + (pLowY0 * sp + pLowZ0 * cp) - dropCM
    local refAngle = atan2(0.182 - FRONT_ROD_UPPER_Z, -2.445 - FRONT_ROD_UPPER_Y)
    local curAngle = atan2(lowZ - FRONT_ROD_UPPER_Z, lowY - FRONT_ROD_UPPER_Y)
    local rodTiltDeg = deg(curAngle - refAngle)
    setPropTransform("evAeroSplitRods", 0.0, 0.0, 0.0, rodTiltDeg, 0.0, 0.0, false)
  else
    setPropTransform("evAeroSplitRods", 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true)
  end

  setPropTransform("evAeroFlapCHi", 0.0, 0.0, 0.0, -state.fFlapCDeg, 0.0, 0.0)
  setPropTransform("evAeroFlapCLo", 0.0, 0.0, 0.0, -state.fFlapCDeg, 0.0, 0.0)

  local popM = state.fSidePop * FRONT_LOUVER_POP_MAX
  setPropTransform("evAeroFlapLHi", 0.0, -popM, 0.0, -state.fFlapSDeg, 0.0, 0.0)
  setPropTransform("evAeroFlapLLo", 0.0, -popM, 0.0, -state.fFlapSDeg, 0.0, 0.0)
  setPropTransform("evAeroFlapRHi", 0.0, -popM, 0.0, -state.fFlapSDeg, 0.0, 0.0)
  setPropTransform("evAeroFlapRLo", 0.0, -popM, 0.0, -state.fFlapSDeg, 0.0, 0.0)
end

local function updateAeroCoefficients()
  local trunkOpen = (electrics.values.trunk or 0) > 0.12
  if state.rearWingInstalled then
    local detached = false
    if state.restDistTaR7 then
      local curD = safeDistBetween(state.nodes.ta_ref, state.nodes.r7)
      if curD and abs(curD - state.restDistTaR7) > 0.45 and not trunkOpen then
        detached = true
      end
    end
    state.rearWingIntact = not detached and not trunkOpen
  else
    state.rearWingIntact = false
  end

  if state.rearDiffuserInstalled then
    local detached = false
    if state.restDistDaR7 then
      local curD = safeDistBetween(state.nodes.da_ref, state.nodes.r7)
      if curD and abs(curD - state.restDistDaR7) > 0.35 then
        detached = true
      end
    end
    state.rearDiffIntact = not detached
  else
    state.rearDiffIntact = false
  end

  if state.frontAeroInstalled then
    local detached = false
    if state.restDistFaF18 then
      local curD = safeDistBetween(state.nodes.fa_ref, state.nodes.f18)
      if curD and abs(curD - state.restDistFaF18) > 0.35 then
        detached = true
      end
    end
    state.frontIntact = not detached
  else
    state.frontIntact = false
  end

  local aeroInstalled = state.rearWingInstalled or state.rearDiffuserInstalled or state.frontAeroInstalled
  local trackInstalled = state.trackWingInstalled or state.trackFrontInstalled or state.trackDiffuserInstalled

  if state.trackWingInstalled then
    local detached = false
    if state.restDistTwR7 then
      local curD = safeDistBetween(state.nodes.tw_ref, state.nodes.r7)
      if curD and abs(curD - state.restDistTwR7) > 0.45 and not trunkOpen then
        detached = true
      end
    end
    state.trackWingIntact = not detached and not trunkOpen
  else
    state.trackWingIntact = false
  end

  if state.trackDiffuserInstalled then
    local detached = false
    if state.restDistDaR7 then
      local curD = safeDistBetween(state.nodes.da_ref, state.nodes.r7)
      if curD and abs(curD - state.restDistDaR7) > 0.35 then
        detached = true
      end
    end
    state.trackDiffIntact = not detached
  else
    state.trackDiffIntact = false
  end

  if state.trackFrontInstalled then
    local detached = false
    if state.restDistFaF18 then
      local curD = safeDistBetween(state.nodes.fa_ref, state.nodes.f18)
      if curD and abs(curD - state.restDistFaF18) > 0.35 then
        detached = true
      end
    end
    state.trackFrontIntact = not detached
  else
    state.trackFrontIntact = false
  end

  -- 1. Rear Wing aerodynamic ClA / CdA (street transforming wing OR motorsport Track Cup swan-neck DRS+Airbrake)
  local rawClaWing, rawCdaWing = 0.0, 0.0
  if state.rearWingInstalled then
    if state.rearWingIntact then
      local extN = clamp(state.rArmDeg / REAR_ARM_DALPHA_CRUISE, 0.0, 1.15)
      local finUprightN = 1.0 - clamp(state.rFinFoldDeg / 270.0, 0.0, 1.0)
      local areaFactor = clamp(extN, 0.0, 1.08) * (0.64 + 0.26 * state.rSpread + 0.10 * state.rCenter)
      local pitchRad = rad(clamp(state.rPitchDeg, 0.0, 48.0))
      local sin28 = sin(rad(28.0))
      if state.rPitchDeg <= 28.0 then
        local aoaN = clamp(sin(pitchRad) / sin28, 0.0, 1.05)
        rawClaWing = areaFactor * (0.45 + 1.65 * aoaN) * (0.92 + 0.08 * finUprightN)
        rawCdaWing = areaFactor * (0.040 + 0.185 * aoaN)
      else
        local brkBlend = clamp((state.rPitchDeg - 28.0) / 18.0, 0.0, 1.0)
        rawClaWing = areaFactor * (2.10 + 0.25 * brkBlend) * (0.92 + 0.08 * finUprightN)
        rawCdaWing = areaFactor * (0.225 + 1.100 * brkBlend)
      end
      if state.rArmDeg < 2.0 then
        rawCdaWing = -0.008
      end
    end
    state.claRearWing = rawClaWing
    state.cdaRearWing = rawCdaWing
    state.finAlignCoef = (state.rearWingIntact and state.rArmDeg > 35.0 and state.rFinFoldDeg < 15.0) and (state.activeFinBase or 0.04) or 0.0
  elseif state.trackWingInstalled then
    if state.trackWingIntact then
      if state.trackFlapDeg <= 26.0 then
        local flapN = clamp(state.trackFlapDeg / 26.0, 0.0, 1.0)
        rawClaWing = 0.90 + 0.10 + 1.45 * flapN
        rawCdaWing = 0.095 + 0.135 * flapN
      else
        local brkN = clamp((state.trackFlapDeg - 26.0) / 26.0, 0.0, 1.0)
        rawClaWing = 2.45 + 0.25 * brkN
        rawCdaWing = 0.230 + 0.950 * brkN
      end
      state.claRearWing = rawClaWing
      state.cdaRearWing = rawCdaWing
      state.finAlignCoef = 0.06
    else
      state.claRearWing = 0.0
      state.cdaRearWing = 0.0
      state.finAlignCoef = 0.0
    end
  else
    state.claRearWing = 0.0
    state.cdaRearWing = 0.0
    state.finAlignCoef = 0.0
  end

  -- 2. Rear Diffuser aerodynamic ClA / CdA (active street diffuser OR 5-channel ground-effect track diffuser)
  local rawClaDiff, rawCdaDiff = 0.0, 0.0
  if state.rearDiffuserInstalled then
    if state.rearDiffIntact then
      local dNorm = clamp(state.rDiffDeg / 16.0, 0.0, 1.6)
      if state.rDiffDeg <= 16.0 then
        rawClaDiff = 0.10 + 0.58 * dNorm
        rawCdaDiff = 0.014 + 0.048 * dNorm
      else
        local dBrk = clamp((state.rDiffDeg - 16.0) / 8.0, 0.0, 1.0)
        rawClaDiff = 0.68 + 0.10 * dBrk
        rawCdaDiff = 0.062 + 0.080 * dBrk
      end
    end
    state.claRearDiff = rawClaDiff
    state.cdaRearDiff = rawCdaDiff
  elseif state.trackDiffuserInstalled then
    if state.trackDiffIntact then
      local rearMm = electrics.values.evAirHeightRearMm or 0
      local geGain = clamp(1.0 - (rearMm * 0.006), 0.65, 1.14)
      rawClaDiff = 1.25 * geGain
      rawCdaDiff = 0.068
    end
    state.claRearDiff = rawClaDiff
    state.cdaRearDiff = rawCdaDiff
  else
    state.claRearDiff = 0.0
    state.cdaRearDiff = 0.0
  end

  -- 3. Front Aero (active splitter OR motorsport track splitter + dual canards + S-Duct)
  local rawClaF, rawCdaF = 0.0, 0.0
  if state.frontAeroInstalled then
    if state.frontIntact then
      local fDeploy = clamp(state.fFwd, 0.0, 1.0) * clamp(state.fDrop, 0.0, 1.0)
      local fWidth = 0.72 + 0.20 * state.fSpread + 0.08 * state.fCenter
      local fFinUpright = 0.90 + 0.10 * (1.0 - clamp(state.fFinFoldDeg / 90.0, 0.0, 1.0))
      local fLouver = clamp(state.fFlapSDeg / 42.0, 0.0, 1.25)
      local uFlapAvg = 0.5 * (state.fUpperFlapL + state.fUpperFlapR)
      local uFlapCla = 0.84 * clamp(uFlapAvg / 36.0, 0.0, 1.10)
      local baseCla = 0.14 + fDeploy * fWidth * fFinUpright * (0.68 + 0.96 * clamp(state.fFwd, 0.0, 1.0)) + 0.18 * min(fLouver, 1.0) + uFlapCla
      rawClaF = min(baseCla, 2.65)
      if fDeploy < 0.05 and fLouver < 0.05 then
        rawCdaF = -0.015
      else
        local louverBrk = clamp((state.fFlapCDeg - 40.0) / 12.0, 0.0, 1.0)
        rawCdaF = fDeploy * (0.060 + 0.115 * clamp(state.fFwd, 0.0, 1.0)) + 0.055 * clamp(uFlapAvg / 36.0, 0.0, 1.1) + 0.200 * louverBrk
      end
    end
    state.claFront = rawClaF
    state.cdaFront = rawCdaF
  elseif state.trackFrontInstalled then
    if state.trackFrontIntact then
      local rakeMm = electrics.values.evAirRakeMm or 8
      local rakeGain = clamp(1.0 + (rakeMm - 8.0) * 0.008, 0.92, 1.12)
      local sductBonusCla = state.frontSductInstalled and 0.30 or 0.0
      local sductBonusCda = state.frontSductInstalled and 0.012 or 0.0
      rawClaF = (2.95 * rakeGain) + sductBonusCla
      rawCdaF = 0.135 + sductBonusCda
    end
    state.claFront = rawClaF
    state.cdaFront = rawCdaF
  else
    state.claFront = 0.0
    state.cdaFront = 0.0
  end
  local _unusedCheck = aeroInstalled or trackInstalled
end

local function getAeroModeLabel(modeKey)
  if state.trackWingInstalled and not state.rearWingInstalled and TRACK_AERO_MODE_NAMES[modeKey] then
    return TRACK_AERO_MODE_NAMES[modeKey]
  end
  local m = AERO_MODES[modeKey] or AERO_MODES.auto
  return m.name
end

local function cycleAeroMode()
  local curKey = persistentPrefs.aeroModeKey
  local idx = 1
  for i, k in ipairs(AERO_MODE_ORDER) do
    if k == curKey then
      idx = i
      break
    end
  end
  local nextKey = AERO_MODE_ORDER[(idx % #AERO_MODE_ORDER) + 1]
  persistentPrefs.aeroModeKey = nextKey
  local prefix = (state.trackWingInstalled and not state.rearWingInstalled) and "Track Aero: " or "Active Aero: "
  guihooks.trigger("Message", {
    msg = prefix .. getAeroModeLabel(nextKey),
    ttl = 3,
    category = "etk800_ev_aero",
    icon = "directions_car"
  })
end

local function setAeroMode(modeKey)
  if AERO_MODES[modeKey] then
    persistentPrefs.aeroModeKey = modeKey
    local prefix = (state.trackWingInstalled and not state.rearWingInstalled) and "Track Aero: " or "Active Aero: "
    guihooks.trigger("Message", {
      msg = prefix .. getAeroModeLabel(modeKey),
      ttl = 3,
      category = "etk800_ev_aero",
      icon = "directions_car"
    })
  end
end

local function registerQuickAccessMenu()
  if state.hasRegisteredQuickAccess or not core_quickAccess then
    return
  end
  state.hasRegisteredQuickAccess = true

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/",
    generator = function(entries)
      local hasAero = state.rearWingInstalled or state.rearDiffuserInstalled or state.frontAeroInstalled or state.trackWingInstalled or state.trackFrontInstalled or state.trackDiffuserInstalled
      if not hasAero then
        return
      end
      table.insert(entries, {
        title = (state.trackWingInstalled and not state.rearWingInstalled) and "Track Aero (DRS)" or "Active Aero",
        priority = 44,
        icon = "directions_car",
        ["goto"] = "/etk800_ev_activeaero/",
        originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_aero" }
      })
    end
  })

  core_quickAccess.addEntry({
    level = "/etk800_ev_activeaero/",
    generator = function(entries)
      for idx, key in ipairs(AERO_MODE_ORDER) do
        local entry = {
          title = "Aero: " .. getAeroModeLabel(key),
          icon = "directions_car",
          priority = idx * 10,
          originalActionInfo = { level = "/etk800_ev_activeaero/", uniqueID = "etk800_ev_aero_item_" .. key },
          onSelect = function()
            setAeroMode(key)
            return { "reload" }
          end
        }
        if persistentPrefs.aeroModeKey == key then
          entry.color = "#ff6600"
        end
        table.insert(entries, entry)
      end
    end
  })
end

local function applyDistributedForce(nodeList, vecForce)
  local count = 0
  for _, cid in pairs(nodeList) do
    if cid then
      count = count + 1
    end
  end
  if count > 0 then
    local perNode = vecForce / count
    for _, cid in pairs(nodeList) do
      if cid then
        obj:applyForceVector(cid, perNode)
      end
    end
  end
end

local function updatePhysicsStep(dt)
  local installed = state.rearWingInstalled or state.rearDiffuserInstalled or state.frontAeroInstalled or state.trackWingInstalled or state.trackFrontInstalled or state.trackDiffuserInstalled
  if not installed then
    return
  end

  local vel = obj:getVelocity()
  local dirFwd = obj:getDirectionVector()
  local dirUp = obj:getDirectionVectorUp()
  if not vel or not dirFwd or not dirUp or dirUp.z <= 0.25 then
    state.frontForceN = 0
    state.rearWingForceN = 0
    state.rearDiffForceN = 0
    state.totalDownforceKg = 0
    return
  end

  local vFwd = vel:dot(dirFwd)
  if vFwd ~= vFwd or vFwd <= 5.0 or vFwd > 250.0 then
    state.frontForceN = 0
    state.rearWingForceN = 0
    state.rearDiffForceN = 0
    state.totalDownforceKg = 0
    return
  end

  local rho = 1.225 * (obj:getRelativeAirDensity() or 1.0)
  if rho ~= rho or rho <= 0 then
    state.frontForceN = 0
    state.rearWingForceN = 0
    state.rearDiffForceN = 0
    state.totalDownforceKg = 0
    return
  end
  local q = 0.5 * rho * vFwd * vFwd

  -- 1. Front Aero Force (distributed across 8 rigid front strut-tower & bumper-rail nodes)
  local dfF = clamp(q * state.claFront, 0, MAX_FRONT_AXLE_FORCE_N)
  local dragF = clamp(q * state.cdaFront, -400, MAX_FRONT_AXLE_FORCE_N)
  if dfF > 1 or abs(dragF) > 1 then
    local fVec = (-dirUp * dfF) - (dirFwd * dragF)
    applyDistributedForce({
      state.nodes.fs1l, state.nodes.fs1r,
      state.nodes.f18l, state.nodes.f18r,
      state.nodes.f11ll, state.nodes.f11rr,
      state.nodes.f13ll, state.nodes.f13rr,
    }, fVec)
  end

  -- 2. Rear Wing + Diffuser Forces (capped combined rear force, diffuser applied directly to chassis rails)
  local rawDfRW = q * state.claRearWing
  local rawDfRD = q * state.claRearDiff
  local totalDfR = rawDfRW + rawDfRD
  if totalDfR > MAX_REAR_AXLE_FORCE_N and totalDfR > 1e-3 then
    local scaleCap = MAX_REAR_AXLE_FORCE_N / totalDfR
    rawDfRW = rawDfRW * scaleCap
    rawDfRD = rawDfRD * scaleCap
  end
  local dfRW = max(0, rawDfRW)
  local dfRD = max(0, rawDfRD)
  local dragRW = clamp(q * state.cdaRearWing, -300, MAX_REAR_AXLE_FORCE_N)
  local dragRD = clamp(q * state.cdaRearDiff, -200, MAX_REAR_AXLE_FORCE_N)

  if dfRW > 1 or abs(dragRW) > 1 then
    local rwVec = (-dirUp * dfRW) - (dirFwd * dragRW)
    applyDistributedForce({
      state.nodes.t3l, state.nodes.t3r,
      state.nodes.r4ll, state.nodes.r4rr,
    }, rwVec)
  end
  if dfRD > 1 or abs(dragRD) > 1 then
    local rdVec = (-dirUp * dfRD) - (dirFwd * dragRD)
    applyDistributedForce({
      state.nodes.r4ll, state.nodes.r4rr,
      state.nodes.r7ll, state.nodes.r7rr,
    }, rdVec)
  end

  -- 3. Upright parallel vertical-endplate weathervane + yaw-rate damping side-force
  if state.allowWeathervane and state.finAlignCoef > 0.01 and vFwd > 16.0 then
    local dirRight = dirFwd:cross(dirUp)
    local vLat = vel:dot(dirRight)
    local _, _, yawAV = obj:getRollPitchYawAngularVelocity()
    local vLatRear = vLat - (yawAV or 0) * 1.15
    local sinBetaRear = clamp(vLatRear / max(vFwd, 16.0), -0.40, 0.40)
    if abs(sinBetaRear) > 0.018 then
      local effSin = (sinBetaRear > 0) and (sinBetaRear - 0.018) or (sinBetaRear + 0.018)
      local fAlignLat = clamp(q * state.finAlignCoef * effSin, -5500, 5500)
      if abs(fAlignLat) > 1 then
        applyDistributedForce({
          state.nodes.t3l, state.nodes.t3r,
          state.nodes.r4ll, state.nodes.r4rr,
        }, -dirRight * fAlignLat)
      end
    end
  end

  state.frontForceN = dfF
  state.rearWingForceN = dfRW
  state.rearDiffForceN = dfRD
  state.totalDownforceKg = math.floor(((dfF + dfRW + dfRD) / 9.81) + 0.5)
end

local function updateTrackAero(dt, skipBrakeBlendUpdate)
  local dMode = getDriveModeKey()
  local rProf = RACE_AERO_PROFILES[dMode]
  local isRace = (rProf ~= nil)
  state.allowWeathervane = (dMode ~= "off" and dMode ~= "track_off")

  local vel = obj:getVelocity()
  local dirFwd = obj:getDirectionVector()
  local vFwd = (vel and dirFwd) and vel:dot(dirFwd) or 0
  local speed = abs(electrics.values.airspeed or electrics.values.wheelspeed or vFwd or 0)
  local speedKmh = speed * 3.6
  local latG = abs((sensors and sensors.gx2) or 0)
  local absSteer = abs(electrics.values.steering_input or 0)
  local rawBrake = readBrakePedal()
  local rawThrottle = electrics.values.throttleOverride or clamp(input.throttle or 0, 0, 1)
  local yawReq = clamp(electrics.values.yawControlRequestReduceOversteer or 0, 0, 1)

  if not skipBrakeBlendUpdate then
    updateFilteredTelemetry(dt, latG, absSteer, 0.0, yawReq)
    local brkThresh = isRace and rProf.brkThresh or 0.14
    local rawBrk = 0.0
    if speedKmh >= 55.0 and rawBrake > brkThresh then
      rawBrk = clamp((rawBrake - brkThresh) / (0.82 - brkThresh), 0.0, 1.0)
    end
    if rawBrk > state.brakeBlend then
      state.brakeBlend = moveTowards(state.brakeBlend, rawBrk, 9.0, dt)
    else
      state.brakeBlend = moveTowards(state.brakeBlend, rawBrk, 3.5, dt)
    end
  end

  local modeKey = persistentPrefs.aeroModeKey
  local targetFlapDeg = 18.0
  local stageOut = 3
  local drsActive = false

  if modeKey == "stow" then
    targetFlapDeg = 0.0
    stageOut = 0
    drsActive = true
  elseif modeKey == "stage1" then
    targetFlapDeg = 12.0
    stageOut = 1
  elseif modeKey == "stage2" then
    targetFlapDeg = 18.0
    stageOut = 2
  elseif modeKey == "race" then
    targetFlapDeg = 26.0
    stageOut = 3
  elseif modeKey == "airbrake" then
    targetFlapDeg = 52.0
    stageOut = 4
  else
    local isStraightDrs = (dMode == "track_straight")
    local isBalancedDrs = (dMode == "track_balanced")
    local canUseDrs = isStraightDrs or isBalancedDrs
    local drsOpenDeg = isStraightDrs and 0.0 or 6.0
    local openMinKmh = isStraightDrs and 125.0 or 180.0
    local closeMinKmh = isStraightDrs and 110.0 or 165.0
    local closeSteer = isStraightDrs and 0.065 or 0.045
    local closeLatG = isStraightDrs and 2.2 or 1.6
    local openSteer = isStraightDrs and 0.035 or 0.025
    local openLatG = isStraightDrs and 1.15 or 0.90
    local openThrottle = isStraightDrs and 0.60 or 0.85
    local confirmSec = isStraightDrs and 0.25 or 0.35
    local lockSec = isStraightDrs and 0.65 or 0.90

    local launchState = electrics.values.evLaunchControl or 0
    local brkActive = (dMode == "track_straight") and (speedKmh > 75.0 and rawBrake > 0.25) or (state.brakeBlend > 0.08)
    if launchState >= 1 then
      targetFlapDeg = 0.0
      stageOut = 1
      drsActive = true
      state.drsLockTimer = 0.0
      state.drsStraightTimer = 0.0
      state.trackCornerPeakDeg = 0.0
      state.trackCornerHoldTimer = 0.0
    elseif speedKmh < 5.0 then
      targetFlapDeg = 0.0
      stageOut = 0
      drsActive = false
      state.drsLockTimer = 0.0
      state.drsStraightTimer = 0.0
      state.trackCornerPeakDeg = 0.0
      state.trackCornerHoldTimer = 0.0
    elseif brkActive then
      targetFlapDeg = 26.0 + (52.0 - 26.0) * max(state.brakeBlend, (dMode == "track_straight" and speedKmh > 75.0 and rawBrake > 0.25) and 0.88 or 0.0)
      stageOut = 4
      drsActive = false
      state.drsLockTimer = lockSec
      state.drsStraightTimer = 0.0
      state.trackCornerPeakDeg = 26.0
      state.trackCornerHoldTimer = 0.45
    else
      if canUseDrs and state.drsActive then
        if speedKmh >= closeMinKmh and absSteer < closeSteer and latG < closeLatG and yawReq < 0.12 and rawThrottle > 0.45 then
          drsActive = true
        else
          drsActive = false
          state.drsLockTimer = lockSec
          state.drsStraightTimer = 0.0
        end
      elseif canUseDrs then
        if absSteer >= closeSteer or latG >= closeLatG or yawReq >= 0.10 then
          state.drsLockTimer = max(state.drsLockTimer, lockSec * 0.75)
          state.drsStraightTimer = 0.0
        else
          state.drsLockTimer = max(0.0, state.drsLockTimer - dt)
          if state.drsLockTimer <= 0 and speedKmh >= openMinKmh and state.steerFilt < openSteer and state.latGFilt < openLatG and state.yawFilt < 0.06 and rawThrottle > openThrottle then
            state.drsStraightTimer = state.drsStraightTimer + dt
            if state.drsStraightTimer >= confirmSec then
              drsActive = true
            end
          else
            state.drsStraightTimer = max(0.0, state.drsStraightTimer - dt * 2.0)
          end
        end
      else
        state.drsLockTimer = lockSec * 0.5
        state.drsStraightTimer = 0.0
      end

      if drsActive then
        targetFlapDeg = drsOpenDeg
        stageOut = isStraightDrs and 1 or 2
      else
        local rawCornerDeg = 16.0 + clamp(state.latGFilt * 0.72 + state.steerFilt * 14.0 + state.yawFilt * 6.0, 0.0, 10.0)
        if rawCornerDeg >= state.trackCornerPeakDeg - 0.50 then
          state.trackCornerPeakDeg = rawCornerDeg
          state.trackCornerHoldTimer = 0.40
        elseif state.trackCornerHoldTimer > 0 then
          state.trackCornerHoldTimer = max(0.0, state.trackCornerHoldTimer - dt)
        else
          state.trackCornerPeakDeg = moveTowards(state.trackCornerPeakDeg, rawCornerDeg, 16.0, dt)
        end
        targetFlapDeg = state.trackCornerPeakDeg
        stageOut = 3
      end
    end
  end

  if modeKey ~= "auto" then
    state.trackFlapDeg = moveTowards(state.trackFlapDeg, targetFlapDeg, 180.0, dt)
  elseif stageOut ~= 3 or abs(targetFlapDeg - state.trackFlapDeg) >= 0.50 then
    local flapRate
    if stageOut == 4 then
      flapRate = (targetFlapDeg >= state.trackFlapDeg) and 260.0 or 110.0
    elseif targetFlapDeg > state.trackFlapDeg + 6.0 then
      flapRate = 145.0
    elseif targetFlapDeg > state.trackFlapDeg then
      flapRate = 65.0
    elseif state.trackFlapDeg > 27.0 then
      flapRate = 110.0
    elseif drsActive then
      flapRate = 55.0
    else
      flapRate = 32.0
    end
    state.trackFlapDeg = moveTowards(state.trackFlapDeg, targetFlapDeg, flapRate, dt)
  end
  state.drsActive = drsActive
  setPropTransform("evTrackWingFlap", 0.0, 0.0, 0.0, state.trackFlapDeg, 0.0, 0.0)
  return stageOut
end

local function updateGFX(dt)
  local hasStreetAero = state.rearWingInstalled or state.rearDiffuserInstalled or state.frontAeroInstalled
  local hasTrackAero = state.trackWingInstalled or state.trackFrontInstalled or state.trackDiffuserInstalled
  local installed = hasStreetAero or hasTrackAero
  electrics.values.evAeroInstalled = installed and 1 or 0
  electrics.values.evAeroTrackMode = hasTrackAero and 1 or 0
  if not installed then
    electrics.values.evAeroStage = 0
    electrics.values.evAeroMode = "NONE"
    electrics.values.evAeroDownforceKg = 0
    electrics.values.evAeroDrsActive = 0
    electrics.values.evAeroRearPitchDeg = 0
    electrics.values.evAeroFrontForceKg = 0
    electrics.values.evAeroRearForceKg = 0
    return
  end

  local stageOut = 0
  state.drsActive = false
  if hasStreetAero then
    local tgt = computeAdaptiveTargets(dt)
    state.targetStage = tgt.stage
    stageOut = tgt.stage

    updateRearSequencing(tgt, dt)
    updateFrontSequencing(tgt, dt)

    applyRearProps()
    applyFrontProps()

    local dMode = getDriveModeKey()
    local rProf = RACE_AERO_PROFILES[dMode]
    local speed = abs(electrics.values.airspeed or electrics.values.wheelspeed or 0)
    local absSteer = abs(electrics.values.steering_input or 0)
    local latG = abs((sensors and sensors.gx2) or 0)
    local drsSpeedKmh = (dMode == "track_straight") and 125.0 or 180.0
    if rProf and rProf.drsStraight and speed * 3.6 >= drsSpeedKmh and absSteer < 0.05 and latG < 1.3 and state.brakeBlend < 0.04 and persistentPrefs.aeroModeKey == "auto" then
      state.drsActive = true
    end
  end

  if hasTrackAero then
    local trackStage = updateTrackAero(dt, hasStreetAero)
    if not hasStreetAero then
      stageOut = trackStage
      state.targetStage = trackStage
    end
  end

  updateAeroCoefficients()

  local modeMeta = AERO_MODES[persistentPrefs.aeroModeKey] or AERO_MODES.auto
  electrics.values.evAeroStage = stageOut
  electrics.values.evAeroMode = modeMeta.badge
  electrics.values.evAeroDownforceKg = state.totalDownforceKg
  electrics.values.evAeroDrsActive = state.drsActive and 1 or 0
  electrics.values.evAeroRearPitchDeg = math.floor((hasTrackAero and state.trackFlapDeg or state.rPitchDeg) * 10 + 0.5) * 0.1
  electrics.values.evAeroFrontForceKg = math.floor((state.frontForceN / 9.81) + 0.5)
  electrics.values.evAeroRearForceKg = math.floor(((state.rearWingForceN + state.rearDiffForceN) / 9.81) + 0.5)
end

local function reset()
  state.cornerHoldTimer = 0
  state.stageHoldTimer = 0
  state.autoMechStage = 0
  state.brakeBlend = 0
  state.pitchRelDeg = 0
  state.latGFilt = 0
  state.steerFilt = 0
  state.betaFilt = 0
  state.yawFilt = 0
  state.drsLockTimer = 0
  state.drsStraightTimer = 0
  state.trackCornerHoldTimer = 0
  state.trackCornerPeakDeg = 16.0
  state.streetCornerHoldTimer = 0
  state.streetCornerPeakPitch = 0.0
  state.activePitchRate = 185.0
  state.activeFinBase = 0.04
  state.frontForceN = 0
  state.rearWingForceN = 0
  state.rearDiffForceN = 0
  state.totalDownforceKg = 0
  state.rArmDeg = 0
  state.rSpread = 0
  state.rCenter = 0
  state.rFinFoldDeg = 270.0
  state.rPitchDeg = 0
  state.rDiffDeg = 0
  state.trackFlapDeg = 0
  state.drsActive = false
  state.fDrop = 0
  state.fFwd = 0
  state.fSpread = 0
  state.fCenter = 0
  state.fFinFoldDeg = 90.0
  state.fPitchDeg = 0
  state.fUpperFlapL = 0
  state.fUpperFlapR = 0
  state.fFlapCDeg = 0
  state.fFlapSDeg = 0
  state.fSidePop = 0

  discoverHardware()
  applyRearProps()
  applyFrontProps()
  if state.trackWingInstalled then
    setPropTransform("evTrackWingFlap", 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
  end
  updateAeroCoefficients()
end

local function init(jbeamData)
  local aeroCfg = (v and v.data and v.data.etk800EvActiveAero) or jbeamData or {}
  state.rearWingInstalled = aeroCfg.rearWingInstalled and true or false
  state.rearDiffuserInstalled = aeroCfg.rearDiffuserInstalled and true or false
  state.frontAeroInstalled = aeroCfg.frontAeroInstalled and true or false
  state.trackWingInstalled = aeroCfg.trackWingInstalled and true or false
  state.trackFrontInstalled = aeroCfg.trackFrontInstalled and true or false
  state.trackDiffuserInstalled = aeroCfg.trackDiffuserInstalled and true or false
  state.frontSductInstalled = aeroCfg.frontSductInstalled and true or false

  reset()
  registerQuickAccessMenu()
end

local function serialize()
  return { aeroModeKey = persistentPrefs.aeroModeKey }
end

local function deserialize(data)
  if data and data.aeroModeKey and AERO_MODES[data.aeroModeKey] then
    persistentPrefs.aeroModeKey = data.aeroModeKey
  end
end

M.init = init
M.reset = reset
M.updateGFX = updateGFX
M.update = updatePhysicsStep
M.serialize = serialize
M.deserialize = deserialize
M.cycleAeroMode = cycleAeroMode
M.setAeroMode = setAeroMode
M.getRearKinematics = function()
  return {
    rArmDeg = state.rArmDeg,
    rSpread = state.rSpread,
    rCenter = state.rCenter,
    rFinFoldDeg = state.rFinFoldDeg,
    rPitchDeg = state.rPitchDeg,
  }
end

return M
