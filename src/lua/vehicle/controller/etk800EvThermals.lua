-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Thermal Management, Radiator Loop & Trailer Tow Load Controller (THM-01, THM-02, THM-08)

local M = {}
M.type = "auxiliary"
M.defaultOrder = 520

local min = math.min
local max = math.max
local abs = math.abs
local clamp = clamp

local state = {
  batteryCapacityKwh = 85,
  batteryChemistry = "liion",
  radiatorTier = "fallback",
  coolingWPerC = 420,
  fanMaxWPerC = 240,
  coolantMassKg = 8.0,
  hasRadiatorNode = false,
  radiatorDamaged = false,
  ambientTempC = 20,
  motorTempsC = {},
  inverterTempC = 28,
  batteryTempC = 24,
  coolantTempC = 24,
  fanDuty = 0,
  thermalDerate = 1,
  regenThermalDerate = 1,
  attachedCouplers = {},
  trailerAttached = false,
  fanSoundLoop = nil,
  isFanPlaying = false,
  derateWarned = false
}

local function readAmbientTempC()
  if obj and obj.getEnvTemperature then
    local k = obj:getEnvTemperature()
    if type(k) == "number" and k > 150 then
      return clamp(k - 273.15, -30, 50)
    end
  end
  return 20
end

local function findNodeIndex(candidates)
  if not v or not v.data or not v.data.nodes then
    return 0, false
  end
  for _, name in ipairs(candidates) do
    for cid, nd in pairs(v.data.nodes) do
      if nd.name == name then
        return cid, true
      end
    end
  end
  return 0, false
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

local function checkRadiatorDamaged()
  if not beamstate or not beamstate.deformGroupDamage then
    return false
  end
  local dmg = beamstate.deformGroupDamage["radiator_damage"]
  if dmg == nil then
    return false
  end
  if type(dmg) == "boolean" then
    return dmg
  end
  if type(dmg) == "number" then
    return dmg > 0.2
  end
  if type(dmg) == "table" then
    return (dmg.damage or 0) > 0.2
  end
  return false
end

local function notifyAirSuspensionTrailer(attached)
  local evAir = controller.getController("etk800EvAirSuspension")
  if evAir and evAir.setTrailerAttached then
    evAir.setTrailerAttached(attached)
  end
end

local function computeThermalStress(motorTempC, invTempC, batTempC)
  local mStress = max(0, (motorTempC - 20) / (115 - 20))
  local iStress = max(0, (invTempC - 20) / (95 - 20))
  local bStress = max(0, (batTempC - 20) / (52 - 20))
  return max(mStress, iStress, bStress)
end

local function mapHudWaterTemp(stress)
  if stress <= 1.0 then
    return clamp(56 + stress * (115 - 56), 56, 115)
  end
  return clamp(115 + (stress - 1.0) * 45, 115, 130)
end

local function mapTempNeedleGauge(stress)
  -- Piecewise linear onto ETK 800 analog gauge [71..171]: 20C->88, normal warm->118, derate->148, critical->168
  local n = clamp(stress / 1.30, 0, 1)
  if n <= 0.77 then
    return 88 + (n / 0.77) * 60
  end
  return 148 + ((n - 0.77) / 0.23) * 20
end

local function updateGFX(dt)
  if dt <= 0 then
    return
  end

  state.ambientTempC = readAmbientTempC()
  state.radiatorDamaged = state.hasRadiatorNode and checkRadiatorDamaged() or false

  local evDrive = controller.getController("etk800EvDrive")
  local evRegen = controller.getController("etk800EvRegenBrake")
  local motors = evDrive and evDrive.getMotors() or {}

  local absSpeed = abs(electrics.values.wheelspeed or 0)
  local airflowCoef = clamp(0.22 + absSpeed * 0.045, 0.22, 1.45)
  local effCoolingWPerC = state.radiatorDamaged and 55 or (state.coolingWPerC * airflowCoef)
  local effFanWPerC = state.radiatorDamaged and 0 or state.fanMaxWPerC

  local totalLossInvW = 0
  local totalBatPowerW = 0
  local peakMotorTempC = state.ambientTempC
  local motorThermalMults = {}

  for _, entry in ipairs(motors) do
    local dev = entry.device
    local mName = entry.name
    local tempC = state.motorTempsC[mName] or (state.ambientTempC + 4)

    local torque = abs(dev.outputTorque1 or 0)
    local av = abs(dev.outputAV1 or 0)
    local mechW = torque * av
    local maxKw = max(entry.maxPowerKw or 100, 80)
    local isHighRevTrack = (dev.maxRPM or 20000) >= 25000
    local ratedTorque = (dev.maxTorque and dev.maxTorque > 50) and dev.maxTorque or (isHighRevTrack and ((maxKw >= 130) and 318 or 212) or ((maxKw >= 180) and 430 or 212))
    local iFrac = torque / ratedTorque
    local copperLossW = (iFrac * iFrac) * (maxKw * 12.0)
    local ironLossW = mechW * 0.026 + av * 0.30
    local heatInW = copperLossW + ironLossW

    totalLossInvW = totalLossInvW + (iFrac * iFrac) * (maxKw * 5.0) + mechW * 0.012
    totalBatPowerW = totalBatPowerW + mechW + copperLossW + ironLossW

    -- Transfer to coolant loop + passive ambient radiation
    local coolantSinkW = max(0, tempC - state.coolantTempC) * (135 + state.coolingWPerC * 0.28)
    local airSinkW = max(0, tempC - state.ambientTempC) * (18 + absSpeed * 1.0)
    local motorCapJPerC = (maxKw >= 180) and 38000 or (isHighRevTrack and 30000 or 24000)
    tempC = clamp(tempC + ((heatInW - coolantSinkW - airSinkW) / motorCapJPerC) * dt, state.ambientTempC, 185)
    state.motorTempsC[mName] = tempC

    if tempC > peakMotorTempC then
      peakMotorTempC = tempC
    end

    -- Progressive motor derating 115C -> 155C down to 0.40
    local mDerate = 1.0 - clamp((tempC - 115) / 40, 0, 1) * 0.60
    motorThermalMults[mName] = mDerate
  end

  if #motors == 0 then
    peakMotorTempC = state.ambientTempC + 2
  end

  -- Inverter thermal model (scales with number of motor/inverter channels)
  local invCount = max(1, #motors)
  local invCapJPerC = invCount * 16000
  local invCoolW = max(0, state.inverterTempC - state.coolantTempC) * invCount * (110 + state.coolingWPerC * 0.18)
  local invAirW = max(0, state.inverterTempC - state.ambientTempC) * invCount * 14
  state.inverterTempC = clamp(state.inverterTempC + ((totalLossInvW - invCoolW - invAirW) / invCapJPerC) * dt, state.ambientTempC, 160)

  -- Battery thermal model (scaled by capacity & ETK Solid-State / Track Silicon-Anode low-R advantage)
  local capKwh = max(state.batteryCapacityKwh, 40)
  local isTrackSi = (state.batteryChemistry == "track_silicon")
  local isSolidState = (state.batteryChemistry == "solidstate")
  local rScale = isTrackSi and 0.52 or (isSolidState and 0.72 or 1.0)
  local cRate = (totalBatPowerW * 0.001) / capKwh
  local batHeatW = totalBatPowerW * (0.010 + clamp(cRate / 20, 0, 1) * 0.025) * rScale
  local batCoolW = max(0, state.batteryTempC - state.coolantTempC) * (150 + state.coolingWPerC * 0.25)
  local batAirW = max(0, state.batteryTempC - state.ambientTempC) * (24 + absSpeed * 1.1)
  local batCapJPerC = capKwh * 4800
  state.batteryTempC = clamp(state.batteryTempC + ((batHeatW - batCoolW - batAirW) / batCapJPerC) * dt, state.ambientTempC, 90)

  -- Liquid coolant loop & THM-08 tow margin threshold (-8C when trailer attached)
  local towMargin = state.trailerAttached and 8 or 0
  local fanMotorFrac = clamp((peakMotorTempC - (92 - towMargin)) / 24, 0, 1)
  local fanInvFrac = clamp((state.inverterTempC - (72 - towMargin)) / 22, 0, 1)
  local fanBatFrac = clamp((state.batteryTempC - (38 - towMargin)) / 12, 0, 1)
  state.fanDuty = clamp(max(fanMotorFrac, fanInvFrac, fanBatFrac), 0, 1)

  local totalLoopHeatInW = (peakMotorTempC - state.coolantTempC) * 75 + (state.inverterTempC - state.coolantTempC) * 55 + (state.batteryTempC - state.coolantTempC) * 90
  local radRejectW = max(0, state.coolantTempC - state.ambientTempC) * (effCoolingWPerC + effFanWPerC * state.fanDuty)
  local coolantCapJPerC = state.coolantMassKg * 3800
  state.coolantTempC = clamp(state.coolantTempC + ((totalLoopHeatInW - radRejectW) / max(coolantCapJPerC, 12000)) * dt, state.ambientTempC, 125)

  -- Global & regen derating (THM-01)
  local invDerate = 1.0 - clamp((state.inverterTempC - 95) / 35, 0, 1) * 0.55
  local batDerate = 1.0 - clamp((state.batteryTempC - 52) / 16, 0, 1) * 0.65
  local globalDerate = min(invDerate, batDerate)
  local batRegenDerate = 1.0 - clamp((state.batteryTempC - 54) / 14, 0, 1) * 0.75

  state.thermalDerate = min(globalDerate, 1)
  state.regenThermalDerate = batRegenDerate

  if evDrive and evDrive.setThermalDerate then
    evDrive.setThermalDerate(motorThermalMults, globalDerate)
  end
  if evRegen and evRegen.setThermalRegenCoef then
    evRegen.setThermalRegenCoef(batRegenDerate)
  end

  local worstMotorDerate = 1
  for _, md in pairs(motorThermalMults) do
    if md < worstMotorDerate then
      worstMotorDerate = md
    end
  end
  local effectiveMinDerate = min(globalDerate, worstMotorDerate)
  if effectiveMinDerate < 0.90 and not state.derateWarned then
    state.derateWarned = true
    guihooks.message("EV Thermal Protection Active: Power Derated", 4, "etk800ev.thermal")
  elseif effectiveMinDerate > 0.96 then
    state.derateWarned = false
  end

  -- Fan sound + auxiliary power drain from battery (cooling fan + trailer lights/draw)
  if state.fanSoundLoop then
    if state.fanDuty > 0.04 and (electrics.values.ignitionLevel or 0) > 1 then
      obj:setVolumePitch(state.fanSoundLoop, state.fanDuty * 0.38, 0.8 + state.fanDuty * 0.4)
      if not state.isFanPlaying then
        obj:cutSFX(state.fanSoundLoop)
        obj:playSFX(state.fanSoundLoop)
        state.isFanPlaying = true
      end
    elseif state.isFanPlaying then
      obj:stopSFX(state.fanSoundLoop)
      state.isFanPlaying = false
    end
  end

  if (electrics.values.ignitionLevel or 0) > 1 then
    local battery = findPrimaryBattery()
    if battery and battery.setStoredEnergy then
      local extraWatts = state.fanDuty * 420 + (state.trailerAttached and 180 or 0)
      if extraWatts > 0 then
        battery:setStoredEnergy(max(0, (battery.storedEnergy or 0) - extraWatts * dt))
      end
    end
  end

  local stress = computeThermalStress(peakMotorTempC, state.inverterTempC, state.batteryTempC)
  local hudTemp = mapHudWaterTemp(stress)

  electrics.values.evMotorTempC = peakMotorTempC
  electrics.values.evInverterTempC = state.inverterTempC
  electrics.values.evBatteryTempC = state.batteryTempC
  electrics.values.evThermalDerate = effectiveMinDerate
  electrics.values.evCoolingFanDuty = state.fanDuty
  electrics.values.evRadiatorDamaged = state.radiatorDamaged and 1 or 0
  electrics.values.evTrailerAttached = state.trailerAttached and 1 or 0
  electrics.values.evTempGauge = mapTempNeedleGauge(stress)
  electrics.values.watertemp = hudTemp
  electrics.values.oiltemp = hudTemp
end

local function onCouplerAttached(nodeId, obj2id, obj2nodeId, attachSpeed, attachEnergy)
  if obj2id and obj and obj2id ~= obj:getId() then
    state.attachedCouplers[nodeId] = obj2id
    local wasAttached = state.trailerAttached
    state.trailerAttached = true
    electrics.values.evTrailerAttached = 1
    notifyAirSuspensionTrailer(true)
    if not wasAttached then
      guihooks.message("Trailer Coupled: EV Tow Cooling & Auto-Leveling Active", 3.5, "etk800ev.tow")
    end
  end
end

local function onCouplerDetached(nodeId, obj2id, obj2nodeId, breakForce)
  if nodeId ~= nil then
    state.attachedCouplers[nodeId] = nil
  end
  local anyLeft = next(state.attachedCouplers) ~= nil
  state.trailerAttached = anyLeft
  electrics.values.evTrailerAttached = anyLeft and 1 or 0
  notifyAirSuspensionTrailer(anyLeft)
end

local function reset()
  state.ambientTempC = readAmbientTempC()
  state.motorTempsC = {}
  state.inverterTempC = state.ambientTempC + 6
  state.batteryTempC = state.ambientTempC + 3
  state.coolantTempC = state.ambientTempC + 2
  state.fanDuty = 0
  state.thermalDerate = 1
  state.regenThermalDerate = 1
  state.radiatorDamaged = false
  state.derateWarned = false
  state.attachedCouplers = {}
  state.trailerAttached = false
  notifyAirSuspensionTrailer(false)

  local evDrive = controller.getController("etk800EvDrive")
  if evDrive and evDrive.setThermalDerate then
    evDrive.setThermalDerate({}, 1)
  end
  local evRegen = controller.getController("etk800EvRegenBrake")
  if evRegen and evRegen.setThermalRegenCoef then
    evRegen.setThermalRegenCoef(1)
  end

  local resetMotor = state.ambientTempC + 4
  local resetStress = computeThermalStress(resetMotor, state.inverterTempC, state.batteryTempC)
  local resetHudTemp = mapHudWaterTemp(resetStress)
  electrics.values.evMotorTempC = resetMotor
  electrics.values.evInverterTempC = state.inverterTempC
  electrics.values.evBatteryTempC = state.batteryTempC
  electrics.values.evThermalDerate = 1
  electrics.values.evCoolingFanDuty = 0
  electrics.values.evRadiatorDamaged = 0
  electrics.values.evTrailerAttached = 0
  electrics.values.evTempGauge = mapTempNeedleGauge(resetStress)
  electrics.values.watertemp = resetHudTemp
  electrics.values.oiltemp = resetHudTemp
end

local function init(jbeamData)
  state.batteryCapacityKwh = jbeamData and jbeamData.batteryCapacityKwh or 85
  state.batteryChemistry = jbeamData and jbeamData.batteryChemistry or "liion"
  state.radiatorTier = jbeamData and jbeamData.radiatorTier or "fallback"
  state.coolingWPerC = jbeamData and jbeamData.coolingWPerC or 420
  state.fanMaxWPerC = jbeamData and jbeamData.fanMaxWPerC or 240
  state.coolantMassKg = jbeamData and jbeamData.coolantMassKg or 8.0

  reset()

  local initMotor = state.ambientTempC + 4
  local initStress = computeThermalStress(initMotor, state.inverterTempC, state.batteryTempC)
  local initHudTemp = mapHudWaterTemp(initStress)

  electrics.values.evMotorTempC = initMotor
  electrics.values.evInverterTempC = state.inverterTempC
  electrics.values.evBatteryTempC = state.batteryTempC
  electrics.values.evThermalDerate = 1
  electrics.values.evCoolingFanDuty = 0
  electrics.values.evRadiatorDamaged = 0
  electrics.values.evTrailerAttached = 0
  electrics.values.evTempGauge = mapTempNeedleGauge(initStress)
  electrics.values.watertemp = initHudTemp
  electrics.values.oiltemp = initHudTemp
end

local function initSounds()
  local radNode, found = findNodeIndex({ "rad1", "rad2", "f15" })
  state.hasRadiatorNode = found
  state.fanSoundLoop = obj:createSFXSource2("event:>Vehicle>Cooling Fan>Electric_05", "AudioDefaultLoop3D", "evCoolingFan", radNode, 0)
  state.isFanPlaying = false
end

local function resetSounds()
  if state.fanSoundLoop then
    obj:stopSFX(state.fanSoundLoop)
  end
  state.isFanPlaying = false
end

M.init = init
M.reset = reset
M.initSounds = initSounds
M.resetSounds = resetSounds
M.updateGFX = updateGFX
M.onCouplerAttached = onCouplerAttached
M.onCouplerDetached = onCouplerDetached

return M
