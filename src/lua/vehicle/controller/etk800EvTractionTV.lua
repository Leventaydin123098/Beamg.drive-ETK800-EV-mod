-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Per-Motor TCS, EV ESP/Yaw Control, Active Torque Vectoring & Quad Point Turn

local M = {}
M.type = "auxiliary"
M.defaultOrder = 75

local min = math.min
local max = math.max
local abs = math.abs
local atan2 = math.atan2
local sign = sign
local clamp = clamp

local TV_PROFILES = {
  off    = { key = "off",    name = "Off",           maxDiff = 0.00, frontRearBias = 0.00, minMotors = 1, needDualOrAwd = false, needRearDualOrQuad = false, order = 10 },
  street = { key = "street", name = "Street Mild",   maxDiff = 0.25, frontRearBias = 0.06, minMotors = 2, needDualOrAwd = true,  needRearDualOrQuad = false, order = 20 },
  sport  = { key = "sport",  name = "Sport Agile",   maxDiff = 0.45, frontRearBias = 0.12, minMotors = 2, needDualOrAwd = true,  needRearDualOrQuad = false, order = 30 },
  race   = { key = "race",   name = "Race Apex",     maxDiff = 0.65, frontRearBias = 0.15, minMotors = 2, needDualOrAwd = true,  needRearDualOrQuad = false, order = 40 },
  drift  = { key = "drift",  name = "Drift Slip",    maxDiff = 0.55, frontRearBias = 0.00, minMotors = 2, needDualOrAwd = false, needRearDualOrQuad = true,  order = 50 }
}

local TV_PROFILE_ORDER = { "off", "street", "sport", "race", "drift" }
local CENTER_STEERING_DEADZONE = 0.035 -- DRV-08: strict zero L/R diff in straight-line band
local POINT_TURN_TIMEOUT_SEC = 30.0    -- DRV-09: 30s idle auto-disengage

local state = {
  modeConfig = {
    key = "comfort",
    isRaceMode = false,
    sportTvAssist = false,
    pureMechanical = false,
    tcsEnabled = true,
    tcsSlip = 0.10,
    tcsMinThrottle = 0.12,
    tcsCornerTrimF = 0.042,
    tcsCornerTrimR = 0.020,
    espEnabled = true,
    espYawThresh = 0.45,
    espSlipThresh = 0.06,
    espOsBrakeMax = 0.78,
    espUsBrakeMax = 0.35,
    espGlobalTrimStart = 0.45,
    tvFfMax = 0.70,
    tvHighSpeedMin = 0.22,
    tvUsBoostMax = 0.42,
    tvRevStabMax = 0.80
  },
  launchActive = false,
  trackOnly = false,
  tvProfileKey = "off", -- P08 default
  pointTurnActive = false,
  pointTurnIdleTimer = 0,
  tcsStates = {},
  tcsMults = {},
  espMults = {},
  tvMults = {},
  pointTurnCmds = {},
  espWheelBrake = {},
  oversteerSeverity = 0,
  oversteerYawErr = 0,
  understeerYawErr = 0,
  bsaOversteer = 0,
  tcsActing = false,
  espActing = false,
  tvDiff = 0,
  localPulseTimer = 0,
  localPulse = 0,
  wheelLookup = {},
  hasRegisteredQuickAccess = false
}

local function findCmu()
  return controller.getController("CMU")
end

local function refreshWheelLookup()
  state.wheelLookup = {}
  local cmu = findCmu()
  if cmu and cmu.vehicleData and cmu.vehicleData.wheelAccess then
    local wa = cmu.vehicleData.wheelAccess
    state.wheelLookup.FL = wa.frontLeft
    state.wheelLookup.FR = wa.frontRight
    state.wheelLookup.RL = wa.rearLeft
    state.wheelLookup.RR = wa.rearRight
  end
  for _, wd in pairs(wheels.wheels) do
    if wd.name == "FL" or wd.name == "FR" or wd.name == "RL" or wd.name == "RR" then
      state.wheelLookup[wd.name] = state.wheelLookup[wd.name] or wd
    end
  end
end

local function getVehicleMotion(cmu)
  local dirFwd = obj:getDirectionVector()
  local dirUp = obj:getDirectionVectorUp()
  local vel = obj:getVelocity()

  local vLong = dirFwd and vel:dot(dirFwd) or (electrics.values.wheelspeed or 0)
  if cmu and cmu.virtualSensors and cmu.virtualSensors.trustWorthiness and (cmu.virtualSensors.trustWorthiness.virtualSpeed or 0) >= 0.85 then
    local vs = cmu.virtualSensors.virtual.speed
    if vs then
      vLong = (vLong < 0) and -abs(vs) or abs(vs)
    end
  end

  local dirRight = (dirFwd and dirUp) and dirFwd:cross(dirUp) or nil
  local vRight = (dirRight and vel) and vel:dot(dirRight) or 0

  local yawAV
  if cmu and cmu.sensorHub and cmu.sensorHub.yawAVSmooth then
    yawAV = cmu.sensorHub.yawAVSmooth
  else
    local _, _, yav = obj:getRollPitchYawAngularVelocity()
    yawAV = yav or 0
  end
  local yawAccel = (cmu and cmu.sensorHub and cmu.sensorHub.yawAcceleration) or 0

  return vLong, vRight, yawAV, yawAccel
end

local function readRawPedals()
  local mainCtrl = controller.mainController
  local switched = mainCtrl and mainCtrl.isArcadeSwitched or false
  local t = electrics.values.throttleOverride or clamp(input.throttle or 0, 0, 1)
  local b = electrics.values.brakeOverride or clamp(input.brake or 0, 0, 1)
  if switched and electrics.values.throttleOverride == nil and electrics.values.brakeOverride == nil then
    t, b = b, t
  end
  return t, b
end

local function isTvProfileSupported(key, ds)
  local prof = TV_PROFILES[key]
  if not prof then
    return false
  end
  if key == "off" then
    return true
  end
  if not ds or ds.motorCount < prof.minMotors then
    return false
  end
  if prof.needDualOrAwd and not (ds.hasFrontDual or ds.hasRearDual or (ds.hasFrontMotor and ds.hasRearMotor)) then
    return false
  end
  if prof.needRearDualOrQuad and not (ds.hasRearDual or ds.isQuad) then
    return false
  end
  return true
end

local function setTvProfile(key, silent)
  local evDrive = controller.getController("etk800EvDrive")
  local ds = evDrive and evDrive.getDrivetrainState() or nil
  if not isTvProfileSupported(key, ds) then
    state.tvProfileKey = "off"
    if not silent then
      guihooks.message(string.format("Torque Vectoring '%s' unsupported on current e-axle hardware -> Off", tostring(key)), 3, "etk800ev.tv")
    end
    return
  end
  state.tvProfileKey = key
  if not silent then
    guihooks.message("EV Torque Vectoring: " .. TV_PROFILES[key].name, 3, "etk800ev.tv")
  end
end

local function cycleTvProfile()
  local evDrive = controller.getController("etk800EvDrive")
  local ds = evDrive and evDrive.getDrivetrainState() or nil
  local startIdx = 1
  for idx, k in ipairs(TV_PROFILE_ORDER) do
    if k == state.tvProfileKey then
      startIdx = idx
      break
    end
  end
  for offset = 1, #TV_PROFILE_ORDER do
    local idx = ((startIdx - 1 + offset) % #TV_PROFILE_ORDER) + 1
    local candidate = TV_PROFILE_ORDER[idx]
    if isTvProfileSupported(candidate, ds) then
      setTvProfile(candidate, false)
      return
    end
  end
  setTvProfile("off", false)
end

local function disengagePointTurn(reasonMsg)
  if not state.pointTurnActive then
    return
  end
  state.pointTurnActive = false
  state.pointTurnIdleTimer = 0
  state.pointTurnCmds = {}

  local evDrive = controller.getController("etk800EvDrive")
  if evDrive then
    evDrive.setPointTurnCommands(false, {})
  end
  local evRegen = controller.getController("etk800EvRegenBrake")
  if evRegen then
    evRegen.setExternalRegenInhibit(false)
  end
  electrics.values.evPointTurn = 0
  electrics.values.evPointTurnTimer = 0
  if reasonMsg then
    guihooks.message(reasonMsg, 3, "etk800ev.pointTurn")
  end
end

local function setPointTurn(enabled, silent)
  if not enabled then
    disengagePointTurn(silent and nil or "Point Turn Deactivated")
    return
  end

  if state.trackOnly then
    if not silent then guihooks.message("Point Turn disabled on Track DSE.", 3, "etk800ev.pointTurn") end
    return
  end

  local evDrive = controller.getController("etk800EvDrive")
  local ds = evDrive and evDrive.getDrivetrainState() or nil
  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1
  local gear = electrics.values.gear
  local speed = abs(electrics.values.wheelspeed or 0)
  local handbrake = electrics.values.parkingbrake or 0

  local gearValid = (gear == "D") or (electrics.values.gearboxMode == "arcade" and gear == "N")
  if not ds or not ds.isQuad then
    if not silent then guihooks.message("Point Turn requires Quad-Motor AWD (2F + 2R).", 3, "etk800ev.pointTurn") end
    return
  end
  if not ignitionOn or not gearValid then
    if not silent then guihooks.message("Point Turn requires Ignition ON and Gear 'D'.", 3, "etk800ev.pointTurn") end
    return
  end
  if speed > 0.7 then
    if not silent then guihooks.message("Stop vehicle before engaging Point Turn.", 3, "etk800ev.pointTurn") end
    return
  end
  if handbrake >= 0.5 then
    if not silent then guihooks.message("Release parking brake before engaging Point Turn.", 3, "etk800ev.pointTurn") end
    return
  end

  state.pointTurnActive = true
  state.pointTurnIdleTimer = 0
  state.pointTurnCmds = {}
  local evRegen = controller.getController("etk800EvRegenBrake")
  if evRegen then
    evRegen.setExternalRegenInhibit(true)
  end
  electrics.values.evPointTurn = 1
  if not silent then
    guihooks.message("Point Turn ACTIVE — Steer + Light Throttle (30s idle timeout)", 4, "etk800ev.pointTurn")
  end
end

local function togglePointTurn()
  setPointTurn(not state.pointTurnActive, false)
end

local function updatePerMotorTCS(dt, motors, cmu, absVehSpeed, rawThrottle, gear)
  state.tcsActing = false
  local activeTcs = state.modeConfig.tcsEnabled and (gear == "D" or gear == "R") and rawThrottle > 0.03 and not state.pointTurnActive

  local isRace = state.modeConfig.isRaceMode
  local slipTarget = state.launchActive and 0.14 or state.modeConfig.tcsSlip
  local minLimit = state.launchActive and 0.25 or state.modeConfig.tcsMinThrottle
  local tcRatios = cmu and cmu.vehicleData and cmu.vehicleData.turningCircleSpeedRatios or nil
  local absSteer = abs(electrics.values.steering_input or 0)
  local steerDamp = isRace and 1.0 or clamp(linearScale(absSteer, 0.25, 0.65, 1.0, 0.82), 0.82, 1.0)
  local cornerFrac = isRace and (clamp((absSteer - 0.08) / 0.35, 0, 1) * clamp((absVehSpeed - 6.0) / 14.0, 0, 1)) or 0
  local denom = max(absVehSpeed, 3.0)
  local pGain = isRace and 4.2 or 2.8
  local iGain = isRace and 2.8 or 2.2

  for _, entry in ipairs(motors) do
    local st = state.tcsStates[entry.name]
    if not st then
      st = { integral = 0, smoother = newTemporalSmoothing(24, 34) }
      state.tcsStates[entry.name] = st
    end

    if not activeTcs or #entry.childWheels == 0 then
      st.integral = 0
      st.smoother:set(1)
      state.tcsMults[entry.name] = 1
    else
      local entrySlipTarget = slipTarget
      if isRace and not state.launchActive then
        local trim = (entry.axle == "F") and (state.modeConfig.tcsCornerTrimF or 0.042) or (state.modeConfig.tcsCornerTrimR or 0.020)
        entrySlipTarget = max(0.045, slipTarget - cornerFrac * trim)
      end

      local maxSlip = 0
      for _, wd in ipairs(entry.childWheels) do
        if not wd.isBroken then
          local wSpeed = wd.wheelSpeed or abs((wd.angularVelocity or 0) * (wd.radius or 0.33))
          if tcRatios and tcRatios[wd.name] then
            wSpeed = wSpeed * ((tcRatios[wd.name] + 1) * 0.5)
          end
          local s = clamp(((wSpeed - absVehSpeed) / denom) * steerDamp, 0, 1.5)
          if s > maxSlip then
            maxSlip = s
          end
        end
      end

      local err = maxSlip - entrySlipTarget
      local multTarget = 1
      if err > 0 then
        st.integral = clamp(st.integral + err * dt, 0, 0.35)
        local cut = err * pGain + st.integral * iGain
        multTarget = clamp(1 - cut, minLimit, 1)
      else
        st.integral = max(0, st.integral + err * dt * 2.0)
      end

      local smoothed = clamp(st.smoother:get(multTarget, dt), minLimit, 1)
      state.tcsMults[entry.name] = smoothed
      if smoothed < 0.97 then
        state.tcsActing = true
      end
    end
  end
end

local function updateEVESP(dt, motors, ds, cmu, vLong, vRight, yawAV, yawAccel, rawBrake)
  state.espActing = false
  state.espWheelBrake = {}
  state.oversteerSeverity = 0
  state.oversteerYawErr = 0
  state.understeerYawErr = 0
  state.bsaOversteer = 0

  for _, entry in ipairs(motors) do
    state.espMults[entry.name] = 1
  end

  local absSpeed = abs(vLong)
  if state.pointTurnActive or absSpeed < 4.0 then
    return
  end

  local isRace = state.modeConfig.isRaceMode
  local steerInput = electrics.values.steering_input or 0
  local steerAngle = abs((cmu and cmu.vehicleData and cmu.vehicleData.frontWheelAngle) or (steerInput * 0.52))
  local wheelBase = (cmu and cmu.vehicleData and cmu.vehicleData.vehicleStats and cmu.vehicleData.vehicleStats.wheelBase) or 2.81
  local charSq = isRace and 0.00075 or 0.0012
  local maxLatG = isRace and (13.5 + clamp((absSpeed - 20.0) / 50.0, 0.0, 1.0) * 10.5) or (12.0 + clamp((absSpeed - 25.0) / 55.0, 0.0, 1.0) * 6.5)

  -- Bicycle model expected yaw rate (do NOT flip expectedYaw sign during counter-steer!)
  local steerYawMag = (steerAngle / max(wheelBase, 1.0)) * (absSpeed / (1 + absSpeed * absSpeed * charSq))
  local latYawMag = maxLatG / max(absSpeed, 1.0)
  local expectedYaw = min(steerYawMag, latYawMag) * sign(steerInput)

  local bsa = atan2(vRight, max(absSpeed, 1.0))
  local bsaOversteer = (sign(yawAV) * sign(bsa) < 0) and abs(bsa) or 0
  local oversteerYawErr = (yawAV ~= 0) and max(0, (yawAV - expectedYaw) * sign(yawAV)) or 0
  local understeerYawErr = (abs(steerInput) > 0.10 and (yawAV * steerInput >= -0.02) and bsaOversteer < 0.03) and max(0, (expectedYaw - yawAV) * sign(steerInput)) or 0

  state.bsaOversteer = bsaOversteer
  state.oversteerYawErr = oversteerYawErr
  state.understeerYawErr = understeerYawErr

  if not state.modeConfig.espEnabled then
    return
  end

  local effYawThresh = state.modeConfig.espYawThresh * clamp(25.0 / max(absSpeed, 25.0), 0.55, 1.0)
  local effSlipThresh = state.modeConfig.espSlipThresh * clamp(30.0 / max(absSpeed, 30.0), 0.75, 1.0)
  local yawExcess = max(0, oversteerYawErr - effYawThresh)
  local bsaExcess = max(0, bsaOversteer - effSlipThresh)
  local yawAccBoost = (yawAV * yawAccel > 0 and oversteerYawErr > effYawThresh * 0.45 and absSpeed > 28.0) and clamp(abs(yawAccel) * 0.08, 0, 0.45) or 0
  local oversteerSeverity = max(yawExcess * (isRace and 2.6 or 1.8), bsaExcess * (isRace and 5.5 or 3.8)) + yawAccBoost
  state.oversteerSeverity = oversteerSeverity

  if oversteerSeverity > 0.015 then
    state.espActing = true
    local outsideFront = (yawAV > 0) and "FL" or "FR"
    local osBrakeMax = isRace and (state.modeConfig.espOsBrakeMax or 0.80) or 0.78
    local brakeGain = (rawBrake > 0.05) and 1.15 or 0.90
    state.espWheelBrake[outsideFront] = clamp(oversteerSeverity * brakeGain, 0, osBrakeMax)

    local cutSide = (yawAV > 0) and "L" or "R"
    if isRace then
      local globalStart = state.modeConfig.espGlobalTrimStart or 0.45
      local globalTrim = (oversteerSeverity > globalStart) and clamp(1 - (oversteerSeverity - globalStart) * 0.85, 0.35, 1) or 1.0
      for _, entry in ipairs(motors) do
        if entry.side == cutSide then
          state.espMults[entry.name] = min(globalTrim, clamp(1 - oversteerSeverity * 1.10, 0.10, 1))
        elseif entry.axle == "R" then
          local rGain = (ds and ds.hasRearDual) and 0.65 or 1.10
          state.espMults[entry.name] = min(globalTrim, clamp(1 - oversteerSeverity * rGain, 0.20, 1))
        else
          state.espMults[entry.name] = globalTrim
        end
      end
    else
      local baseTrim = clamp(1 - oversteerSeverity * 0.90, 0.25, 1)
      for _, entry in ipairs(motors) do
        if entry.side == cutSide then
          state.espMults[entry.name] = min(baseTrim, clamp(1 - oversteerSeverity * 1.15, 0.15, 1))
        else
          state.espMults[entry.name] = baseTrim
        end
      end
    end
  else
    local understeerExcess = max(0, understeerYawErr - effYawThresh * (isRace and 0.90 or 1.15))
    if understeerExcess > 0.02 then
      state.espActing = true
      local insideRear = (steerInput > 0) and "RR" or "RL"
      local usBrakeMax = isRace and (state.modeConfig.espUsBrakeMax or 0.35) or 0.60
      state.espWheelBrake[insideRear] = clamp(understeerExcess * (isRace and 0.58 or 0.75), 0, usBrakeMax)

      local frontTrim = isRace and clamp(1 - understeerExcess * 0.28, 0.72, 1) or clamp(1 - understeerExcess * 0.65, 0.40, 1)
      for _, entry in ipairs(motors) do
        if entry.axle == "F" then
          state.espMults[entry.name] = frontTrim
        end
      end
    end
  end
end

local function updateActiveTorqueVectoring(motors, ds, steerInput, absSpeed, yawAV)
  state.tvDiff = 0
  for _, entry in ipairs(motors) do
    state.tvMults[entry.name] = 1
  end

  if state.pointTurnActive or state.modeConfig.pureMechanical then
    return
  end

  local isRace = state.modeConfig.isRaceMode
  local autoSportTv = state.modeConfig.sportTvAssist and state.tvProfileKey == "off"
  local hasTvHardware = ds and ds.motorCount >= 2 and (ds.hasFrontDual or ds.hasRearDual or (ds.hasFrontMotor and ds.hasRearMotor))
  if (isRace or autoSportTv) and hasTvHardware then
    if state.oversteerSeverity > 0.02 or state.bsaOversteer > 0.025 or (abs(steerInput) > CENTER_STEERING_DEADZONE and state.oversteerYawErr > 0.05) then
      local cutSide = (yawAV > 0) and "L" or "R"
      local stabMax = state.modeConfig.tvRevStabMax or 0.80
      local stabDiff = clamp(max(state.oversteerSeverity * 0.85, state.bsaOversteer * 4.0, state.oversteerYawErr * 1.2), 0, stabMax)
      for _, entry in ipairs(motors) do
        if entry.side == cutSide then
          state.tvMults[entry.name] = clamp(1 - stabDiff, 0.15, 1)
        elseif entry.axle == "R" and not ds.hasRearDual and not ds.hasFrontDual then
          state.tvMults[entry.name] = clamp(1 - stabDiff * 0.55, 0.35, 1)
        end
      end
      state.tvDiff = -stabDiff
      return
    end

    local absSteer = abs(steerInput)
    if absSteer <= CENTER_STEERING_DEADZONE or absSpeed < 1.5 then
      return
    end

    local steerRamp = clamp(linearScale(absSteer, CENTER_STEERING_DEADZONE, 0.22, 0, 1), 0, 1)
    local speedFadeLow = clamp(linearScale(absSpeed, 1.5, 6.0, 0.55, 1.0), 0.55, 1.0)
    local hsMin = state.modeConfig.tvHighSpeedMin or 0.22
    local speedFadeHigh = clamp(linearScale(absSpeed, 25.0, 70.0, 1.0, hsMin), hsMin, 1.0)
    local ffDiff = (state.modeConfig.tvFfMax or 0.70) * steerRamp * speedFadeLow * speedFadeHigh
    local usBoost = (state.bsaOversteer < 0.02) and clamp(state.understeerYawErr * 1.45, 0, state.modeConfig.tvUsBoostMax or 0.42) or 0
    local diff = clamp(ffDiff + usBoost, 0, 0.84)
    local insideSide = (steerInput < 0) and "L" or "R"

    for _, entry in ipairs(motors) do
      if entry.side == insideSide then
        state.tvMults[entry.name] = clamp(1 - diff, 0.14, 1)
      elseif (not ds.hasFrontDual and not ds.hasRearDual) and ds.hasFrontMotor and ds.hasRearMotor then
        if entry.axle == "F" then
          state.tvMults[entry.name] = clamp(1 - 0.18 * steerRamp * speedFadeHigh, 0.78, 1)
        end
      end
    end
    state.tvDiff = diff
    return
  end

  local prof = TV_PROFILES[state.tvProfileKey]
  if not prof or prof.key == "off" or not isTvProfileSupported(prof.key, ds) then
    return
  end
  if state.oversteerSeverity > 0.02 or state.bsaOversteer > 0.03 then
    return
  end

  -- Hard DRV-08 invariant: strict zero L/R torque delta in straight-line deadzone
  local absSteer = abs(steerInput)
  if absSteer <= CENTER_STEERING_DEADZONE or absSpeed < 1.5 then
    return
  end

  local steerRamp = clamp(linearScale(absSteer, CENTER_STEERING_DEADZONE, 0.22, 0, 1), 0, 1)
  local speedFade = clamp(linearScale(absSpeed, 1.5, 8.0, 0.4, 1.0), 0.4, 1.0)
  local hsTaper = clamp(linearScale(absSpeed, 30.0, 75.0, 1.0, 0.35), 0.35, 1.0)
  local diff = prof.maxDiff * steerRamp * speedFade * hsTaper
  local insideSide = (steerInput < 0) and "L" or "R"

  for _, entry in ipairs(motors) do
    if entry.side == insideSide then
      state.tvMults[entry.name] = clamp(1 - diff, 0.20, 1)
    elseif (prof.frontRearBias > 0) and ds.hasFrontMotor and ds.hasRearMotor and not ds.hasFrontDual and not ds.hasRearDual then
      if entry.axle == "F" then
        state.tvMults[entry.name] = clamp(1 - prof.frontRearBias * steerRamp * hsTaper, 0.75, 1)
      end
    end
  end
  state.tvDiff = diff
end

local function updatePointTurnLogic(dt, evDrive, ds, absSpeed, rawThrottle, rawBrake, steerInput, gear, ignitionOn)
  if not state.pointTurnActive then
    electrics.values.evPointTurn = 0
    electrics.values.evPointTurnTimer = 0
    return
  end

  local handbrake = electrics.values.parkingbrake or 0
  local gearValid = (gear == "D") or (electrics.values.gearboxMode == "arcade" and gear == "N")
  if (not ds or not ds.isQuad) or (not ignitionOn) or (not gearValid) or absSpeed > 1.8 or rawBrake > 0.25 or handbrake >= 0.5 then
    disengagePointTurn("Point Turn Deactivated (safety gate)")
    return
  end

  local activeSteer = abs(steerInput) > 0.12
  local activeThrottle = rawThrottle > 0.05

  if activeSteer and activeThrottle then
    state.pointTurnIdleTimer = 0
  else
    state.pointTurnIdleTimer = state.pointTurnIdleTimer + dt
    if state.pointTurnIdleTimer >= POINT_TURN_TIMEOUT_SEC then
      disengagePointTurn("Point Turn Deactivated (30s timeout)")
      return
    end
  end

  local cmds = { frontMotorL = 0, frontMotorR = 0, rearMotorL = 0, rearMotorR = 0 }
  if activeSteer and activeThrottle then
    local mag = clamp(linearScale(abs(steerInput), 0.12, 0.85, 0.16, 0.45), 0.16, 0.45)
    -- steerInput < 0 = LEFT (R forward, L reverse); steerInput > 0 = RIGHT (L forward, R reverse)
    if steerInput < 0 then
      cmds.frontMotorR = mag
      cmds.rearMotorR = mag
      cmds.frontMotorL = -mag
      cmds.rearMotorL = -mag
    else
      cmds.frontMotorL = mag
      cmds.rearMotorL = mag
      cmds.frontMotorR = -mag
      cmds.rearMotorR = -mag
    end
  end

  state.pointTurnCmds = cmds
  evDrive.setPointTurnCommands(true, cmds)
  electrics.values.evPointTurn = 1
  electrics.values.evPointTurnTimer = max(0, POINT_TURN_TIMEOUT_SEC - state.pointTurnIdleTimer)
end

local function updateFixedStep(dt)
  local evDrive = controller.getController("etk800EvDrive")
  if not evDrive then
    return
  end

  local ds = evDrive.getDrivetrainState()
  local motors = evDrive.getMotors()
  local cmu = findCmu()
  local vLong, vRight, yawAV, yawAccel = getVehicleMotion(cmu)
  local absSpeed = abs(vLong)
  local rawThrottle, rawBrake = readRawPedals()
  local steerInput = electrics.values.steering_input or 0
  local gear = electrics.values.gear
  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1

  updatePointTurnLogic(dt, evDrive, ds, absSpeed, rawThrottle, rawBrake, steerInput, gear, ignitionOn)
  if state.pointTurnActive then
    return
  end

  updatePerMotorTCS(dt, motors, cmu, absSpeed, rawThrottle, gear)
  updateEVESP(dt, motors, ds, cmu, vLong, vRight, yawAV, yawAccel, rawBrake)
  updateActiveTorqueVectoring(motors, ds, steerInput, absSpeed, yawAV)

  evDrive.setTractionMultipliers(state.tcsMults, state.espMults)
  evDrive.setTorqueVectoringMultipliers(state.tvMults)
end

local function updateWheelsIntermediate(dt)
  if not state.espActing or state.pointTurnActive then
    return
  end
  local vel = obj:getVelocity()
  local vGround = vel and vel:length() or 0
  for wheelName, brakeCoef in pairs(state.espWheelBrake) do
    local wd = state.wheelLookup[wheelName]
    if wd and not wd.isBroken and brakeCoef > 0 then
      local effCoef = brakeCoef
      if vGround > 4.0 then
        local wSpd = abs(wd.wheelSpeed or vGround)
        local lockSlip = (vGround - wSpd) / vGround
        effCoef = effCoef * clamp(linearScale(lockSlip, 0.12, 0.22, 1.0, 0.0), 0, 1)
      end
      if effCoef > 0.01 then
        wd.desiredBrakingTorque = max(wd.desiredBrakingTorque or 0, (wd.brakeTorque or 0) * clamp(effCoef, 0, 1))
      end
    end
  end
end

local function updateGFX(dt)
  local cmu = findCmu()
  if cmu and cmu.warningLightPulse ~= nil then
    state.localPulse = cmu.warningLightPulse
  else
    state.localPulseTimer = state.localPulseTimer + dt
    if state.localPulseTimer >= 0.15 then
      state.localPulse = 1 - state.localPulse
      state.localPulseTimer = 0
    end
  end

  local acting = state.tcsActing or state.espActing
  local pulse = acting and state.localPulse or 0

  electrics.values.hasTCS = true
  electrics.values.hasESC = true
  electrics.values.tcsActive = state.tcsActing
  electrics.values.escActive = state.espActing
  electrics.values.isYCBrakeActive = state.espActing and 1 or 0
  electrics.values.tcs = state.modeConfig.tcsEnabled and (state.tcsActing and pulse or 0) or 1
  electrics.values.esc = state.modeConfig.espEnabled and (state.espActing and pulse or 0) or 1
  electrics.values.dseWarningPulse = pulse

  electrics.values.evTcsActive = state.tcsActing and 1 or 0
  electrics.values.evEspActive = state.espActing and 1 or 0
  electrics.values.evTvProfile = state.tvProfileKey
  electrics.values.evTvDiff = state.tvDiff
  electrics.values.yawControlRequestReduceOversteer = clamp(state.oversteerSeverity or 0, 0, 1)
end

local function registerQuickAccessMenu()
  if not core_quickAccess or state.hasRegisteredQuickAccess then
    return
  end
  state.hasRegisteredQuickAccess = true

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/",
    generator = function(entries)
      local evDrive = controller.getController("etk800EvDrive")
      local ds = evDrive and evDrive.getDrivetrainState() or nil
      if ds and ds.motorCount >= 2 then
        table.insert(entries, {
          title = "EV Torque Vectoring",
          desc = TV_PROFILES[state.tvProfileKey].name,
          ["goto"] = "/root/playerVehicle/vehicleFeatures/etk800_ev_tv/",
          icon = "powertrain_differential",
          priority = 24,
          uniqueID = "etk800_ev_tv"
        })
      end
      if ds and ds.isQuad and (not state.trackOnly) then
        table.insert(entries, {
          title = "EV Point Turn (Quad)",
          desc = state.pointTurnActive and "ACTIVE" or "Ready (Stop in D)",
          icon = "powertrain_awd",
          color = state.pointTurnActive and "#00C8FF" or nil,
          priority = 26,
          onSelect = function()
            togglePointTurn()
            return { "reload" }
          end
        })
      end
    end
  })

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/etk800_ev_tv/",
    generator = function(entries)
      local evDrive = controller.getController("etk800EvDrive")
      local ds = evDrive and evDrive.getDrivetrainState() or nil
      for _, key in ipairs(TV_PROFILE_ORDER) do
        local prof = TV_PROFILES[key]
        if isTvProfileSupported(key, ds) then
          local e = {
            title = prof.name,
            icon = "powertrain_differential",
            priority = prof.order,
            originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_tv" },
            onSelect = function()
              setTvProfile(key, false)
              return { "reload" }
            end
          }
          if state.tvProfileKey == key then
            e.color = "#ff6600"
          end
          table.insert(entries, e)
        end
      end
    end
  })
end

local function setDriveModeProfile(modeConfig)
  if not modeConfig then
    return
  end
  state.modeConfig.key = modeConfig.key or "comfort"
  state.modeConfig.isRaceMode = modeConfig.isRaceMode and true or false
  state.modeConfig.sportTvAssist = modeConfig.sportTvAssist and true or false
  state.modeConfig.pureMechanical = modeConfig.pureMechanical and true or false
  state.modeConfig.tcsEnabled = modeConfig.tcsEnabled and true or false
  state.modeConfig.tcsSlip = modeConfig.tcsSlip or 0.10
  state.modeConfig.tcsMinThrottle = modeConfig.tcsMinThrottle or 0.12
  state.modeConfig.tcsCornerTrimF = modeConfig.tcsCornerTrimF or 0.042
  state.modeConfig.tcsCornerTrimR = modeConfig.tcsCornerTrimR or 0.020
  state.modeConfig.espEnabled = modeConfig.espEnabled and true or false
  state.modeConfig.espYawThresh = modeConfig.espYawThresh or 0.45
  state.modeConfig.espSlipThresh = modeConfig.espSlipThresh or 0.06
  state.modeConfig.espOsBrakeMax = modeConfig.espOsBrakeMax or 0.78
  state.modeConfig.espUsBrakeMax = modeConfig.espUsBrakeMax or 0.35
  state.modeConfig.espGlobalTrimStart = modeConfig.espGlobalTrimStart or 0.45
  state.modeConfig.tvFfMax = modeConfig.tvFfMax or 0.70
  state.modeConfig.tvHighSpeedMin = modeConfig.tvHighSpeedMin or 0.22
  state.modeConfig.tvUsBoostMax = modeConfig.tvUsBoostMax or 0.42
  state.modeConfig.tvRevStabMax = modeConfig.tvRevStabMax or 0.80
end

local function setLaunchControlActive(active)
  state.launchActive = active and true or false
end

local function reset()
  disengagePointTurn(nil)
  state.launchActive = false
  state.tcsActing = false
  state.espActing = false
  state.tvDiff = 0
  state.oversteerSeverity = 0
  state.oversteerYawErr = 0
  state.understeerYawErr = 0
  state.bsaOversteer = 0
  state.espWheelBrake = {}
  for _, st in pairs(state.tcsStates) do
    st.integral = 0
    st.smoother:set(1)
  end
  refreshWheelLookup()
  -- Re-validate P08 TV selection against current hardware
  setTvProfile(state.tvProfileKey, true)
end

local function init(jbeamData)
  state.trackOnly = jbeamData and jbeamData.trackOnly == true or false
  state.tvProfileKey = jbeamData and jbeamData.defaultTvProfile or "off"
  state.tcsStates = {}
  state.tcsMults = {}
  state.espMults = {}
  state.tvMults = {}
  reset()
  registerQuickAccessMenu()
end

local function initSecondStage()
  refreshWheelLookup()
  setTvProfile(state.tvProfileKey, true)
end

local function serialize()
  return { tvProfileKey = state.tvProfileKey }
end

local function deserialize(data)
  if data and data.tvProfileKey then
    setTvProfile(data.tvProfileKey, true)
  end
end

M.init = init
M.initSecondStage = initSecondStage
M.reset = reset
M.updateFixedStep = updateFixedStep
M.updateWheelsIntermediate = updateWheelsIntermediate
M.updateGFX = updateGFX
M.serialize = serialize
M.deserialize = deserialize
M.setDriveModeProfile = setDriveModeProfile
M.setLaunchControlActive = setLaunchControlActive
M.setTvProfile = setTvProfile
M.cycleTvProfile = cycleTvProfile
M.setPointTurn = setPointTurn
M.togglePointTurn = togglePointTurn

return M
