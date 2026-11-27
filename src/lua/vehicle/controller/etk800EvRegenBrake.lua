-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Radial-Menu Regen, One-Pedal Auto-Hold & ABS-Safe Blended Braking Controller

local M = {}
M.type = "auxiliary"
M.defaultOrder = 530

local min = math.min
local max = math.max
local abs = math.abs
local clamp = clamp

local REGEN_MODES = {
  [0] = { key = "off",      name = "Off (Coast)",          targetDecel = 0.00, auto = false, onePedal = false, uiTitle = "Off (Coast)" },
  [1] = { key = "auto",     name = "Auto Adaptive",        targetDecel = 0.78, auto = true,  onePedal = false, uiTitle = "Auto Adaptive" },
  [2] = { key = "level1",   name = "Level 1 (Light)",      targetDecel = 0.59, auto = false, onePedal = false, uiTitle = "Level 1 (Light)" },
  [3] = { key = "level2",   name = "Level 2 (Medium)",     targetDecel = 1.08, auto = false, onePedal = false, uiTitle = "Level 2 (Medium)" },
  [4] = { key = "level3",   name = "Level 3 (Strong)",     targetDecel = 1.67, auto = false, onePedal = false, uiTitle = "Level 3 (Strong)" },
  [5] = { key = "level4",   name = "Level 4 (Max)",        targetDecel = 2.16, auto = false, onePedal = false, uiTitle = "Level 4 (Max)" },
  [6] = { key = "onepedal", name = "One-Pedal + AutoHold", targetDecel = 2.45, auto = false, onePedal = true,  uiTitle = "One-Pedal (0 km/h + Auto-Hold)" }
}

local DEFAULT_MODE_INDEX = 3 -- Level 2 (Medium)
local DECEL_LIGHT_ON_THRESHOLD = 1.30 -- m/s^2 (REG-08)
local DECEL_LIGHT_OFF_THRESHOLD = 0.90 -- m/s^2 hysteresis

local state = {
  modeIndex = DEFAULT_MODE_INDEX,
  totalMaxFrictionBrakeTorque = 1,
  vehicleMassKg = 1800,
  avgWheelRadiusM = 0.33,
  externalInhibit = false,
  thermalRegenCoef = 1,
  autoHoldLatched = false,
  autoHoldTimer = 0,
  decelBrakeLightsLatched = false,
  prevSpeed = 0,
  regenSmoother = nil,
  holdSmoother = nil,
  decelSmoother = nil,
  hasRegisteredQuickAccess = false
}

local function findPrimaryBattery()
  local mainBat = energyStorage.getStorage("mainBattery")
  if mainBat then
    return mainBat
  end
  local allStorages = energyStorage.getStorages() or {}
  for _, st in pairs(allStorages) do
    if st.type == "electricBattery" then
      return st
    end
  end
  return nil
end

local function computeTotalFrictionBrakeTorque()
  local totalTorque = 0
  for _, wd in pairs(wheels.wheels) do
    local split = wd.brakeInputSplit or 1
    local splitCoef = wd.brakeSplitCoef or 1
    totalTorque = totalTorque + (wd.brakeTorque or 0) * (split + (1 - split) * splitCoef)
  end
  return max(totalTorque, 1)
end

local function isAbsOrEscIntervening()
  if electrics.values.absActive or electrics.values.escActive then
    return true
  end
  for _, wd in pairs(wheels.wheels) do
    if wd.absActive then
      return true
    end
  end
  return false
end

local function computeVehicleMassKg()
  local total = 0
  if v and v.data and v.data.nodes then
    for _, nd in pairs(v.data.nodes) do
      if type(nd.nodeWeight) == "number" and nd.nodeWeight > 0 then
        total = total + nd.nodeWeight
      end
    end
  end
  return (total >= 500) and total or 1800
end

local function computeDrivenWheelRadiusM()
  local sumR, count = 0, 0
  local engines = powertrain.getDevicesByCategory("engine") or {}
  for _, dev in ipairs(engines) do
    if dev.type == "electricMotor" and not dev.isBroken then
      local childWheels = powertrain.getChildWheels(dev) or {}
      for _, wd in ipairs(childWheels) do
        if wd and not wd.isBroken and (wd.radius or 0) > 0.1 then
          sumR = sumR + wd.radius
          count = count + 1
        end
      end
    end
  end
  if count == 0 then
    for _, wd in pairs(wheels.wheels) do
      if wd and not wd.isBroken and (wd.radius or 0) > 0.1 then
        sumR = sumR + wd.radius
        count = count + 1
      end
    end
  end
  return (count > 0) and (sumR / count) or 0.33
end

local function findWheelShaftCumRatio(dev)
  if not dev then
    return nil
  end
  if dev.type == "shaft" and dev.wheel then
    return dev.cumulativeGearRatio
  end
  if dev.children then
    for _, child in ipairs(dev.children) do
      local r = findWheelShaftCumRatio(child)
      if r and r > 0 then
        return r
      end
    end
  end
  return nil
end

local function getMotorWheelGearRatio(dev)
  local wheelCum = findWheelShaftCumRatio(dev)
  local devCum = (dev and dev.cumulativeGearRatio and dev.cumulativeGearRatio > 0) and dev.cumulativeGearRatio or 1
  if wheelCum and wheelCum > 0 then
    return wheelCum / devCum
  end
  return 8.5
end

local function computeRearRegenSlip()
  local vel = obj:getVelocity()
  local vGround = vel and vel:length() or 0
  if vGround <= 5.0 then
    return 0
  end
  local maxSlip = 0
  for _, wd in pairs(wheels.wheels) do
    if (wd.name == "RL" or wd.name == "RR") and not wd.isBroken then
      local wSpd = abs(wd.wheelSpeed or vGround)
      local slip = max(0, (vGround - wSpd) / vGround)
      if slip > maxSlip then
        maxSlip = slip
      end
    end
  end
  return maxSlip
end

local function isMotorFront(name)
  return name == "frontMotor" or name == "frontMotorL" or name == "frontMotorR"
end

local function gatherActiveRegenTelemetry()
  local nomAvailTorque = 0
  local instAvailTorque = 0
  local rpmSum = 0
  local activeCount = 0
  local frontDecoupled = (electrics.values.evFrontDecoupled or 0) > 0.5
  local engines = powertrain.getDevicesByCategory("engine") or {}

  for _, dev in ipairs(engines) do
    if dev.type == "electricMotor" and not dev.isBroken then
      if not (frontDecoupled and isMotorFront(dev.name)) then
        local ratio = getMotorWheelGearRatio(dev)
        local motorRpm = abs(dev.outputAV1 or 0) * 9.5492966
        local fadeRpm = dev.regenFadeRPM or 450
        local instRegen = dev.instantMaxRegenTorque or dev.maxRegenTorque or 0
        local nomRegen = (motorRpm < fadeRpm) and (dev.maxWantedRegenTorque or dev.maxRegenTorque or instRegen) or instRegen
        nomAvailTorque = nomAvailTorque + max(0, nomRegen * ratio)
        instAvailTorque = instAvailTorque + max(0, instRegen * ratio)
        rpmSum = rpmSum + motorRpm
        activeCount = activeCount + 1
      end
    end
  end

  local avgRpm = activeCount > 0 and (rpmSum / activeCount) or 0
  return nomAvailTorque, instAvailTorque, avgRpm, activeCount
end

local function computeSocRegenCoef()
  -- Never block regen at 100% spawn SoC; vanilla electricMotor.lua clamps storedEnergy safely
  return 1
end

local function readDriverPedals()
  local mainCtrl = controller.mainController
  local switched = mainCtrl and mainCtrl.isArcadeSwitched or false
  local rawThrottle = electrics.values.throttleOverride or clamp(input.throttle or 0, 0, 1)
  local rawBrake = electrics.values.brakeOverride or clamp(input.brake or 0, 0, 1)
  if switched and electrics.values.throttleOverride == nil and electrics.values.brakeOverride == nil then
    rawThrottle, rawBrake = rawBrake, rawThrottle
  end
  return rawThrottle, rawBrake
end

local function computeAutoAdaptiveDecel(absSpeed)
  -- Scale coasting deceleration (0.39..1.57 m/s^2) smoothly with speed, downhill slope & steering
  local speedDecel = linearScale(absSpeed, 2.0, 28.0, 0.39, 1.05)
  local dirVec = obj:getDirectionVector()
  local downhillGrade = dirVec and max(0, -dirVec.z) or 0
  local slopeBonus = clamp(downhillGrade * 3.5, 0, 0.35)
  local steerMag = abs(electrics.values.steering_input or 0)
  local cornerBonus = linearScale(steerMag, 0.10, 0.70, 0.0, 0.25)
  return clamp(speedDecel + slopeBonus + cornerBonus, 0.39, 1.57)
end

local function setRegenMode(idx, silent)
  local clamped = min(max(math.floor(idx or DEFAULT_MODE_INDEX), 0), #REGEN_MODES)
  state.modeIndex = clamped
  if not REGEN_MODES[clamped].onePedal then
    state.autoHoldLatched = false
    state.autoHoldTimer = 0
  end
  local mode = REGEN_MODES[clamped]
  electrics.values.evRegenMode = clamped
  if not silent then
    guihooks.message(string.format("EV Regen: %s", mode.name), 3, "etk800ev.regenMode")
  end
end

local function cycleRegenUp()
  setRegenMode(min(state.modeIndex + 1, #REGEN_MODES), false)
end

local function cycleRegenDown()
  setRegenMode(max(state.modeIndex - 1, 0), false)
end

local function getRegenState()
  local mode = REGEN_MODES[state.modeIndex]
  return {
    modeIndex = state.modeIndex,
    modeKey = mode.key,
    modeName = mode.name,
    onePedalActive = mode.onePedal,
    autoHoldLatched = state.autoHoldLatched
  }
end

local function setExternalRegenInhibit(inhibit)
  state.externalInhibit = inhibit and true or false
end

local function setThermalRegenCoef(coef)
  state.thermalRegenCoef = clamp(coef or 1, 0.1, 1)
end

local function registerQuickAccessMenu()
  if not core_quickAccess or state.hasRegisteredQuickAccess then
    return
  end
  state.hasRegisteredQuickAccess = true

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/",
    generator = function(entries)
      local engines = powertrain.getDevicesByCategory("engine") or {}
      local hasEvMotor = false
      for _, dev in ipairs(engines) do
        if dev.type == "electricMotor" then
          hasEvMotor = true
          break
        end
      end
      if hasEvMotor then
        local mode = REGEN_MODES[state.modeIndex]
        table.insert(entries, {
          title = "EV Regen",
          desc = mode and mode.name or "Level 2",
          ["goto"] = "/root/playerVehicle/vehicleFeatures/etk800_ev_regen/",
          icon = "charging",
          priority = 25,
          uniqueID = "etk800_ev_regen"
        })
      end
    end
  })

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/etk800_ev_regen/",
    generator = function(entries)
      for idx = 0, #REGEN_MODES do
        local mode = REGEN_MODES[idx]
        local e = {
          title = mode.uiTitle,
          icon = mode.onePedal and "charging" or (idx == 0 and "powerOnOff" or "charge"),
          priority = idx * 10,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_regen" },
          onSelect = function()
            setRegenMode(idx, false)
            return { "reload" }
          end
        }
        if state.modeIndex == idx then
          e.color = "#ff6600"
        end
        table.insert(entries, e)
      end
    end
  })
end

local function gatherActiveRegenKw(totalRegen)
  if totalRegen <= 0.001 then
    return 0
  end
  local frontDecoupled = (electrics.values.evFrontDecoupled or 0) > 0.5
  local engines = powertrain.getDevicesByCategory("engine") or {}
  local kwSum = 0
  for _, dev in ipairs(engines) do
    if dev.type == "electricMotor" and not dev.isBroken then
      if not (frontDecoupled and isMotorFront(dev.name)) then
        local kw = ((dev.outputTorque1 or 0) * (dev.outputAV1 or 0)) * 0.001
        if kw < 0 then
          kwSum = kwSum + kw
        end
      end
    end
  end
  return kwSum
end

local function resetElectricsInactive(gear, isArcadeOnePedalHold)
  state.regenSmoother:reset()
  state.decelSmoother:reset()
  state.decelBrakeLightsLatched = false

  electrics.values.regenThrottle = 0
  electrics.values.regenFromOnePedal = 0
  electrics.values.regenFromBrake = 0
  electrics.values.evRegenKw = 0
  electrics.values.evRegenMode = state.modeIndex

  if isArcadeOnePedalHold then
    state.autoHoldLatched = true
    electrics.values.evAutoHoldActive = 1
    electrics.values.evRegenBrakeLights = 1
    electrics.values.brake = max(electrics.values.brake or 0, 0.42)
    return
  end

  state.holdSmoother:reset()
  state.autoHoldLatched = false
  state.autoHoldTimer = 0
  electrics.values.evRegenBrakeLights = 0
  electrics.values.evAutoHoldActive = 0

  if gear == "N" then
    local _, rawBrake = readDriverPedals()
    electrics.values.brake = rawBrake
  elseif gear == "P" then
    local _, rawBrake = readDriverPedals()
    electrics.values.brake = max(electrics.values.brake or 0, rawBrake)
  end
end

local function updateBrakeLightTelemetry(dt, wheelspeed, onePedalRegen, brakeRegen, autoHoldActive)
  local invDt = 1 / max(dt, 1e-4)
  if onePedalRegen > 0.02 then
    local decel = -(wheelspeed - state.prevSpeed) * invDt
    local smoothDecel = state.decelSmoother:get(decel, dt)
    if smoothDecel > DECEL_LIGHT_ON_THRESHOLD then
      state.decelBrakeLightsLatched = true
    elseif smoothDecel < DECEL_LIGHT_OFF_THRESHOLD then
      state.decelBrakeLightsLatched = false
    end
  else
    state.decelSmoother:set(0)
    state.decelBrakeLightsLatched = false
  end
  state.prevSpeed = wheelspeed

  local regenLightsOn = state.decelBrakeLightsLatched or autoHoldActive or brakeRegen > 0.05
  electrics.values.evRegenBrakeLights = regenLightsOn and 1 or 0
  electrics.values.evAutoHoldActive = autoHoldActive and 1 or 0
  electrics.values.regenFromOnePedal = onePedalRegen
  electrics.values.regenFromBrake = brakeRegen

  if not controller.getController("adaptiveBrakeLights") and regenLightsOn then
    electrics.values.brakelights = max(electrics.values.brakelights or 0, 1)
  end
end

local function updateGFX(dt)
  -- Hide vanilla generic electricMotor regen submenu so our single unified menu owns EV regen
  electrics.values.maxRegenStrength = nil
  electrics.values.regenStrength = 0
  electrics.values.evRegenMode = state.modeIndex

  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1
  local gear = electrics.values.gear
  local mode = REGEN_MODES[state.modeIndex]
  local rawThrottle, rawBrake = readDriverPedals()
  local wheelspeed = electrics.values.wheelspeed or 0
  local absSpeed = abs(wheelspeed)
  local isArcadeOnePedalHold = ignitionOn and (electrics.values.gearboxMode == "arcade") and gear == "N" and mode.onePedal and absSpeed < 1.5 and rawThrottle <= 0.02 and (not state.externalInhibit)
  local inactive = (not ignitionOn) or gear == "P" or gear == "N" or gear == 0 or gear == nil or state.externalInhibit

  if inactive then
    resetElectricsInactive(gear, isArcadeOnePedalHold)
    return
  end

  local nomAvailTorque, instAvailTorque, avgMotorRpm, activeCount = gatherActiveRegenTelemetry()

  if activeCount == 0 then
    resetElectricsInactive(gear, false)
    return
  end

  local socCoef = computeSocRegenCoef() * state.thermalRegenCoef
  local isAbsOrEsc = isAbsOrEscIntervening()
  local rearSlip = computeRearRegenSlip()
  local dm = electrics.values.evDriveMode or ""
  local isRaceMode = (dm == "race" or dm == "track_balanced" or dm == "track_corner" or dm == "track_straight" or dm == "track_off")
  local hasFrontMotor = (electrics.values.evHasFrontMotor or 0) > 0.5 and (electrics.values.evFrontDecoupled or 0) <= 0.5
  local isRwdOnly = not hasFrontMotor
  local slipGuard = isRwdOnly and clamp(linearScale(rearSlip, 0.040, 0.100, 1.0, 0.0), 0, 1) or clamp(linearScale(rearSlip, 0.055, 0.120, 1.0, 0.0), 0, 1)

  -- 1. Physics-based deceleration-calibrated coasting / One-Pedal regen (P09 linear throttle)
  local targetCoastRegen = 0
  if not isAbsOrEsc and rawBrake <= 0.02 and rawThrottle < 0.04 then
    local releaseFrac = linearScale(rawThrottle, 0.04, 0.0, 0, 1)
    local targetDecel = mode.auto and computeAutoAdaptiveDecel(absSpeed) or mode.targetDecel
    if isRwdOnly then
      targetDecel = min(targetDecel, 0.18 * 9.81)
    end
    local reqTorque = state.vehicleMassKg * targetDecel * state.avgWheelRadiusM
    targetCoastRegen = clamp(reqTorque / max(nomAvailTorque, 1), 0, 1) * releaseFrac * socCoef * slipGuard
    if isRaceMode then
      local speedAttn = clamp(linearScale(absSpeed, 15.0, 35.0, 1.0, 0.18), 0.18, 1.0)
      local steerAttn = clamp(linearScale(abs(electrics.values.steering_input or 0), 0.05, 0.25, 1.0, 0.25), 0.25, 1.0)
      targetCoastRegen = targetCoastRegen * speedAttn * steerAttn
    end
  end

  if absSpeed < 0.35 and rawThrottle > 0.01 then
    targetCoastRegen = 0
    state.regenSmoother:reset()
  end
  local coastRegen = state.regenSmoother:get(targetCoastRegen, dt * (1 + rawThrottle * 3))

  -- 2. One-Pedal 0 km/h stop blending & Auto-Hold (REG-02)
  local holdBrakeTarget = 0
  if mode.onePedal and not isAbsOrEsc then
    if rawThrottle > 0.02 then
      state.autoHoldLatched = false
      state.autoHoldTimer = 0
    else
      local fadeCoef = 1 - min(1, avgMotorRpm / 500)
      if absSpeed < 0.15 then
        state.autoHoldTimer = state.autoHoldTimer + dt
        if state.autoHoldTimer >= 0.20 then
          state.autoHoldLatched = true
        end
      end

      if state.autoHoldLatched then
        local dirSign = (gear == "R") and -1 or 1
        local dirVec = obj:getDirectionVector()
        local signedVel = dirVec and obj:getVelocity():dot(dirVec) * dirSign or 0
        holdBrakeTarget = (signedVel < -0.05) and 0.60 or 0.38
      elseif fadeCoef > 0.05 then
        holdBrakeTarget = fadeCoef * 0.24
      end
    end
  else
    state.autoHoldLatched = false
    state.autoHoldTimer = 0
  end
  local holdBrake = state.holdSmoother:get(holdBrakeTarget, dt)
  if rawThrottle > 0.05 then
    holdBrake = 0
    state.holdSmoother:reset()
  end

  -- 3. ABS-safe blended hydraulic + regen braking (zero double-braking, RWD smooth across all speeds)
  local brakeRegen = 0
  local finalBrakeCoef = holdBrake
  if rawBrake > 0.01 then
    if isAbsOrEsc then
      coastRegen = 0
      brakeRegen = 0
      finalBrakeCoef = max(holdBrake, rawBrake)
    elseif isRaceMode then
      local desiredTorque = rawBrake * state.totalMaxFrictionBrakeTorque
      local modeShare = (dm == "track_balanced") and 0.28 or ((dm == "track_corner") and 0.26 or ((dm == "track_straight") and 0.24 or ((dm == "track_off") and 0.18 or 0.24)))
      if isRwdOnly then
        modeShare = min(modeShare, 0.22)
      end
      brakeRegen = clamp((desiredTorque * modeShare * socCoef * slipGuard) / max(instAvailTorque, 1), 0, 1)
      local actualRegenTorque = brakeRegen * instAvailTorque
      local hydShortfall = clamp((desiredTorque - actualRegenTorque) / max(state.totalMaxFrictionBrakeTorque, 1), 0, 1)
      coastRegen = 0
      finalBrakeCoef = max(holdBrake, hydShortfall)
    else
      local desiredTorque = rawBrake * state.totalMaxFrictionBrakeTorque
      local emergencyCap = rawBrake >= 0.98 and 0.50 or 1.0
      local maxShare = isRwdOnly and 0.38 or 0.85
      brakeRegen = clamp((desiredTorque * maxShare * emergencyCap * socCoef * slipGuard) / max(instAvailTorque, 1), 0, 1)
      local blendedRegen = min(1, coastRegen + brakeRegen)
      local actualRegenTorque = blendedRegen * instAvailTorque
      local hydShortfall = clamp((desiredTorque - actualRegenTorque) / max(state.totalMaxFrictionBrakeTorque, 1), 0, 1)
      finalBrakeCoef = max(holdBrake, hydShortfall)
      coastRegen = max(0, blendedRegen - brakeRegen)
    end
  elseif isAbsOrEsc then
    coastRegen = 0
  end

  local totalRegen = min(1, coastRegen + brakeRegen)
  electrics.values.regenThrottle = totalRegen
  electrics.values.evRegenKw = gatherActiveRegenKw(totalRegen)
  electrics.values.brake = finalBrakeCoef

  updateBrakeLightTelemetry(dt, wheelspeed, coastRegen, brakeRegen, state.autoHoldLatched)
end

local function reset()
  state.totalMaxFrictionBrakeTorque = computeTotalFrictionBrakeTorque()
  state.vehicleMassKg = computeVehicleMassKg()
  state.avgWheelRadiusM = computeDrivenWheelRadiusM()
  state.externalInhibit = false
  state.thermalRegenCoef = 1
  state.autoHoldLatched = false
  state.autoHoldTimer = 0
  state.decelBrakeLightsLatched = false
  state.prevSpeed = electrics.values.wheelspeed or 0
  state.regenSmoother:reset()
  state.holdSmoother:reset()
  state.decelSmoother:reset()
  electrics.values.maxRegenStrength = nil
  electrics.values.regenStrength = 0
  electrics.values.evRegenMode = state.modeIndex
end

local function init(jbeamData)
  state.modeIndex = jbeamData and jbeamData.defaultModeIndex or DEFAULT_MODE_INDEX
  state.totalMaxFrictionBrakeTorque = computeTotalFrictionBrakeTorque()
  state.vehicleMassKg = computeVehicleMassKg()
  state.avgWheelRadiusM = computeDrivenWheelRadiusM()
  state.externalInhibit = false
  state.thermalRegenCoef = 1
  state.autoHoldLatched = false
  state.autoHoldTimer = 0
  state.decelBrakeLightsLatched = false
  state.prevSpeed = 0
  state.regenSmoother = newTemporalSmoothing(12, 18)
  state.holdSmoother = newTemporalSmoothing(12, 16)
  state.decelSmoother = newTemporalSmoothingNonLinear(5)

  registerQuickAccessMenu()
  electrics.values.maxRegenStrength = nil
  electrics.values.regenStrength = 0
  electrics.values.evRegenMode = state.modeIndex
end

local function initLastStage()
  state.totalMaxFrictionBrakeTorque = computeTotalFrictionBrakeTorque()
  state.vehicleMassKg = computeVehicleMassKg()
  state.avgWheelRadiusM = computeDrivenWheelRadiusM()
  electrics.values.maxRegenStrength = nil
  electrics.values.regenStrength = 0
  electrics.values.evRegenMode = state.modeIndex
end

local function serialize()
  return { modeIndex = state.modeIndex }
end

local function deserialize(data)
  if data and data.modeIndex ~= nil then
    setRegenMode(data.modeIndex, true)
  end
end

M.init = init
M.initLastStage = initLastStage
M.reset = reset
M.updateGFX = updateGFX
M.serialize = serialize
M.deserialize = deserialize
M.setRegenMode = setRegenMode
M.cycleRegenUp = cycleRegenUp
M.cycleRegenDown = cycleRegenDown
M.getRegenState = getRegenState
M.setExternalRegenInhibit = setExternalRegenInhibit
M.setThermalRegenCoef = setThermalRegenCoef

return M
