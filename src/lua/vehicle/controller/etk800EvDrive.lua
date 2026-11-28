-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Core Drive, Motor Discovery & Auxiliary Energy Controller

local M = {}
M.type = "auxiliary"
M.defaultOrder = 510

local min = math.min
local max = math.max
local abs = math.abs
local clamp = clamp

local state = {
  motors = {},
  motorByName = {},
  topology = "NONE",
  motorCount = 0,
  isQuad = false,
  hasFrontMotor = false,
  hasRearMotor = false,
  hasFrontDual = false,
  hasRearDual = false,
  totalMaxPowerKw = 0,
  maxCombinedPowerKw = nil,
  powerLimitActive = false,
  modeTorqueCap = 1,
  topSpeedLimitMs = nil,
  speedLimitCoef = 1,
  launchActive = false,
  launchHold = false,
  tcsMultipliers = {},
  espMultipliers = {},
  tvMultipliers = {},
  perMotorMultipliers = {},
  thermalMotorMults = {},
  thermalGlobalCoef = 1,
  rangeKmSmooth = nil,
  avgKwPerM = nil,
  pointTurnActive = false,
  pointTurnCommands = {},
  frontDecoupleRequested = false,
  isFrontDecoupled = false,
  frontPowerBalanceScale = 1.0,
  frontCornerBalanceScale = 1.0
}

local function classifyMotor(name)
  local axle = "other"
  local side = "C"
  if name == "frontMotor" then
    axle = "F"
    side = "C"
  elseif name == "frontMotorL" then
    axle = "F"
    side = "L"
  elseif name == "frontMotorR" then
    axle = "F"
    side = "R"
  elseif name == "rearMotor" then
    axle = "R"
    side = "C"
  elseif name == "rearMotorL" then
    axle = "R"
    side = "L"
  elseif name == "rearMotorR" then
    axle = "R"
    side = "R"
  else
    local lower = string.lower(name)
    if string.find(lower, "front", 1, true) then
      axle = "F"
    elseif string.find(lower, "rear", 1, true) then
      axle = "R"
    end
    if string.sub(name, -1) == "L" then
      side = "L"
    elseif string.sub(name, -1) == "R" then
      side = "R"
    end
  end
  return axle, side
end

local function estimatePeakPowerKw(device)
  if device.torqueData and device.torqueData.maxPower then
    return device.torqueData.maxPower * 0.735499
  end
  return 0
end

local function restoreMotorState(entry)
  if not entry or not entry.device then
    return
  end
  entry.device.friction = entry.baseFriction
  entry.device.dynamicFriction = entry.baseDynamicFriction
  entry.device.torqueCoef = 1
end

local function discoverMotors()
  for _, oldEntry in ipairs(state.motors) do
    restoreMotorState(oldEntry)
  end

  state.motors = {}
  state.motorByName = {}
  state.hasFrontMotor = false
  state.hasRearMotor = false
  state.hasFrontDual = false
  state.hasRearDual = false
  state.totalMaxPowerKw = 0

  local engineDevices = powertrain.getDevicesByCategory("engine") or {}
  local frontCount = 0
  local rearCount = 0

  for _, dev in ipairs(engineDevices) do
    if dev.type == "electricMotor" then
      local axle, side = classifyMotor(dev.name)
      local maxKw = estimatePeakPowerKw(dev)
      local childWheels = powertrain.getChildWheels(dev) or {}
      local wheelNames = {}
      for _, wd in ipairs(childWheels) do
        table.insert(wheelNames, wd.name)
      end

      local entry = {
        name = dev.name,
        device = dev,
        axle = axle,
        side = side,
        throttleFactorName = dev.electricsThrottleFactorName or "throttleFactor",
        baseFriction = dev.friction or 0,
        baseDynamicFriction = dev.dynamicFriction or 0,
        maxPowerKw = maxKw,
        childWheels = childWheels,
        wheelNames = wheelNames
      }
      table.insert(state.motors, entry)
      state.motorByName[dev.name] = entry
      state.totalMaxPowerKw = state.totalMaxPowerKw + maxKw

      if axle == "F" then
        state.hasFrontMotor = true
        frontCount = frontCount + 1
      elseif axle == "R" then
        state.hasRearMotor = true
        rearCount = rearCount + 1
      end
    end
  end

  state.motorCount = #state.motors
  state.hasFrontDual = state.motorByName["frontMotorL"] ~= nil and state.motorByName["frontMotorR"] ~= nil
  state.hasRearDual = state.motorByName["rearMotorL"] ~= nil and state.motorByName["rearMotorR"] ~= nil
  state.isQuad = state.hasFrontDual and state.hasRearDual

  if frontCount == 0 and rearCount == 1 then
    state.topology = "RWD_SINGLE"
  elseif frontCount == 0 and rearCount == 2 then
    state.topology = "RWD_DUAL"
  elseif frontCount == 1 and rearCount == 0 then
    state.topology = "FWD_SINGLE"
  elseif frontCount == 1 and rearCount == 1 then
    state.topology = "AWD_DUAL"
  elseif frontCount == 1 and rearCount == 2 then
    state.topology = "AWD_TRI"
  elseif state.isQuad then
    state.topology = "AWD_QUAD"
  elseif state.motorCount > 0 then
    state.topology = "CUSTOM"
  else
    state.topology = "NONE"
  end

  electrics.values.evMotorCount = state.motorCount
  electrics.values.evIsQuad = state.isQuad and 1 or 0
  electrics.values.evHasFrontMotor = state.hasFrontMotor and 1 or 0
  electrics.values.evHasRearMotor = state.hasRearMotor and 1 or 0
  electrics.values.evHasFrontDual = state.hasFrontDual and 1 or 0
  electrics.values.evHasRearDual = state.hasRearDual and 1 or 0
  electrics.values.evTotalMaxPowerKw = state.totalMaxPowerKw
  electrics.values.evFrontDecoupled = 0
end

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

local function updateAuxiliaryLoad(battery, ignitionOn, dt)
  if not battery then
    return
  end
  local storedJ = battery.storedEnergy or 0
  local capJ = battery.energyCapacity or 0
  local socPct = capJ > 0 and (storedJ / capJ) * 100 or 0

  electrics.values.evBatterySoc = socPct
  electrics.values.evBatteryKwh = storedJ / 3600000

  if not ignitionOn or storedJ <= 0 then
    return
  end

  electrics.values.electricalLoadCoef = 1

  local auxWatts = 250
  if (electrics.values.lowhighbeam or 0) > 0.1 then
    auxWatts = auxWatts + 120
  end
  if (electrics.values.highbeam or 0) > 0.1 then
    auxWatts = auxWatts + 110
  end
  if (electrics.values.lightbar or 0) > 0.1 then
    auxWatts = auxWatts + 350
  end
  local steerLoad = abs(electrics.values.steering_input or 0)
  auxWatts = auxWatts + steerLoad * 400

  local drainJ = auxWatts * dt
  if drainJ > 0 and battery.setStoredEnergy then
    battery:setStoredEnergy(max(0, storedJ - drainJ))
  end
end

local function computeSpeedLimitCoef(gear)
  local limitMs = state.topSpeedLimitMs
  if not limitMs or limitMs <= 0 or gear == "R" or state.pointTurnActive then
    return 1
  end
  local speed = abs(electrics.values.wheelspeed or 0)
  if speed <= limitMs - 1.5 then
    return 1
  end
  return clamp(1 - (speed - (limitMs - 1.5)) / 2.0, 0, 1)
end

local function updateFixedStep(dt)
  if state.motorCount == 0 then
    return
  end

  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1
  local gear = electrics.values.gear
  local isParkOrNeutral = (not ignitionOn) or gear == "P" or gear == "N" or gear == 0 or gear == nil
  local canDecouple = state.hasFrontMotor and state.hasRearMotor and (not state.pointTurnActive)
  local wantDecouple = canDecouple and (state.frontDecoupleRequested or (electrics.values.evFrontDecoupleRequest or 0) > 0.5)

  state.isFrontDecoupled = wantDecouple and (not isParkOrNeutral)
  state.speedLimitCoef = computeSpeedLimitCoef(gear)
  local launchCoef = (state.launchActive and state.launchHold) and 0 or 1

  for _, entry in ipairs(state.motors) do
    local dev = entry.device
    local isFrontDecoupledMotor = (entry.axle == "F") and wantDecouple

    if isParkOrNeutral or isFrontDecoupledMotor then
      -- Zero stationary friction and throttle factor in P/N or decoupled coasting (REG-06, EAX-04)
      dev.friction = 0
      dev.dynamicFriction = 0
      dev.torqueCoef = 0
      electrics.values[entry.throttleFactorName] = 0
      entry._activeDrive = false
      entry._pendingPropCoef = 0
    elseif state.pointTurnActive then
      dev.friction = entry.baseFriction
      dev.dynamicFriction = entry.baseDynamicFriction
      dev.torqueCoef = 1.0
      electrics.values[entry.throttleFactorName] = clamp(state.pointTurnCommands[entry.name] or 0, -1, 1)
      entry._activeDrive = false
      entry._pendingPropCoef = 1.0
    else
      dev.friction = entry.baseFriction
      dev.dynamicFriction = entry.baseDynamicFriction
      electrics.values[entry.throttleFactorName] = 1

      -- Scale propulsion only via dev.torqueCoef so regenerative braking and high-RPM cutoff stay smooth
      local tcsMult = state.tcsMultipliers[entry.name] or 1
      local espMult = state.espMultipliers[entry.name] or 1
      local tvMult = state.tvMultipliers[entry.name] or 1
      local extMult = state.perMotorMultipliers[entry.name] or 1
      local thermMult = (state.thermalMotorMults[entry.name] or 1) * state.thermalGlobalCoef
      local motorRpm = abs(dev.outputAV1 or 0) * 9.5492966
      local maxRpm = dev.maxRPM or 20000
      local rpmSoftCap = motorRpm > (maxRpm - 1500) and clamp((maxRpm - motorRpm) / 1500, 0, 1) or 1
      local frontBalanceMult = (entry.axle == "F") and (state.frontPowerBalanceScale * state.frontCornerBalanceScale) or 1.0
      local propCoef = state.modeTorqueCap * state.speedLimitCoef * launchCoef * rpmSoftCap * tcsMult * espMult * tvMult * extMult * thermMult * frontBalanceMult
      entry._activeDrive = true
      entry._pendingPropCoef = clamp(propCoef, 0, 1)
    end
  end

  -- Feed-forward analytical 500 kW (or configured) combined class power limiter at 2000 Hz
  local powerCapScale = 1.0
  if state.maxCombinedPowerKw and state.maxCombinedPowerKw > 0 then
    local projectedKw = 0
    for _, entry in ipairs(state.motors) do
      if entry._activeDrive and entry._pendingPropCoef > 0 then
        local dev = entry.device
        local motorAv = abs(dev.outputAV1 or 0)
        if motorAv > 1.0 then
          local rpmIdx = math.floor(motorAv * 9.5492966 + 0.5)
          local tCurve = dev.torqueCurve
          local curveTorque = (tCurve and (tCurve[rpmIdx] or tCurve[0])) or 0
          projectedKw = projectedKw + (curveTorque * entry._pendingPropCoef * motorAv) * 0.001
        end
      end
    end
    if projectedKw > state.maxCombinedPowerKw and projectedKw > 1 then
      powerCapScale = clamp(state.maxCombinedPowerKw / projectedKw, 0.05, 1.0)
    end
    local mainCtrl = controller.mainController
    local switched = mainCtrl and mainCtrl.isArcadeSwitched or false
    local driverThrottle = electrics.values.throttleOverride or clamp(input.throttle or 0, 0, 1)
    if switched and electrics.values.throttleOverride == nil and electrics.values.brakeOverride == nil then
      driverThrottle = clamp(input.brake or 0, 0, 1)
    end
    local demandedKw = projectedKw * driverThrottle
    state.powerLimitActive = (driverThrottle > 0.55) and ((powerCapScale < 0.995 and demandedKw >= state.maxCombinedPowerKw * 0.90) or (demandedKw >= state.maxCombinedPowerKw * 0.985))
  else
    state.powerLimitActive = false
  end

  for _, entry in ipairs(state.motors) do
    if entry._activeDrive then
      entry.device.torqueCoef = clamp(entry._pendingPropCoef * powerCapScale, 0, 1)
    end
  end
end

local function updateGFX(dt)
  if state.motorCount == 0 then
    discoverMotors()
  end

  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1
  local battery = findPrimaryBattery()
  updateAuxiliaryLoad(battery, ignitionOn, dt)

  local totalKw = 0
  for _, entry in ipairs(state.motors) do
    local dev = entry.device
    totalKw = totalKw + ((dev.outputTorque1 or 0) * (dev.outputAV1 or 0)) * 0.001
  end

  local batteryKwh = electrics.values.evBatteryKwh or 0
  local absSpeed = abs(electrics.values.wheelspeed or 0)
  if state.avgKwPerM == nil then
    state.avgKwPerM = 0.000192 -- 5.2 km/kWh baseline
  end
  if absSpeed > 3.0 and dt > 0 then
    local instKwhPerKm = max(totalKw, 0) / (absSpeed * 3.6)
    local blendedKmPerKwh = clamp(instKwhPerKm, 0.08, 0.55) * 0.001
    state.avgKwPerM = state.avgKwPerM + (blendedKmPerKwh - state.avgKwPerM) * min(1, dt * 0.15)
  end
  local estRangeKm = batteryKwh / max(state.avgKwPerM * 1000, 0.12)
  if state.rangeKmSmooth == nil then
    state.rangeKmSmooth = estRangeKm
  else
    state.rangeKmSmooth = state.rangeKmSmooth + (estRangeKm - state.rangeKmSmooth) * min(1, dt * 1.5)
  end

  local effectiveMaxKw = (state.maxCombinedPowerKw and state.maxCombinedPowerKw > 0) and min(state.totalMaxPowerKw, state.maxCombinedPowerKw) or state.totalMaxPowerKw
  electrics.values.evTotalMaxPowerKw = effectiveMaxKw
  electrics.values.evPowerLimitKw = state.maxCombinedPowerKw or 0
  electrics.values.evPowerLimited = state.powerLimitActive and 1 or 0
  electrics.values.evPowerKw = totalKw
  electrics.values.evPowerNeedle = clamp(abs(totalKw) / max(effectiveMaxKw, 100), 0, 1) * 7500
  electrics.values.evRangeKm = state.rangeKmSmooth
  electrics.values.evFrontDecoupled = state.isFrontDecoupled and 1 or 0
  electrics.values.evFrontPowerBalance = state.frontPowerBalanceScale * state.frontCornerBalanceScale
  electrics.values.evSpeedLimitKmh = state.topSpeedLimitMs and (state.topSpeedLimitMs * 3.6) or 0
end

local function clearRuntimeControls()
  state.maxCombinedPowerKw = nil
  state.powerLimitActive = false
  state.modeTorqueCap = 1
  state.topSpeedLimitMs = nil
  state.speedLimitCoef = 1
  state.launchActive = false
  state.launchHold = false
  state.tcsMultipliers = {}
  state.espMultipliers = {}
  state.tvMultipliers = {}
  state.perMotorMultipliers = {}
  state.thermalMotorMults = {}
  state.thermalGlobalCoef = 1
  state.rangeKmSmooth = nil
  state.avgKwPerM = nil
  state.pointTurnActive = false
  state.pointTurnCommands = {}
  state.frontDecoupleRequested = false
  state.isFrontDecoupled = false
  state.frontCornerBalanceScale = 1.0
end

local function reset()
  clearRuntimeControls()
  discoverMotors()
end

local function init(jbeamData)
  state.frontPowerBalanceScale = 1.0
  clearRuntimeControls()
  discoverMotors()
end

local function serialize()
  return {
    frontPowerBalanceScale = state.frontPowerBalanceScale
  }
end

local function deserialize(data)
  if data and type(data.frontPowerBalanceScale) == "number" then
    state.frontPowerBalanceScale = clamp(data.frontPowerBalanceScale, 0.0, 1.0)
  end
end

local function setModeTorqueCap(coef)
  state.modeTorqueCap = clamp(coef or 1, 0, 1)
end

local function setCombinedPowerLimitKw(limitKw)
  if limitKw and limitKw > 0 then
    state.maxCombinedPowerKw = limitKw
  else
    state.maxCombinedPowerKw = nil
  end
end

local function setTopSpeedLimitKmh(kmh)
  if kmh and kmh > 0 then
    state.topSpeedLimitMs = kmh / 3.6
  else
    state.topSpeedLimitMs = nil
  end
end

local function setLaunchState(active, hold)
  state.launchActive = active and true or false
  state.launchHold = hold and true or false
end

local function setTractionMultipliers(tcsTable, espTable)
  state.tcsMultipliers = tcsTable or {}
  state.espMultipliers = espTable or {}
end

local function setTorqueVectoringMultipliers(tvTable)
  state.tvMultipliers = tvTable or {}
end

local function setPerMotorThrottleMultipliers(multTable)
  state.perMotorMultipliers = multTable or {}
end

local function setThermalDerate(motorTable, globalCoef)
  state.thermalMotorMults = motorTable or {}
  state.thermalGlobalCoef = clamp(globalCoef or 1, 0.1, 1)
end

local function setPointTurnCommands(active, cmdTable)
  state.pointTurnActive = active and true or false
  state.pointTurnCommands = cmdTable or {}
end

local function setFrontDecoupled(enabled)
  state.frontDecoupleRequested = enabled and true or false
end

local function setFrontPowerBalanceScale(scale)
  state.frontPowerBalanceScale = clamp(tonumber(scale) or 1.0, 0.0, 1.0)
end

local function getFrontPowerBalanceScale()
  return state.frontPowerBalanceScale
end

local function setFrontCornerBalanceScale(scale)
  state.frontCornerBalanceScale = clamp(tonumber(scale) or 1.0, 0.25, 1.0)
end

local function getDrivetrainState()
  return {
    topology = state.topology,
    motorCount = state.motorCount,
    isQuad = state.isQuad,
    hasFrontMotor = state.hasFrontMotor,
    hasRearMotor = state.hasRearMotor,
    hasFrontDual = state.hasFrontDual,
    hasRearDual = state.hasRearDual,
    totalMaxPowerKw = state.totalMaxPowerKw,
    maxCombinedPowerKw = state.maxCombinedPowerKw,
    powerLimitActive = state.powerLimitActive,
    isFrontDecoupled = state.isFrontDecoupled,
    frontPowerBalanceScale = state.frontPowerBalanceScale,
    pointTurnActive = state.pointTurnActive
  }
end

local function getMotors()
  return state.motors
end

M.init = init
M.reset = reset
M.serialize = serialize
M.deserialize = deserialize
M.updateFixedStep = updateFixedStep
M.updateGFX = updateGFX
M.setModeTorqueCap = setModeTorqueCap
M.setCombinedPowerLimitKw = setCombinedPowerLimitKw
M.setTopSpeedLimitKmh = setTopSpeedLimitKmh
M.setLaunchState = setLaunchState
M.setTractionMultipliers = setTractionMultipliers
M.setTorqueVectoringMultipliers = setTorqueVectoringMultipliers
M.setPerMotorThrottleMultipliers = setPerMotorThrottleMultipliers
M.setThermalDerate = setThermalDerate
M.setPointTurnCommands = setPointTurnCommands
M.setFrontDecoupled = setFrontDecoupled
M.setFrontPowerBalanceScale = setFrontPowerBalanceScale
M.getFrontPowerBalanceScale = getFrontPowerBalanceScale
M.setFrontCornerBalanceScale = setFrontCornerBalanceScale
M.getDrivetrainState = getDrivetrainState
M.getMotors = getMotors

return M
