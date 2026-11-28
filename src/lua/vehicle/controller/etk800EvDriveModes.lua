-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Drive Modes, Launch Control, DSE Coordination & P08 Persistence

local M = {}
M.type = "auxiliary"
M.defaultOrder = 100100

local max = math.max
local abs = math.abs
local clamp = clamp

local MODES = {
  eco = {
    key = "eco",
    name = "Eco",
    summary = "40% Power | 110 km/h | Auto RWD",
    order = 10,
    torqueCap = 0.40,
    speedLimitKmh = 110,
    autoFrontDecouple = true,
    damperMode = "regular",
    swaybarMode = "regular",
    epsMult = 0.85,
    tcsEnabled = true,
    tcsSlip = 0.06,
    tcsMinThrottle = 0.08,
    espEnabled = true,
    espYawThresh = 0.35,
    espSlipThresh = 0.045,
    allowLaunch = false,
    adaptiveBrakeLights = true,
    color = "#2ECC71",
    buttonHex = "2ECC71"
  },
  comfort = {
    key = "comfort",
    name = "Comfort",
    summary = "75% Power | 110 km/h | Plush Ride",
    order = 20,
    torqueCap = 0.75,
    speedLimitKmh = 110,
    autoFrontDecouple = false,
    damperMode = "soft",
    swaybarMode = "soft",
    epsMult = 0.90,
    tcsEnabled = true,
    tcsSlip = 0.10,
    tcsMinThrottle = 0.12,
    espEnabled = true,
    espYawThresh = 0.45,
    espSlipThresh = 0.06,
    allowLaunch = false,
    adaptiveBrakeLights = true,
    color = "#238BE6",
    buttonHex = "238BE6"
  },
  sport = {
    key = "sport",
    name = "Sport",
    summary = "90% Power | Crisp | Lively TV | Launch Ready",
    order = 30,
    torqueCap = 0.90,
    speedLimitKmh = 0,
    autoFrontDecouple = false,
    damperMode = "regular",
    swaybarMode = "hard",
    epsMult = 1.12,
    tcsEnabled = true,
    tcsSlip = 0.15,
    tcsMinThrottle = 0.18,
    espEnabled = true,
    espYawThresh = 0.42,
    espSlipThresh = 0.065,
    sportTvAssist = true,
    tvFfMax = 0.42,
    tvHighSpeedMin = 0.32,
    tvUsBoostMax = 0.22,
    tvRevStabMax = 0.65,
    allowLaunch = true,
    adaptiveBrakeLights = true,
    color = "#F97316",
    buttonHex = "F97316"
  },
  race = {
    key = "race",
    name = "Race",
    summary = "100% Power | Balanced Performance ESP/TV | Active Aero",
    order = 40,
    isRaceMode = true,
    raceTier = 2,
    torqueCap = 1.00,
    speedLimitKmh = 0,
    autoFrontDecouple = false,
    damperMode = "hard",
    swaybarMode = "hard",
    epsMult = 1.22,
    tcsEnabled = true,
    tcsSlip = 0.105,
    tcsMinThrottle = 0.16,
    tcsCornerTrimF = 0.020,
    tcsCornerTrimR = 0.020,
    espEnabled = true,
    espYawThresh = 0.24,
    espSlipThresh = 0.042,
    espOsBrakeMax = 0.80,
    espUsBrakeMax = 0.35,
    espGlobalTrimStart = 0.45,
    tvFfMax = 0.70,
    tvHighSpeedMin = 0.42,
    tvUsBoostMax = 0.42,
    tvRevStabMax = 0.80,
    allowLaunch = true,
    adaptiveBrakeLights = false,
    color = "#DC2626",
    buttonHex = "DC2626"
  },
  gravel = {
    key = "gravel",
    name = "Gravel",
    summary = "60% Power | 110 km/h | Loose-Surface TCS",
    order = 50,
    torqueCap = 0.60,
    speedLimitKmh = 110,
    autoFrontDecouple = false,
    damperMode = "gravel",
    swaybarMode = "soft",
    epsMult = 0.85,
    tcsEnabled = true,
    tcsSlip = 0.28,
    tcsMinThrottle = 0.35,
    espEnabled = true,
    espYawThresh = 0.80,
    espSlipThresh = 0.16,
    allowLaunch = false,
    adaptiveBrakeLights = true,
    color = "#D97706",
    buttonHex = "D97706"
  },
  off = {
    key = "off",
    name = "Off",
    summary = "100% Power | ESC & TCS Off | Pure Mechanical",
    order = 60,
    torqueCap = 1.00,
    speedLimitKmh = 0,
    autoFrontDecouple = false,
    damperMode = "hard",
    swaybarMode = "hard",
    epsMult = 1.15,
    tcsEnabled = false,
    tcsSlip = 0.99,
    tcsMinThrottle = 1.00,
    espEnabled = false,
    espYawThresh = 2.0,
    espSlipThresh = 2.0,
    allowLaunch = true,
    adaptiveBrakeLights = false,
    color = "#9CA3AF",
    buttonHex = "9CA3AF"
  },
  track_balanced = {
    key = "track_balanced",
    name = "Race: Balanced",
    summary = "GT-E Circuit Pace | Balanced ESP/TV & High-Speed DRS",
    order = 1,
    isRaceMode = true,
    isTrackMode = true,
    raceTier = 2,
    torqueCap = 1.00,
    speedLimitKmh = 0,
    autoFrontDecouple = false,
    damperMode = "race_stiff",
    swaybarMode = "hard",
    epsMult = 1.24,
    tcsEnabled = true,
    tcsSlip = 0.11,
    tcsMinThrottle = 0.18,
    tcsCornerTrimF = 0.020,
    tcsCornerTrimR = 0.018,
    espEnabled = true,
    espYawThresh = 0.26,
    espSlipThresh = 0.046,
    espOsBrakeMax = 0.78,
    espUsBrakeMax = 0.38,
    espGlobalTrimStart = 0.48,
    tvFfMax = 0.76,
    tvHighSpeedMin = 0.46,
    tvUsBoostMax = 0.44,
    tvRevStabMax = 0.80,
    allowLaunch = true,
    adaptiveBrakeLights = false,
    color = "#EF4444",
    buttonHex = "EF4444"
  },
  track_corner = {
    key = "track_corner",
    name = "Race: Corner",
    summary = "Max Apex Turn-In | Agile Yaw TV | High-Downforce Aero",
    order = 2,
    isRaceMode = true,
    isTrackMode = true,
    raceTier = 3,
    torqueCap = 1.00,
    speedLimitKmh = 0,
    autoFrontDecouple = false,
    damperMode = "race_stiff",
    swaybarMode = "race_agile",
    epsMult = 1.28,
    tcsEnabled = true,
    tcsSlip = 0.125,
    tcsMinThrottle = 0.19,
    tcsCornerTrimF = 0.020,
    tcsCornerTrimR = 0.014,
    espEnabled = true,
    espYawThresh = 0.32,
    espSlipThresh = 0.056,
    espOsBrakeMax = 0.76,
    espUsBrakeMax = 0.45,
    espGlobalTrimStart = 0.52,
    tvFfMax = 0.84,
    tvHighSpeedMin = 0.54,
    tvUsBoostMax = 0.52,
    tvRevStabMax = 0.78,
    allowLaunch = true,
    adaptiveBrakeLights = false,
    color = "#F59E0B",
    buttonHex = "F59E0B"
  },
  track_straight = {
    key = "track_straight",
    name = "Race: Straight",
    summary = "High-Speed Stability | Low-Drag DRS >125 km/h + Airbrake",
    order = 3,
    isRaceMode = true,
    isTrackMode = true,
    raceTier = 4,
    torqueCap = 1.00,
    speedLimitKmh = 0,
    autoFrontDecouple = false,
    damperMode = "race_stiff",
    swaybarMode = "hard",
    epsMult = 1.26,
    tcsEnabled = true,
    tcsSlip = 0.105,
    tcsMinThrottle = 0.16,
    tcsCornerTrimF = 0.020,
    tcsCornerTrimR = 0.020,
    espEnabled = true,
    espYawThresh = 0.20,
    espSlipThresh = 0.036,
    espOsBrakeMax = 0.82,
    espUsBrakeMax = 0.30,
    espGlobalTrimStart = 0.44,
    tvFfMax = 0.68,
    tvHighSpeedMin = 0.14,
    tvUsBoostMax = 0.36,
    tvRevStabMax = 0.86,
    allowLaunch = true,
    adaptiveBrakeLights = false,
    color = "#38BDF8",
    buttonHex = "38BDF8"
  },
  track_off = {
    key = "track_off",
    name = "Off",
    summary = "Pure Mechanical | ESC, TCS & Auto-TV Off",
    order = 4,
    isRaceMode = false,
    isTrackMode = true,
    pureMechanical = true,
    torqueCap = 1.00,
    speedLimitKmh = 0,
    autoFrontDecouple = false,
    damperMode = "race_stiff",
    swaybarMode = "hard",
    epsMult = 1.22,
    tcsEnabled = false,
    tcsSlip = 0.99,
    tcsMinThrottle = 1.00,
    espEnabled = false,
    espYawThresh = 2.0,
    espSlipThresh = 2.0,
    allowLaunch = true,
    adaptiveBrakeLights = false,
    color = "#9CA3AF",
    buttonHex = "9CA3AF"
  }
}

local LAUNCH_HOLD_SECONDS = 2.0
local LAUNCH_WINDOW_SECONDS = 3.5

local FRONT_BALANCE_PRESETS = {
  { key = "full",         label = "100% Full",       scale = 1.00, order = 10 },
  { key = "sport",        label = "75% Sport",       scale = 0.75, order = 20 },
  { key = "rear",         label = "50% Rear-Bias",   scale = 0.50, order = 30 },
  { key = "rear_bias_25", label = "25% Drift-Bias",  scale = 0.25, order = 40 }
}

local state = {
  enabledModeKeys = {},
  enabledLookup = {},
  trackOnly = false,
  maxCombinedPowerKw = nil,
  pitLimitKmh = 80,
  pitLimiterActive = false,
  defaultModeKey = "comfort",
  activeModeKey = "comfort",
  activeModeIndex = 2,
  manualFrontDecouple = nil,
  launchStaging = false,
  launchTimer = 0,
  launchReady = false,
  launchLaunching = false,
  launchReleaseTimer = 0,
  basePowerSteeringCoef = nil,
  lastWrittenSteeringCoef = nil,
  hasRegisteredQuickAccess = false
}

local function buildEnabledModes()
  if state.trackOnly then
    state.enabledModeKeys = { "track_balanced", "track_corner", "track_straight", "track_off" }
  else
    state.enabledModeKeys = { "eco", "comfort", "sport", "race", "gravel", "off" }
  end

  state.enabledLookup = {}
  for idx, key in ipairs(state.enabledModeKeys) do
    state.enabledLookup[key] = idx
  end
end

local function safeSetControllerParams(name, params)
  local ctrl = controller.getController(name)
  if ctrl and ctrl.setParameters then
    ctrl.setParameters(params)
  end
end

local function resolveActuatorMode(dataKey, desiredMode, fallbackMode)
  if v and v.data and v.data[dataKey] and type(v.data[dataKey].modes) == "table" then
    for _, row in pairs(v.data[dataKey].modes) do
      if type(row) == "table" and (row[1] == desiredMode or row.name == desiredMode) then
        return desiredMode
      end
    end
  end
  return fallbackMode
end

local function updateSimplePowertrainButton(mode)
  if extensions.ui_simplePowertrainControl and extensions.ui_simplePowertrainControl.setButton then
    local pulse = (electrics.values.dseWarningPulse or 0) >= 1
    local btnColor = pulse and "343434" or mode.buttonHex
    extensions.ui_simplePowertrainControl.setButton(
      "dse",
      (state.trackOnly and "" or "EV Mode: ") .. mode.name,
      "powertrain_esc",
      btnColor,
      nil,
      "controller.getControllerSafe('driveModes').nextDriveMode()",
      nil,
      mode.key ~= state.defaultModeKey
    )
  end
end

local function applyFrontDecouple(mode)
  local evDrive = controller.getController("etk800EvDrive")
  if not evDrive then
    return
  end
  local wantDecouple = false
  if state.manualFrontDecouple ~= nil then
    wantDecouple = state.manualFrontDecouple
  else
    wantDecouple = mode.autoFrontDecouple and true or false
  end
  evDrive.setFrontDecoupled(wantDecouple)
end

local function cancelLaunchControl()
  state.launchStaging = false
  state.launchTimer = 0
  state.launchReady = false
  state.launchLaunching = false
  state.launchReleaseTimer = 0

  local evDrive = controller.getController("etk800EvDrive")
  local mode = MODES[state.activeModeKey]
  if evDrive then
    evDrive.setLaunchState(false, false)
    if mode then
      evDrive.setModeTorqueCap(mode.torqueCap)
    end
  end
  local evRegen = controller.getController("etk800EvRegenBrake")
  if evRegen then
    evRegen.setExternalRegenInhibit(false)
  end
  local evTv = controller.getController("etk800EvTractionTV")
  if evTv and evTv.setLaunchControlActive then
    evTv.setLaunchControlActive(false)
  end
  electrics.values.evLaunchControl = 0
end

local function setDriveMode(key, silent)
  if not key or not state.enabledLookup[key] or not MODES[key] then
    key = state.defaultModeKey
  end
  state.activeModeKey = key
  state.activeModeIndex = state.enabledLookup[key] or 1
  local mode = MODES[key]

  if not mode.allowLaunch then
    cancelLaunchControl()
  end

  local evDrive = controller.getController("etk800EvDrive")
  if evDrive then
    if evDrive.setCombinedPowerLimitKw then
      evDrive.setCombinedPowerLimitKw(state.maxCombinedPowerKw)
    end
    evDrive.setModeTorqueCap(mode.torqueCap)
    local effSpeedLimit = state.pitLimiterActive and state.pitLimitKmh or mode.speedLimitKmh
    evDrive.setTopSpeedLimitKmh(effSpeedLimit)
    if state.trackOnly then
      state.manualFrontDecouple = false
      evDrive.setFrontDecoupled(false)
    else
      applyFrontDecouple(mode)
    end
  end

  local evTv = controller.getController("etk800EvTractionTV")
  if evTv and evTv.setDriveModeProfile then
    evTv.setDriveModeProfile(mode)
  end

  local damperFallback = (mode.damperMode == "gravel" or mode.damperMode == "soft") and "soft" or (mode.damperMode == "regular" and "regular" or "hard")
  local swayFallback = (mode.swaybarMode == "soft") and "soft" or (mode.swaybarMode == "regular" and "regular" or "hard")
  local effDamperF = resolveActuatorMode("adaptiveFrontDamper", mode.damperMode, damperFallback)
  local effDamperR = resolveActuatorMode("adaptiveRearDamper", mode.damperMode, damperFallback)
  local effSwayF = resolveActuatorMode("adaptiveFrontSwayBar", mode.swaybarMode, swayFallback)
  local effSwayR = resolveActuatorMode("adaptiveRearSwayBar", mode.swaybarMode, swayFallback)

  safeSetControllerParams("adaptiveFrontDamper", { damperMode = effDamperF })
  safeSetControllerParams("adaptiveRearDamper", { damperMode = effDamperR })
  safeSetControllerParams("adaptiveFrontSwayBar", { torsionBarMode = effSwayF })
  safeSetControllerParams("adaptiveRearSwayBar", { torsionBarMode = effSwayR })
  safeSetControllerParams("adaptiveBrakeLights", { isEnabled = mode.adaptiveBrakeLights })
  safeSetControllerParams("gauge", { modeName = mode.name, modeColor = mode.color, modeKey = mode.key })

  local evAir = controller.getController("etk800EvAirSuspension")
  if evAir and evAir.setDriveModeProfile then
    local airProfile = {
      key = mode.key,
      damperMode = effDamperF,
      rearDamperMode = effDamperR,
      swaybarMode = effSwayF,
      rearSwaybarMode = effSwayR
    }
    evAir.setDriveModeProfile(airProfile)
  end

  electrics.values.evDriveMode = mode.key
  electrics.values.evDriveModeName = mode.name
  electrics.values.evDriveModeColor = mode.color
  electrics.values.evDriveModeIndex = state.activeModeIndex
  electrics.values.evTrackOnly = state.trackOnly and 1 or 0
  electrics.values.evPitLimiter = state.pitLimiterActive and 1 or 0

  updateSimplePowertrainButton(mode)

  if not silent then
    guihooks.message(string.format("%s%s (%s)", state.trackOnly and "" or "EV Mode: ", mode.name, mode.summary), 4, "etk800ev.driveMode")
  end
end

local function setPitLimiter(enabled, silent)
  state.pitLimiterActive = enabled and true or false
  local evDrive = controller.getController("etk800EvDrive")
  local mode = MODES[state.activeModeKey]
  if evDrive then
    local effSpeedLimit = state.pitLimiterActive and state.pitLimitKmh or (mode and mode.speedLimitKmh or 0)
    evDrive.setTopSpeedLimitKmh(effSpeedLimit)
  end
  electrics.values.evPitLimiter = state.pitLimiterActive and 1 or 0
  if not silent then
    guihooks.message(
      state.pitLimiterActive and string.format("PIT LIMITER: ON (%d km/h)", math.floor(state.pitLimitKmh)) or "PIT LIMITER: OFF",
      3,
      "etk800ev.pitLimiter"
    )
  end
end

local function togglePitLimiter()
  setPitLimiter(not state.pitLimiterActive, false)
end

local function nextDriveMode()
  local nextIdx = state.activeModeIndex + 1
  if nextIdx > #state.enabledModeKeys then
    nextIdx = 1
  end
  setDriveMode(state.enabledModeKeys[nextIdx], false)
end

local function previousDriveMode()
  local prevIdx = state.activeModeIndex - 1
  if prevIdx < 1 then
    prevIdx = #state.enabledModeKeys
  end
  setDriveMode(state.enabledModeKeys[prevIdx], false)
end

local function toggleFrontDecouple()
  if state.trackOnly then
    guihooks.message("AWD locked on Track DSE (Front Decoupler disabled).", 3, "etk800ev.decouple")
    return
  end
  local evDrive = controller.getController("etk800EvDrive")
  if not evDrive then
    return
  end
  local ds = evDrive.getDrivetrainState()
  if not (ds.hasFrontMotor and ds.hasRearMotor) then
    guihooks.message("Front Decoupler requires Front + Rear EV motors.", 3, "etk800ev.decouple")
    return
  end
  local current = ds.isFrontDecoupled
  state.manualFrontDecouple = not current
  local mode = MODES[state.activeModeKey]
  applyFrontDecouple(mode)
  guihooks.message(state.manualFrontDecouple and "Front E-Axle Decoupled (RWD Cruise)" or "Front E-Axle Engaged (AWD)", 3, "etk800ev.decouple")
end

local function readPhysicalPedals()
  local t = electrics.values.throttleOverride or clamp(input.throttle or 0, 0, 1)
  local b = electrics.values.brakeOverride or clamp(input.brake or 0, 0, 1)
  return t, b
end

local function updateLaunchControl(dt)
  local mode = MODES[state.activeModeKey]
  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1
  local gear = electrics.values.gear
  local evDrive = controller.getController("etk800EvDrive")
  local evRegen = controller.getController("etk800EvRegenBrake")
  local evTv = controller.getController("etk800EvTractionTV")
  local pointTurnActive = evDrive and evDrive.getDrivetrainState().pointTurnActive or false
  local gearEligible = (gear == "D") or (electrics.values.gearboxMode == "arcade" and gear == "N")

  if not mode.allowLaunch or not ignitionOn or not gearEligible or pointTurnActive or not evDrive then
    if state.launchStaging or state.launchReady or state.launchLaunching then
      cancelLaunchControl()
    end
    return
  end

  local rawThrottle, rawBrake = readPhysicalPedals()
  local speed = abs(electrics.values.wheelspeed or 0)

  if state.launchLaunching then
    state.launchReleaseTimer = state.launchReleaseTimer + dt
    if state.launchReleaseTimer >= LAUNCH_WINDOW_SECONDS or speed > 35.0 or rawThrottle < 0.25 or rawBrake > 0.25 then
      cancelLaunchControl()
      return
    end
    electrics.values.evLaunchControl = 3
    return
  end

  if speed < 1.2 and rawBrake >= 0.50 and rawThrottle >= 0.65 then
    local wasStaging = state.launchStaging
    state.launchStaging = true
    state.launchTimer = state.launchTimer + dt
    electrics.values.brake = max(electrics.values.brake or 0, 0.85)
    evDrive.setLaunchState(true, true)
    if evRegen then
      evRegen.setExternalRegenInhibit(true)
    end
    local evAir = controller.getController("etk800EvAirSuspension")
    local stanceReady = (not evAir) or (not evAir.isLaunchStanceReady) or evAir.isLaunchStanceReady() or state.launchTimer >= 4.0
    if state.launchTimer >= LAUNCH_HOLD_SECONDS and stanceReady then
      if not state.launchReady then
        guihooks.message("LAUNCH CONTROL READY — Release Brake!", 3, "etk800ev.launch")
      end
      state.launchReady = true
      electrics.values.evLaunchControl = 2
    else
      if not wasStaging then
        guihooks.message("Launch Control Staging (Hold Brake + Throttle 2s)...", 2, "etk800ev.launch")
      end
      electrics.values.evLaunchControl = 1
    end
  elseif state.launchReady and rawBrake < 0.15 and rawThrottle >= 0.40 then
    state.launchStaging = false
    state.launchReady = false
    state.launchLaunching = true
    state.launchReleaseTimer = 0
    evDrive.setModeTorqueCap(1.00)
    evDrive.setLaunchState(true, false)
    if evRegen then
      evRegen.setExternalRegenInhibit(false)
    end
    if evTv and evTv.setLaunchControlActive then
      evTv.setLaunchControlActive(true)
    end
    electrics.values.evLaunchControl = 3
    guihooks.message("LAUNCH CONTROL ACTIVE!", 2, "etk800ev.launch")
  elseif state.launchStaging or state.launchReady then
    cancelLaunchControl()
  else
    electrics.values.evLaunchControl = 0
  end
end

local function applyAdaptiveEpsScale(mode)
  if not controller.getController("powerSteering") or not hydros or hydros.wheelPowerSteeringCoef == nil then
    return
  end
  local cur = hydros.wheelPowerSteeringCoef
  if state.lastWrittenSteeringCoef == nil or abs(cur - state.lastWrittenSteeringCoef) > 1e-4 then
    state.basePowerSteeringCoef = cur
  end
  local scaled = clamp((state.basePowerSteeringCoef or cur) * mode.epsMult, 0.15, 1.50)
  hydros.wheelPowerSteeringCoef = scaled
  state.lastWrittenSteeringCoef = scaled
end

local function registerQuickAccessMenu()
  if not core_quickAccess or state.hasRegisteredQuickAccess then
    return
  end
  state.hasRegisteredQuickAccess = true

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/",
    generator = function(entries)
      local mode = MODES[state.activeModeKey]
      table.insert(entries, {
        title = state.trackOnly and "Track Drive Map" or "EV Drive Mode",
        desc = mode and mode.name or (state.trackOnly and "Race: Balanced" or "Comfort"),
        ["goto"] = "/root/playerVehicle/vehicleFeatures/etk800_ev_drivemodes/",
        icon = "powertrain_esc",
        priority = 20,
        uniqueID = "etk800_ev_drivemodes"
      })

      local evDrive = controller.getController("etk800EvDrive")
      if evDrive then
        local ds = evDrive.getDrivetrainState()
        if ds.hasFrontMotor and ds.hasRearMotor then
          local curScale = evDrive.getFrontPowerBalanceScale and evDrive.getFrontPowerBalanceScale() or 1.0
          table.insert(entries, {
            title = "EV Front Power Balance",
            desc = string.format("%d%% Front Axle", math.floor(curScale * 100 + 0.5)),
            ["goto"] = "/root/playerVehicle/vehicleFeatures/etk800_ev_front_balance/",
            icon = "powertrain_awd",
            priority = 23,
            uniqueID = "etk800_ev_front_balance"
          })
        end
      end

      if state.trackOnly then
        table.insert(entries, {
          title = string.format("Pit Speed Limiter (%d km/h)", math.floor(state.pitLimitKmh)),
          desc = state.pitLimiterActive and "ACTIVE" or "OFF",
          icon = "powertrain_esc",
          color = state.pitLimiterActive and "#F59E0B" or nil,
          priority = 22,
          onSelect = function()
            togglePitLimiter()
            return { "reload" }
          end
        })
      else
        if evDrive then
          local ds = evDrive.getDrivetrainState()
          if ds.hasFrontMotor and ds.hasRearMotor then
            table.insert(entries, {
              title = "Front E-Axle Decoupler",
              desc = ds.isFrontDecoupled and "Decoupled (RWD Cruise)" or "Engaged (AWD)",
              icon = "powertrain_awd",
              color = ds.isFrontDecoupled and "#ff6600" or nil,
              priority = 22,
              onSelect = function()
                toggleFrontDecouple()
                return { "reload" }
              end
            })
          end
        end
      end
    end
  })

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/etk800_ev_front_balance/",
    generator = function(entries)
      local evDrive = controller.getController("etk800EvDrive")
      if not evDrive or not evDrive.setFrontPowerBalanceScale then
        return
      end
      local curScale = evDrive.getFrontPowerBalanceScale and evDrive.getFrontPowerBalanceScale() or 1.0
      for _, preset in ipairs(FRONT_BALANCE_PRESETS) do
        local e = {
          title = preset.label,
          icon = "powertrain_awd",
          priority = preset.order,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_front_balance" },
          onSelect = function()
            evDrive.setFrontPowerBalanceScale(preset.scale)
            guihooks.message("EV Front Power Balance: " .. preset.label, 3, "etk800ev.frontBalance")
            return { "reload" }
          end
        }
        if abs(curScale - preset.scale) < 0.03 then
          e.color = "#ff6600"
        end
        table.insert(entries, e)
      end
    end
  })

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/etk800_ev_drivemodes/",
    generator = function(entries)
      for idx, key in ipairs(state.enabledModeKeys) do
        local mode = MODES[key]
        local e = {
          title = mode.name,
          desc = mode.summary,
          icon = "powertrain_esc",
          priority = idx * 10,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_drivemodes" },
          onSelect = function()
            setDriveMode(key, false)
            return { "reload" }
          end
        }
        if state.activeModeKey == key then
          e.color = "#ff6600"
        end
        table.insert(entries, e)
      end
    end
  })
end

local function updateTrackCornerFrontBalance()
  local evDrive = controller.getController("etk800EvDrive")
  if not evDrive or not evDrive.setFrontCornerBalanceScale then
    return
  end
  if not state.trackOnly or state.activeModeKey == "track_off" or state.launchStaging or state.launchReady or state.launchLaunching then
    evDrive.setFrontCornerBalanceScale(1.0)
    return
  end
  local absSteer = abs(electrics.values.steering_input or 0)
  local latG = abs((sensors and sensors.gx2) or 0)
  local steerLoad = clamp((absSteer - 0.06) / 0.28, 0, 1)
  local latLoad = clamp((latG - 4.0) / 10.0, 0, 1)
  local cornerLoad = max(steerLoad, latLoad)
  local floorScale = (state.activeModeKey == "track_corner") and 0.50 or 0.62
  local targetScale = 1.0 - cornerLoad * (1.0 - floorScale)
  evDrive.setFrontCornerBalanceScale(targetScale)
end

local function updateGFX(dt)
  updateLaunchControl(dt)
  updateTrackCornerFrontBalance()

  local mode = MODES[state.activeModeKey]
  applyAdaptiveEpsScale(mode)
  updateSimplePowertrainButton(mode)

  -- Ensure strong-regen brake lights always illuminate even in Sport+/Drift/Off modes (REG-08)
  if (electrics.values.evRegenBrakeLights or 0) > 0.5 then
    electrics.values.brakelights = max(electrics.values.brakelights or 0, 1)
  end
end

local function updateSimpleControlButtons()
  local mode = MODES[state.activeModeKey]
  if mode then
    updateSimplePowertrainButton(mode)
  end
end

local function reset()
  state.pitLimiterActive = false
  state.launchStaging = false
  state.launchTimer = 0
  state.launchReady = false
  state.launchLaunching = false
  state.launchReleaseTimer = 0
  state.basePowerSteeringCoef = nil
  state.lastWrittenSteeringCoef = nil
end

local function resetLastStage()
  -- Preserve selected mode across Ctrl+R reset after re-validating capability (P08)
  setDriveMode(state.activeModeKey, true)
end

local function init(jbeamData)
  state.trackOnly = jbeamData and jbeamData.trackOnly == true or false
  local limKw = (jbeamData and tonumber(jbeamData.maxCombinedPowerKw))
    or (v and v.data and v.data.driveModes and tonumber(v.data.driveModes.maxCombinedPowerKw))
    or nil
  state.maxCombinedPowerKw = (limKw and limKw > 0) and limKw or nil
  state.pitLimitKmh = (jbeamData and tonumber(jbeamData.pitLimitKmh)) or 80
  state.pitLimiterActive = false
  buildEnabledModes()

  local fallbackDefault = state.trackOnly and "track_balanced" or "comfort"
  local reqDefault = jbeamData and jbeamData.defaultMode or fallbackDefault
  state.defaultModeKey = state.enabledLookup[reqDefault] and reqDefault or fallbackDefault
  state.activeModeKey = state.defaultModeKey
  state.activeModeIndex = state.enabledLookup[state.activeModeKey] or 1
  state.manualFrontDecouple = nil
  state.basePowerSteeringCoef = nil
  state.lastWrittenSteeringCoef = nil
  reset()
  registerQuickAccessMenu()
end

local function initLastStage()
  setDriveMode(state.activeModeKey, true)
end

local function serialize()
  return {
    activeModeKey = state.activeModeKey,
    manualFrontDecouple = state.manualFrontDecouple,
    pitLimiterActive = state.pitLimiterActive
  }
end

local function deserialize(data)
  if not data then
    return
  end
  state.manualFrontDecouple = data.manualFrontDecouple
  state.pitLimiterActive = data.pitLimiterActive and true or false
  if data.activeModeKey and state.enabledLookup[data.activeModeKey] then
    setDriveMode(data.activeModeKey, true)
  else
    setDriveMode(state.defaultModeKey, true)
  end
end

local function getCurrentMode()
  return MODES[state.activeModeKey]
end

M.init = init
M.initLastStage = initLastStage
M.reset = reset
M.resetLastStage = resetLastStage
M.updateGFX = updateGFX
M.serialize = serialize
M.deserialize = deserialize
M.updateSimpleControlButtons = updateSimpleControlButtons
M.setDriveMode = setDriveMode
M.setPitLimiter = setPitLimiter
M.togglePitLimiter = togglePitLimiter
M.nextDriveMode = nextDriveMode
M.previousDriveMode = previousDriveMode
M.toggleESCMode = nextDriveMode
M.nextESCMode = nextDriveMode
M.previousESCMode = previousDriveMode
M.toggleFrontDecouple = toggleFrontDecouple
M.getCurrentMode = getCurrentMode

return M
