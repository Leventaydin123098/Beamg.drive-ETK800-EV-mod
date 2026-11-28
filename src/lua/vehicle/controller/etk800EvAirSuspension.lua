-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Adaptive & Track Air Suspension + Blade ARB Controller (SUS-01..06, SUS-11, SUS-12, THM-08)

local M = {}
M.type = "auxiliary"
M.defaultOrder = 540

local min = math.min
local max = math.max
local abs = math.abs
local floor = math.floor
local clamp = clamp

local PRESETS = {
  auto = { key = "auto", name = "Auto", order = 1 },
  low  = { key = "low",  name = "Low",  offsetMm = -15, order = 2 },
  high = { key = "high", name = "High", offsetMm = 45, xcOffsetMm = 55, maxSpeedMs = 22.222, order = 3 }
}
local PRESET_ORDER = { "auto", "low", "high" }

local TRACK_PRESETS = {
  track     = { key = "track",     name = "TRACK",     badge = "TRK",  desc = "0 / 0 mm (Garage Baseline & Rake)",           frontMm = 0,   rearMm = 0,   springMult = 1.00, fastBumpMult = 1.00, order = 1 },
  aero_drop = { key = "aero_drop", name = "AERO DROP", badge = "AERO", desc = "-14 / -10 mm (+4 mm Aero Rake)",              frontMm = -14, rearMm = -10, springMult = 1.12, fastBumpMult = 1.05, order = 2 },
  kerb      = { key = "kerb",      name = "KERB",      badge = "KERB", desc = "+15 / +15 mm (Kerb Clearance & Blow-Off)",    frontMm = 15,  rearMm = 15,  springMult = 0.88, fastBumpMult = 0.72, order = 3 },
  pit_jack  = { key = "pit_jack",  name = "PIT JACK",  badge = "JACK", desc = "+55 / +55 mm (Pit Lift, Auto-Drop >35 km/h)", frontMm = 55,  rearMm = 55,  springMult = 1.05, fastBumpMult = 1.00, maxSpeedMs = 9.722, order = 4 }
}
local TRACK_PRESET_ORDER = { "track", "aero_drop", "kerb", "pit_jack" }

local TRACK_PLATFORM_NAMES = {
  active = "ACTIVE TRACK PLATFORM",
  pure   = "PURE PNEUMATIC"
}

local BLADE_POS_MIN = 1
local BLADE_POS_MAX = 5

local MODE_HEIGHT_MM = {
  comfort        = 6,
  eco            = 0,
  sport          = -8,
  race           = -12,
  gravel         = 32,
  off            = -10,
  track_balanced = -24,
  track_corner   = -24,
  track_straight = -26,
  track_off      = -18
}

local MODE_HIGHWAY_DROP = {
  comfort        = { dropMm = -6, onSpeedMs = 23.611, offSpeedMs = 19.444 },
  eco            = { dropMm = -8, onSpeedMs = 23.611, offSpeedMs = 19.444 },
  sport          = { dropMm = -4, onSpeedMs = 33.333, offSpeedMs = 27.778 },
  race           = { dropMm = -3, onSpeedMs = 33.333, offSpeedMs = 27.778 },
  track_balanced = { dropMm = -4, onSpeedMs = 33.333, offSpeedMs = 27.778 },
  track_corner   = { dropMm = -4, onSpeedMs = 33.333, offSpeedMs = 27.778 },
  track_straight = { dropMm = -4, onSpeedMs = 33.333, offSpeedMs = 27.778 }
}

local MODE_SPRING_MULT = {
  comfort        = 0.78,
  eco            = 0.92,
  sport          = 1.35,
  race           = 2.05,
  gravel         = 0.80,
  off            = 1.50,
  track_balanced = 1.88,
  track_corner   = 1.95,
  track_straight = 1.80,
  track_off      = 1.50
}

local MODE_PITCH_CTRL_GAIN = {
  sport          = 0.55,
  race           = 1.00,
  track_balanced = 1.00,
  track_corner   = 1.00,
  track_straight = 1.00
}

local NOSE_LIFT_MM = 45
local NOSE_LIFT_ENGAGE_MAX_MS = 40.0 / 3.6
local NOSE_LIFT_RETRACT_MS = 45.0 / 3.6
local PARK_KNEEL_MM = -12
local PARK_KNEEL_HOLD_SEC = 1.5
local LAUNCH_FRONT_SPRING_MULT = 1.45
local LAUNCH_REAR_SPRING_MULT = 2.60
local STREET_SELF_LEVEL_REF_CORNER_N = 450.0 * 9.81

-- Preserved across Ctrl+R reset(), reset only on new vehicle spawn/Lua VM init (SUS-06)
local persistentPrefs = {
  initialized = false,
  presetKey = "auto",
  manualFrontMm = 0,
  manualRearMm = 0,
  parkKneelEnabled = true,
  trackPlatformMode = "active",
  frontBladePos = nil,
  rearBladePos = nil
}

local state = {
  active = false,
  frontAirEnabled = false,
  rearAirEnabled = false,
  frontTrackAir = false,
  rearTrackAir = false,
  trackAirEnabled = false,
  disableParkKneel = false,
  disableAutoNoseLift = false,
  frontProfile = "standard",
  rearProfile = "standard",
  frontMinMm = -30,
  frontMaxMm = 60,
  rearMinMm = -30,
  rearMaxMm = 45,
  staticRakeMm = 0,
  frontBladeArb = false,
  rearBladeArb = false,
  frontBladeInitPos = 3,
  rearBladeInitPos = 3,
  hasBladeArb = false,
  activeModeKey = "comfort",
  activeDamperMode = "regular",
  activeRearDamperMode = "regular",
  activeSwaybarMode = "regular",
  activeRearSwaybarMode = "regular",
  trailerAttached = false,
  springs = {},
  shocks = {},
  bladeArbs = {},
  currentFrontDeltaM = 0,
  currentRearDeltaM = 0,
  activeOffsetFrontM = 0,
  activeOffsetRearM = 0,
  currentHeightMmF = 0,
  currentHeightMmR = 0,
  aeroHeaveMm = 0,
  antiDiveIntensity = 0,
  antiSquatIntensity = 0,
  prevVFwd = 0,
  noseLiftRequested = false,
  noseLiftActive = false,
  highwayLowered = false,
  hasMovedOrShifted = false,
  parkKneelHoldTimer = 0,
  parkKneelActive = false,
  launchRearDampActive = false,
  frontSmoother = nil,
  rearSmoother = nil,
  activeOffsetFrontSmoother = nil,
  activeOffsetRearSmoother = nil,
  longAccelSmoother = nil,
  pumpSoundLoop = nil,
  releaseSoundLoop = nil,
  isPumpPlaying = false,
  isReleasePlaying = false,
  hasRegisteredQuickAccess = false
}

local function bladeMult(pos)
  local p = clamp(floor((tonumber(pos) or 3) + 0.5), BLADE_POS_MIN, BLADE_POS_MAX)
  return 0.55 + (p * 0.15)
end

local function activePresetTable()
  return state.trackAirEnabled and TRACK_PRESETS or PRESETS
end

local function activePresetOrder()
  return state.trackAirEnabled and TRACK_PRESET_ORDER or PRESET_ORDER
end

local function findNodeIndex(candidates)
  if not v or not v.data or not v.data.nodes then
    return 0
  end
  for _, name in ipairs(candidates) do
    for cid, nd in pairs(v.data.nodes) do
      if nd.name == name then
        return cid
      end
    end
  end
  return 0
end

local function computeAxleCornerForcesN()
  local frontY = -1.36
  local rearY = 1.45
  local fSum, fCnt, rSum, rCnt = 0, 0, 0, 0
  if v and v.data and v.data.nodes then
    for _, nd in pairs(v.data.nodes) do
      local y = (nd.pos and nd.pos.y) or nd.posY
      if type(y) == "number" then
        if nd.name == "fh1l" or nd.name == "fh1r" or nd.name == "fw1l" or nd.name == "fw1r" then
          fSum = fSum + y
          fCnt = fCnt + 1
        elseif nd.name == "rh1l" or nd.name == "rh1r" or nd.name == "rw1l" or nd.name == "rw1r" then
          rSum = rSum + y
          rCnt = rCnt + 1
        end
      end
    end
  end
  if fCnt > 0 then frontY = fSum / fCnt end
  if rCnt > 0 then rearY = rSum / rCnt end
  local wheelbase = max(rearY - frontY, 1.5)

  local totalMass = 0
  local frontMass = 0
  local rearMass = 0
  if v and v.data and v.data.nodes then
    for _, nd in pairs(v.data.nodes) do
      local w = nd.nodeWeight
      if type(w) == "number" and w > 0 then
        local y = (nd.pos and nd.pos.y) or nd.posY or 0.0
        local rearFrac = clamp((y - frontY) / wheelbase, -0.35, 1.35)
        totalMass = totalMass + w
        rearMass = rearMass + w * rearFrac
        frontMass = frontMass + w * (1.0 - rearFrac)
      end
    end
  end
  if totalMass < 500 then
    local fallbackCorner = 1800 * 9.81 * 0.25
    return fallbackCorner, fallbackCorner
  end
  local frontCornerN = max(frontMass, totalMass * 0.25) * 9.81 * 0.5
  local rearCornerN = max(rearMass, totalMass * 0.25) * 9.81 * 0.5
  return frontCornerN, rearCornerN
end

local function applyBladeArb(axle)
  local arb = state.bladeArbs[axle]
  if not arb then
    return
  end
  local pos = (axle == "F") and (persistentPrefs.frontBladePos or state.frontBladeInitPos) or (persistentPrefs.rearBladePos or state.rearBladeInitPos)
  pos = clamp(floor((tonumber(pos) or 3) + 0.5), BLADE_POS_MIN, BLADE_POS_MAX)
  local desiredSpring = arb.nominalSpring * bladeMult(pos)
  if abs(desiredSpring - arb.appliedSpring) > 0.5 then
    obj:setTorsionbarSpringDamp(arb.cid, desiredSpring, arb.baseDamp)
    arb.appliedSpring = desiredSpring
  end
end

local function applyAllBladeArbs()
  if state.bladeArbs.F then
    applyBladeArb("F")
  end
  if state.bladeArbs.R then
    applyBladeArb("R")
  end
end

local function discoverBeams()
  state.springs = {}
  state.shocks = {}
  state.bladeArbs = {}
  state.hasBladeArb = false

  if not v or not v.data or not v.data.beams then
    state.active = false
    return
  end

  local springDefs = {
    FL = "spring_FL",
    FR = "spring_FR",
    RL = "spring_RL",
    RR = "spring_RR"
  }
  local shockDefs = {
    FL = "shock_FL",
    FR = "shock_FR",
    RL = "shock_RL",
    RR = "shock_RR"
  }

  local beamByName = {}
  for _, bm in pairs(v.data.beams) do
    if bm.name and bm.cid then
      beamByName[bm.name] = bm
    end
  end

  local frontCornerForceN, rearCornerForceN = computeAxleCornerForcesN()

  for corner, bName in pairs(springDefs) do
    local isFront = (corner == "FL" or corner == "FR")
    local enabled = (isFront and state.frontAirEnabled) or ((not isFront) and state.rearAirEnabled)
    local bm = beamByName[bName]
    if enabled and bm then
      local refLen = obj:getBeamRefLength(bm.cid)
      local baseRatio = state.trackAirEnabled and (obj:getBeamLengthRefRatio(bm.cid) or 1.0) or 1.0
      if refLen and refLen > 0.05 then
        local baseSpring = bm.beamSpring or (state.trackAirEnabled and 92000 or 42000)
        local motionRatioFactor = isFront and 1.0 or 1.087
        local axleCornerN = isFront and frontCornerForceN or rearCornerForceN
        local staticCompM = clamp((axleCornerN * motionRatioFactor) / max(baseSpring, 15000), 0.015, 0.220)
        local axleLoadDeltaM = 0
        if not state.trackAirEnabled then
          axleLoadDeltaM = clamp(((axleCornerN - STREET_SELF_LEVEL_REF_CORNER_N) * motionRatioFactor) / max(baseSpring, 15000), -0.025, 0.035)
        end
        state.springs[corner] = {
          corner = corner,
          axle = isFront and "F" or "R",
          cid = bm.cid,
          refLen = refLen,
          baseRatio = baseRatio or 1.0,
          staticCompM = staticCompM,
          axleLoadDeltaM = axleLoadDeltaM,
          baseSpring = baseSpring,
          baseDamp = bm.beamDamp or 0,
          appliedSpring = baseSpring,
          sustainedStiffMult = 1.0,
          targetSustainedStiff = 1.0,
          lastRatio = baseRatio or 1.0
        }
      end
    end
  end

  for corner, bName in pairs(shockDefs) do
    local bm = beamByName[bName]
    if bm and bm.cid then
      local isFront = (corner == "FL" or corner == "FR")
      local baseBump = bm.beamDamp or (isFront and 7400 or 6500)
      local baseRebound = bm.beamDampRebound or (isFront and 9200 or 8800)
      local baseBumpFast = bm.beamDampFast or (baseBump * 0.33)
      local baseReboundFast = bm.beamDampReboundFast or (baseRebound * 0.33)
      local baseVelSplit = bm.beamDampVelocitySplit or 0.25
      state.shocks[corner] = {
        corner = corner,
        axle = isFront and "F" or "R",
        cid = bm.cid,
        baseBump = baseBump,
        baseRebound = baseRebound,
        baseBumpFast = baseBumpFast,
        baseReboundFast = baseReboundFast,
        baseVelSplit = baseVelSplit,
        appliedBump = baseBump,
        appliedRebound = baseRebound,
        appliedBumpFast = baseBumpFast,
        appliedReboundFast = baseReboundFast,
        appliedVelSplit = baseVelSplit
      }
    end
  end

  if v.data.torsionbars then
    local tbByName = {}
    for _, tb in pairs(v.data.torsionbars) do
      if tb.name and tb.cid then
        tbByName[tb.name] = tb
      end
    end
    local bladeDefs = {
      { axle = "F", name = "evBladeArbF", enabled = state.frontBladeArb, initPos = state.frontBladeInitPos },
      { axle = "R", name = "evBladeArbR", enabled = state.rearBladeArb,  initPos = state.rearBladeInitPos }
    }
    for _, def in ipairs(bladeDefs) do
      local tb = tbByName[def.name]
      if def.enabled and tb and tb.cid and type(tb.spring) == "number" and tb.spring > 0 then
        local initMult = bladeMult(def.initPos)
        local nominalSpring = tb.spring / max(initMult, 0.35)
        state.bladeArbs[def.axle] = {
          axle = def.axle,
          cid = tb.cid,
          nominalSpring = nominalSpring,
          baseDamp = tb.damp or 12,
          appliedSpring = tb.spring
        }
      end
    end
  end

  state.hasBladeArb = (state.bladeArbs.F ~= nil or state.bladeArbs.R ~= nil)
  state.active = (next(state.springs) ~= nil)
end

local function applyShockDamperIfChanged(sh, bump, rebound, bumpFast, reboundFast, velSplit)
  if abs(bump - sh.appliedBump) > 80
    or abs(rebound - sh.appliedRebound) > 80
    or abs(bumpFast - sh.appliedBumpFast) > 80
    or abs(reboundFast - sh.appliedReboundFast) > 80
    or abs(velSplit - sh.appliedVelSplit) > 0.01 then
    obj:setBoundedBeamDamp(sh.cid, bump, rebound, bumpFast, reboundFast, velSplit, velSplit)
    sh.appliedBump = bump
    sh.appliedRebound = rebound
    sh.appliedBumpFast = bumpFast
    sh.appliedReboundFast = reboundFast
    sh.appliedVelSplit = velSplit
  end
end

local function restoreTrackBaseDampers()
  for _, sh in pairs(state.shocks) do
    applyShockDamperIfChanged(sh, sh.baseBump, sh.baseRebound, sh.baseBumpFast, sh.baseReboundFast, sh.baseVelSplit)
  end
end

local function applyLaunchRearDampers()
  if not state.active or state.trackAirEnabled then
    return
  end
  for _, sh in pairs(state.shocks) do
    if sh.axle == "R" then
      local bm = v.data.beams[sh.cid]
      if bm then
        local bump = (bm.beamDamp or 6500) * 2.30
        local bumpFast = (bm.beamDampFast or 1700) * 1.75
        local rebound = (bm.beamDampRebound or 8800) * 2.05
        local reboundFast = (bm.beamDampReboundFast or 2950) * 1.50
        local velSplit = (bm.beamDampVelocitySplit or 0.25) * 1.45
        obj:setBoundedBeamDamp(sh.cid, bump, rebound, bumpFast, reboundFast, velSplit, velSplit)
      end
    end
  end
  state.launchRearDampActive = true
end

local function applyAdaptiveSwaybars(frontMode, rearMode)
  local fsb = controller.getController("adaptiveFrontSwayBar")
  if fsb and fsb.setParameters and not state.bladeArbs.F then
    fsb.setParameters({ torsionBarMode = frontMode })
  end
  local rsb = controller.getController("adaptiveRearSwayBar")
  if rsb and rsb.setParameters and not state.bladeArbs.R then
    rsb.setParameters({ torsionBarMode = rearMode or frontMode })
  end
end

local function restoreAdaptiveDampers()
  if state.trackAirEnabled then
    restoreTrackBaseDampers()
    state.launchRearDampActive = false
    return
  end
  local fd = controller.getController("adaptiveFrontDamper")
  if fd and fd.setParameters then
    fd.setParameters({ damperMode = state.activeDamperMode })
  end
  local rd = controller.getController("adaptiveRearDamper")
  if rd and rd.setParameters then
    rd.setParameters({ damperMode = state.activeRearDamperMode or state.activeDamperMode })
  end
  if (electrics.values.evLaunchControl or 0) >= 1 then
    applyLaunchRearDampers()
  else
    state.launchRearDampActive = false
  end
end

local function readDriverPedals()
  local mainCtrl = controller.mainController
  local switched = mainCtrl and mainCtrl.isArcadeSwitched or false
  local t = electrics.values.throttleOverride or clamp(input.throttle or 0, 0, 1)
  local b = electrics.values.brakeOverride or clamp(input.brake or 0, 0, 1)
  if switched and electrics.values.throttleOverride == nil and electrics.values.brakeOverride == nil then
    t, b = b, t
  end
  return t, b
end

local function setNoseLift(enabled, silent)
  if not state.active or state.trackAirEnabled then
    state.noseLiftRequested = false
    state.noseLiftActive = false
    return
  end
  local want = enabled and true or false
  if want then
    local absSpeed = abs(electrics.values.wheelspeed or 0)
    if absSpeed > NOSE_LIFT_ENGAGE_MAX_MS then
      if not silent then
        guihooks.message("EV Front Nose Lift unavailable above 40 km/h.", 2.5, "etk800ev.air")
      end
      return
    end
  end
  state.noseLiftRequested = want
  if not want then
    state.noseLiftActive = false
  end
  if not silent then
    guihooks.message(want and "EV Front Nose Lift: ON (+45 mm)" or "EV Front Nose Lift: OFF", 2.5, "etk800ev.air")
  end
end

local function toggleNoseLift()
  setNoseLift(not state.noseLiftRequested, false)
end

local function computeModeOffsetMm(axle)
  local minMm = (axle == "F") and state.frontMinMm or state.rearMinMm
  local maxMm = (axle == "F") and state.frontMaxMm or state.rearMaxMm
  local manualMm = (axle == "F") and persistentPrefs.manualFrontMm or persistentPrefs.manualRearMm

  if state.trackAirEnabled then
    local preset = TRACK_PRESETS[persistentPrefs.presetKey] or TRACK_PRESETS.track
    local baseMm = (axle == "F") and preset.frontMm or preset.rearMm
    return clamp(baseMm + manualMm, minMm, maxMm)
  end

  local launchState = electrics.values.evLaunchControl or 0
  if launchState >= 1 then
    if axle == "F" then
      return state.frontMinMm
    else
      return state.rearMaxMm
    end
  end

  if state.parkKneelActive then
    return clamp(PARK_KNEEL_MM, minMm, maxMm)
  end

  local isXc = (axle == "F" and state.frontProfile == "xc") or (axle == "R" and state.rearProfile == "xc")
  local preset = PRESETS[persistentPrefs.presetKey] or PRESETS.auto
  local total
  if preset.key == "low" then
    total = preset.offsetMm + manualMm
  elseif preset.key == "high" then
    total = (isXc and preset.xcOffsetMm or preset.offsetMm) + manualMm
  else
    local modeMm = MODE_HEIGHT_MM[state.activeModeKey] or 0
    if state.activeModeKey == "gravel" and isXc then
      modeMm = 45
    end
    local hwSpec = MODE_HIGHWAY_DROP[state.activeModeKey]
    local hwMm = (state.highwayLowered and hwSpec) and hwSpec.dropMm or 0
    local towMm = (axle == "R" and state.trailerAttached) and 10 or 0
    total = modeMm + hwMm + towMm + manualMm
  end

  if axle == "F" and state.noseLiftActive then
    total = total + NOSE_LIFT_MM
  end

  return clamp(total, minMm, maxMm)
end

local function setPreset(key, silent)
  if not state.active then
    return
  end
  local presets = activePresetTable()
  local fallback = state.trackAirEnabled and "track" or "auto"
  if not presets[key] then
    key = fallback
  end
  persistentPrefs.presetKey = key
  if (not state.trackAirEnabled) and key == "auto" then
    persistentPrefs.manualFrontMm = 0
    persistentPrefs.manualRearMm = 0
  end
  electrics.values.evAirPreset = key
  if not silent then
    guihooks.message((state.trackAirEnabled and "Track Air: " or "EV Air Suspension: ") .. presets[key].name, 3, "etk800ev.air")
  end
end

local function cyclePreset()
  if not state.active then
    return
  end
  local order = activePresetOrder()
  local curIdx = 1
  for idx, k in ipairs(order) do
    if k == persistentPrefs.presetKey then
      curIdx = idx
      break
    end
  end
  local nextKey = order[(curIdx % #order) + 1]
  setPreset(nextKey, false)
end

local function adjustManualHeight(stepMm)
  if not state.active then
    return
  end
  persistentPrefs.manualFrontMm = clamp(persistentPrefs.manualFrontMm + stepMm, -25, 35)
  persistentPrefs.manualRearMm = clamp(persistentPrefs.manualRearMm + stepMm, -25, 35)
  local fMm = computeModeOffsetMm("F")
  local rMm = computeModeOffsetMm("R")
  local preset = activePresetTable()[persistentPrefs.presetKey]
  local pName = preset and preset.name or (state.trackAirEnabled and "TRACK" or "Auto")
  if state.trackAirEnabled then
    guihooks.message(string.format("Track Air Trim: %+d / %+d mm (%s)", fMm, rMm, pName), 2.5, "etk800ev.air")
  else
    local avgMm = floor((fMm + rMm) * 0.5 + 0.5)
    guihooks.message(string.format("EV Air Ride Height Trim: %+d mm (%s)", avgMm, pName), 2.5, "etk800ev.air")
  end
end

local function raiseHeight()
  adjustManualHeight(state.trackAirEnabled and 5 or 10)
end

local function lowerHeight()
  adjustManualHeight(state.trackAirEnabled and -5 or -10)
end

local function resetManualTrim()
  if not state.active then
    return
  end
  persistentPrefs.manualFrontMm = 0
  persistentPrefs.manualRearMm = 0
  guihooks.message("Track Air Trim Reset (0 mm)", 2.5, "etk800ev.air")
end

local function toggleParkKneel()
  if not state.active then
    return
  end
  if state.disableParkKneel or state.trackAirEnabled then
    persistentPrefs.parkKneelEnabled = false
    state.parkKneelActive = false
    guihooks.message("Track Air Suspension: Park Kneel is disabled.", 3, "etk800ev.air")
    return
  end
  persistentPrefs.parkKneelEnabled = not persistentPrefs.parkKneelEnabled
  if not persistentPrefs.parkKneelEnabled then
    state.parkKneelHoldTimer = 0
    state.parkKneelActive = false
  end
  guihooks.message(persistentPrefs.parkKneelEnabled and "EV Park Kneel: Enabled (-12 mm)" or "EV Park Kneel: Disabled", 3, "etk800ev.air")
end

local function setTrackPlatform(modeKey, silent)
  if not state.trackAirEnabled then
    return
  end
  local nextKey = (modeKey == "pure") and "pure" or "active"
  persistentPrefs.trackPlatformMode = nextKey
  electrics.values.evAirPlatform = nextKey
  electrics.values.evAirPlatformActive = (nextKey == "active") and 1 or 0
  if nextKey == "pure" then
    restoreTrackBaseDampers()
  end
  if not silent then
    guihooks.message("Track Air Platform: " .. TRACK_PLATFORM_NAMES[nextKey], 3, "etk800ev.air")
  end
end

local function toggleTrackPlatform()
  if not state.trackAirEnabled then
    if state.active then
      guihooks.message("Track Platform switch requires Track Air Struts/Springs.", 2.5, "etk800ev.air")
    end
    return
  end
  local nextKey = (persistentPrefs.trackPlatformMode == "active") and "pure" or "active"
  setTrackPlatform(nextKey, false)
end

local function setBladeArbPos(axle, pos, silent)
  local ax = (axle == "R") and "R" or "F"
  if not state.bladeArbs[ax] then
    return
  end
  local clampedPos = clamp(floor((tonumber(pos) or 3) + 0.5), BLADE_POS_MIN, BLADE_POS_MAX)
  if ax == "F" then
    persistentPrefs.frontBladePos = clampedPos
  else
    persistentPrefs.rearBladePos = clampedPos
  end
  applyBladeArb(ax)
  electrics.values.evBladeArbFrontPos = persistentPrefs.frontBladePos or state.frontBladeInitPos
  electrics.values.evBladeArbRearPos = persistentPrefs.rearBladePos or state.rearBladeInitPos
  if not silent then
    guihooks.message(string.format("%s Blade Sway Bar: Pos %d/5 (%d%%)", ax == "F" and "Front" or "Rear", clampedPos, floor(bladeMult(clampedPos) * 100 + 0.5)), 2.5, "etk800ev.bladeArb")
  end
end

local function cycleFrontBladeArb()
  if not state.bladeArbs.F then
    return
  end
  local cur = persistentPrefs.frontBladePos or state.frontBladeInitPos
  local nxt = (cur >= BLADE_POS_MAX) and BLADE_POS_MIN or (cur + 1)
  setBladeArbPos("F", nxt, false)
end

local function cycleRearBladeArb()
  if not state.bladeArbs.R then
    return
  end
  local cur = persistentPrefs.rearBladePos or state.rearBladeInitPos
  local nxt = (cur >= BLADE_POS_MAX) and BLADE_POS_MIN or (cur + 1)
  setBladeArbPos("R", nxt, false)
end

local function setDriveModeProfile(modeConfig)
  if not modeConfig then
    return
  end
  local nextKey = modeConfig.key or "comfort"
  state.activeModeKey = nextKey
  state.activeDamperMode = modeConfig.damperMode or "regular"
  state.activeRearDamperMode = modeConfig.rearDamperMode or state.activeDamperMode
  state.activeSwaybarMode = modeConfig.swaybarMode or "regular"
  state.activeRearSwaybarMode = modeConfig.rearSwaybarMode or state.activeSwaybarMode

  if state.trackAirEnabled then
    applyAllBladeArbs()
    return
  end

  applyAdaptiveSwaybars(state.activeSwaybarMode, state.activeRearSwaybarMode)

  if not state.launchRearDampActive then
    restoreAdaptiveDampers()
  end
end

local function setTrailerAttached(attached)
  state.trailerAttached = attached and true or false
end

local function updateFixedStep(dt)
  if not state.active or dt <= 0 then
    return
  end

  local stiffRate = state.trackAirEnabled and (dt * 12.0) or (dt * 5.0)
  for _, sp in pairs(state.springs) do
    -- Smooth sustained stiffness ratio transitions and preserve physical ride height equilibrium
    local stiffDiff = sp.targetSustainedStiff - sp.sustainedStiffMult
    if abs(stiffDiff) <= stiffRate then
      sp.sustainedStiffMult = sp.targetSustainedStiff
    else
      sp.sustainedStiffMult = sp.sustainedStiffMult + (stiffDiff > 0 and 1 or -1) * stiffRate
    end
    local stiffCompM = sp.staticCompM * ((1.0 / max(0.35, sp.sustainedStiffMult)) - 1.0)

    local desiredSpring = sp.baseSpring * sp.sustainedStiffMult
    if state.trackAirEnabled then
      desiredSpring = clamp(desiredSpring, 12000, 260000)
    end
    if abs(desiredSpring - sp.appliedSpring) > 250 then
      obj:setBeamSpringDamp(sp.cid, desiredSpring, sp.baseDamp, -1, -1)
      sp.appliedSpring = desiredSpring
    end

    local axleDeltaM = (sp.axle == "F") and state.currentFrontDeltaM or state.currentRearDeltaM
    local activeDeltaM = (sp.axle == "F") and state.activeOffsetFrontM or state.activeOffsetRearM
    local loadLevelDeltaM = sp.axleLoadDeltaM or 0
    local totalDeltaM = clamp(axleDeltaM + activeDeltaM + stiffCompM + loadLevelDeltaM, -0.160, 0.220)
    local targetRatio = max(0.50, sp.baseRatio + (totalDeltaM / sp.refLen))
    if abs(targetRatio - sp.lastRatio) > 0.0004 then
      obj:setBeamLengthRefRatio(sp.cid, targetRatio)
      sp.lastRatio = targetRatio
    end
  end
end

local function updateAudio(dt, deltaRate)
  if not state.pumpSoundLoop or not state.releaseSoundLoop then
    return
  end
  local pumpActive = deltaRate > 0.004
  local releaseActive = deltaRate < -0.004

  if pumpActive then
    obj:setVolumePitch(state.pumpSoundLoop, 0.18, 1.0)
    if not state.isPumpPlaying then
      obj:cutSFX(state.pumpSoundLoop)
      obj:playSFX(state.pumpSoundLoop)
      state.isPumpPlaying = true
    end
  elseif state.isPumpPlaying then
    obj:stopSFX(state.pumpSoundLoop)
    state.isPumpPlaying = false
  end

  if releaseActive then
    obj:setVolumePitch(state.releaseSoundLoop, 0.20, 1.0)
    if not state.isReleasePlaying then
      obj:cutSFX(state.releaseSoundLoop)
      obj:playSFX(state.releaseSoundLoop)
      state.isReleasePlaying = true
    end
  elseif state.isReleasePlaying then
    obj:stopSFX(state.releaseSoundLoop)
    state.isReleasePlaying = false
  end
end

local function updateTrackAirGFX(dt, absSpeed, rawThrottle, rawBrake, launchState)
  state.parkKneelActive = false
  state.noseLiftActive = false

  local preset = TRACK_PRESETS[persistentPrefs.presetKey] or TRACK_PRESETS.track
  if preset.maxSpeedMs and absSpeed > preset.maxSpeedMs then
    setPreset("track", true)
    preset = TRACK_PRESETS.track
    guihooks.message("TRACK AIR: PIT JACK Auto-Drop (>35 km/h) -> TRACK", 3, "etk800ev.air")
  end

  local targetFrontMm = state.frontAirEnabled and computeModeOffsetMm("F") or 0
  local targetRearMm = state.rearAirEnabled and computeModeOffsetMm("R") or 0

  local prevFrontM = state.currentFrontDeltaM
  local prevRearM = state.currentRearDeltaM
  state.currentFrontDeltaM = state.frontSmoother:get(targetFrontMm * 0.001, dt)
  state.currentRearDeltaM = state.rearSmoother:get(targetRearMm * 0.001, dt)

  local vel = obj:getVelocity()
  local dirFwd = obj:getDirectionVector()
  local vFwd = (vel and dirFwd) and vel:dot(dirFwd) or absSpeed
  local rawALong = (dt > 0.0005) and clamp((vFwd - state.prevVFwd) / dt, -28.0, 28.0) or 0
  state.prevVFwd = vFwd
  local aLong = state.longAccelSmoother:get(rawALong, dt)

  local targetActiveOffsetF, targetActiveOffsetR = 0, 0
  local targetSpringMultF = preset.springMult or 1.00
  local targetSpringMultR = preset.springMult or 1.00

  if persistentPrefs.trackPlatformMode == "active" and preset.key ~= "pit_jack" then
    local aeroInstalled = (electrics.values.evAeroInstalled or 0) > 0.5
    local aeroFrontN, aeroRearN = 0, 0
    if aeroInstalled then
      aeroFrontN = max(0, (electrics.values.evAeroFrontForceKg or 0) * 9.81)
      aeroRearN = max(0, (electrics.values.evAeroRearForceKg or 0) * 9.81)
    elseif vFwd > 15.0 then
      local qApprox = 0.5 * 1.225 * vFwd * vFwd
      aeroFrontN = qApprox * 0.45
      aeroRearN = qApprox * 0.75
    end

    local springBaseF = (state.springs.FL and state.springs.FL.baseSpring) or (state.springs.FR and state.springs.FR.baseSpring) or 95000
    local springBaseR = (state.springs.RL and state.springs.RL.baseSpring) or (state.springs.RR and state.springs.RR.baseSpring) or 92000
    local heaveF = clamp(((aeroFrontN * 0.5) / max(springBaseF, 30000)) * 0.72, 0, 0.026)
    local heaveR = clamp(((aeroRearN * 0.5) / max(springBaseR, 30000)) * 0.72, 0, 0.026)
    local heaveStiffF = clamp(aeroFrontN / 12000, 0, 0.45)
    local heaveStiffR = clamp(aeroRearN / 12000, 0, 0.45)

    local qualiTrimF, qualiTrimR = 0, 0
    local absSteer = abs(electrics.values.steering_input or 0)
    if state.activeModeKey == "track_straight" and preset.key == "track" and vFwd > 50.0 and absSteer < 0.08 and rawBrake < 0.05 then
      qualiTrimF = -0.005
      qualiTrimR = -0.005
    end
    state.aeroHeaveMm = floor((heaveF + heaveR) * 500 + 0.5)

    local dive = 0
    if aLong < -2.0 or (rawBrake > 0.15 and vFwd > 4.0) then
      dive = clamp(max((-aLong - 2.0) / 14.0, rawBrake * (vFwd > 6.0 and 0.65 or 0.0)), 0, 1)
    end
    state.antiDiveIntensity = dive

    local squat = 0
    if aLong > 2.0 or launchState >= 1 then
      squat = clamp((aLong - 2.0) / 11.0, 0, 1)
      if launchState >= 1 then
        squat = max(squat, 0.85)
      end
    end
    state.antiSquatIntensity = squat

    targetActiveOffsetF = heaveF + qualiTrimF + (0.011 * dive) - (0.005 * squat)
    targetActiveOffsetR = heaveR + qualiTrimR + (0.010 * squat) - (0.006 * dive)
    targetSpringMultF = clamp(targetSpringMultF + heaveStiffF + (0.38 * dive), 0.75, 1.85)
    targetSpringMultR = clamp(targetSpringMultR + heaveStiffR + (0.36 * squat), 0.75, 1.85)

    local latG = abs((sensors and sensors.gx2) or 0)
    local roll = clamp((latG - 3.5) / 14.0, 0, 1)
    local fastBumpMult = preset.fastBumpMult or 1.00

    for _, sh in pairs(state.shocks) do
      local isFront = (sh.axle == "F")
      local bumpMult = 1.0 + (0.22 * roll) + (isFront and (0.45 * dive) or (0.42 * squat))
      local rebMult = 1.0 + (0.18 * roll) + (isFront and (0.38 * squat) or (0.40 * dive))
      local bump = min(sh.baseBump * bumpMult, 28000)
      local rebound = min(sh.baseRebound * rebMult, 36000)
      local bumpFast = min(sh.baseBumpFast * fastBumpMult, 14000)
      local reboundFast = min(sh.baseReboundFast, 18000)
      applyShockDamperIfChanged(sh, bump, rebound, bumpFast, reboundFast, sh.baseVelSplit)
    end
  else
    state.aeroHeaveMm = 0
    state.antiDiveIntensity = 0
    state.antiSquatIntensity = 0
    restoreTrackBaseDampers()
  end

  state.activeOffsetFrontM = state.activeOffsetFrontSmoother:get(targetActiveOffsetF, dt)
  state.activeOffsetRearM = state.activeOffsetRearSmoother:get(targetActiveOffsetR, dt)

  for _, sp in pairs(state.springs) do
    sp.targetSustainedStiff = (sp.axle == "F") and targetSpringMultF or targetSpringMultR
  end

  local avgRate = dt > 0 and (((state.currentFrontDeltaM - prevFrontM) + (state.currentRearDeltaM - prevRearM)) * 0.5 / dt) or 0
  updateAudio(dt, avgRate)

  state.currentHeightMmF = floor(state.currentFrontDeltaM * 1000 + 0.5)
  state.currentHeightMmR = floor(state.currentRearDeltaM * 1000 + 0.5)
  local activeRakeMm = floor(state.staticRakeMm + (state.currentHeightMmR - state.currentHeightMmF) + 0.5)

  electrics.values.evAirActive = 1
  electrics.values.evAirTrackMode = 1
  electrics.values.evAirPreset = persistentPrefs.presetKey
  electrics.values.evAirPlatform = persistentPrefs.trackPlatformMode
  electrics.values.evAirPlatformActive = (persistentPrefs.trackPlatformMode == "active") and 1 or 0
  electrics.values.evAirHeightFrontMm = state.currentHeightMmF
  electrics.values.evAirHeightRearMm = state.currentHeightMmR
  electrics.values.evAirRakeMm = activeRakeMm
  electrics.values.evAirAeroHeaveMm = state.aeroHeaveMm
  electrics.values.evAirAntiDive = floor(state.antiDiveIntensity * 100 + 0.5)
  electrics.values.evAirAntiSquatActive = (state.antiSquatIntensity > 0.10) and 1 or 0
  electrics.values.evAirNoseLift = 0
  electrics.values.evAirKneel = 0
  electrics.values.evAirHsAssist = 0
end

local function updateGFX(dt)
  electrics.values.evBladeArbFrontPos = state.bladeArbs.F and (persistentPrefs.frontBladePos or state.frontBladeInitPos) or 0
  electrics.values.evBladeArbRearPos = state.bladeArbs.R and (persistentPrefs.rearBladePos or state.rearBladeInitPos) or 0

  if not state.active then
    electrics.values.evAirActive = 0
    electrics.values.evAirTrackMode = 0
    electrics.values.evAirPlatform = "none"
    electrics.values.evAirPlatformActive = 0
    electrics.values.evAirRakeMm = 0
    electrics.values.evAirAeroHeaveMm = 0
    electrics.values.evAirAntiDive = 0
    electrics.values.evAirAntiSquatActive = 0
    return
  end

  local absSpeed = abs(electrics.values.wheelspeed or 0)
  local launchState = electrics.values.evLaunchControl or 0
  local rawThrottle, rawBrake = readDriverPedals()

  if state.trackAirEnabled then
    updateTrackAirGFX(dt, absSpeed, rawThrottle, rawBrake, launchState)
    return
  end

  local gear = electrics.values.gear
  local parkingBrake = electrics.values.parkingbrake or 0
  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1

  if absSpeed >= 0.8 or gear == "D" or gear == "R" or gear == "S" or gear == "M" then
    state.hasMovedOrShifted = true
  end

  local streetPreset = PRESETS[persistentPrefs.presetKey] or PRESETS.auto
  if streetPreset.maxSpeedMs and absSpeed > streetPreset.maxSpeedMs then
    setPreset("auto", true)
    streetPreset = PRESETS.auto
    guihooks.message("EV Air Suspension: High Auto-Drop (>80 km/h) -> Auto", 3, "etk800ev.air")
  end

  -- Highway auto-lowering (SUS-03, active in Auto preset only)
  local hwSpec = (streetPreset.key == "auto" and launchState == 0) and MODE_HIGHWAY_DROP[state.activeModeKey] or nil
  if not hwSpec then
    state.highwayLowered = false
  elseif absSpeed > hwSpec.onSpeedMs then
    state.highwayLowered = true
  elseif absSpeed < hwSpec.offSpeedMs then
    state.highwayLowered = false
  end

  -- SUS-05: Park Kneel (-12 mm) only after vehicle has driven/shifted and held stationary in P or handbrake >= 1.5s
  local kneelEligible = state.hasMovedOrShifted and absSpeed < 0.35 and (gear == "P" or parkingBrake > 0.35)
  local canKneel = (not state.disableParkKneel) and persistentPrefs.parkKneelEnabled and ignitionOn and (launchState == 0) and kneelEligible
  if canKneel then
    state.parkKneelHoldTimer = state.parkKneelHoldTimer + dt
  else
    state.parkKneelHoldTimer = 0
  end
  state.parkKneelActive = canKneel and (state.parkKneelHoldTimer >= PARK_KNEEL_HOLD_SEC)

  -- SUS-04: Manual +45 mm front nose lift (OFF by default, auto-retracts above 45 km/h)
  if state.noseLiftRequested and absSpeed > NOSE_LIFT_RETRACT_MS then
    state.noseLiftRequested = false
    state.noseLiftActive = false
    guihooks.message("EV Front Nose Lift: Auto-Retracted (>45 km/h)", 2.5, "etk800ev.air")
  elseif state.noseLiftRequested and ignitionOn and (launchState == 0) and (not state.parkKneelActive) then
    state.noseLiftActive = true
  else
    state.noseLiftActive = false
  end

  local targetFrontMm = state.frontAirEnabled and computeModeOffsetMm("F") or 0
  local targetRearMm = state.rearAirEnabled and computeModeOffsetMm("R") or 0

  local prevFrontM = state.currentFrontDeltaM
  local prevRearM = state.currentRearDeltaM
  state.currentFrontDeltaM = state.frontSmoother:get(targetFrontMm * 0.001, dt)
  state.currentRearDeltaM = state.rearSmoother:get(targetRearMm * 0.001, dt)

  -- SUS-11: Sport/Race anti-squat & anti-dive pitch control (active in Auto preset)
  local vel = obj:getVelocity()
  local dirFwd = obj:getDirectionVector()
  local vFwd = (vel and dirFwd) and vel:dot(dirFwd) or absSpeed
  local rawALong = (dt > 0.0005) and clamp((vFwd - state.prevVFwd) / dt, -24.0, 24.0) or 0
  state.prevVFwd = vFwd
  local aLong = state.longAccelSmoother:get(rawALong, dt)

  local pitchGain = (streetPreset.key == "auto" and launchState == 0 and not state.parkKneelActive) and (MODE_PITCH_CTRL_GAIN[state.activeModeKey] or 0) or 0
  local dive, squat = 0, 0
  if pitchGain > 0 then
    if aLong < -2.0 or (rawBrake > 0.15 and vFwd > 4.0) then
      dive = clamp(max((-aLong - 2.0) / 14.0, rawBrake * (vFwd > 6.0 and 0.60 or 0.0)), 0, 1) * pitchGain
    end
    if aLong > 2.0 then
      squat = clamp((aLong - 2.0) / 11.0, 0, 1) * pitchGain
    end
  end
  state.antiDiveIntensity = dive
  state.antiSquatIntensity = squat

  local heaveF, heaveR = 0, 0
  local heaveStiffF, heaveStiffR = 0, 0
  local isSportOrRace = (state.activeModeKey == "sport" or state.activeModeKey == "race")
  if isSportOrRace and streetPreset.key == "auto" and launchState == 0 and not state.parkKneelActive then
    local aeroInstalled = (electrics.values.evAeroInstalled or 0) > 0.5
    if aeroInstalled then
      local aeroFrontN = max(0, (electrics.values.evAeroFrontForceKg or 0) * 9.81)
      local aeroRearN = max(0, (electrics.values.evAeroRearForceKg or 0) * 9.81)
      local springBaseF = (state.springs.FL and state.springs.FL.baseSpring) or (state.springs.FR and state.springs.FR.baseSpring) or 42000
      local springBaseR = (state.springs.RL and state.springs.RL.baseSpring) or (state.springs.RR and state.springs.RR.baseSpring) or 48000
      heaveF = clamp(((aeroFrontN * 0.5) / max(springBaseF, 25000)) * 0.85, 0, 0.022)
      heaveR = clamp(((aeroRearN * 0.5) / max(springBaseR, 25000)) * 0.85, 0, 0.022)
      heaveStiffF = clamp(aeroFrontN / 9000, 0, 0.35)
      heaveStiffR = clamp(aeroRearN / 9000, 0, 0.35)
    end
  end
  state.aeroHeaveMm = floor((heaveF + heaveR) * 500 + 0.5)

  local targetActiveF = heaveF + (0.010 * dive) - (0.005 * squat)
  local targetActiveR = heaveR + (0.010 * squat) - (0.005 * dive)
  state.activeOffsetFrontM = state.activeOffsetFrontSmoother:get(targetActiveF, dt)
  state.activeOffsetRearM = state.activeOffsetRearSmoother:get(targetActiveR, dt)

  local modeSpringMult = MODE_SPRING_MULT[state.activeModeKey] or 1.0
  local towRearMult = (state.trailerAttached and launchState == 0) and 1.15 or 1.0
  for _, sp in pairs(state.springs) do
    if launchState >= 1 then
      sp.targetSustainedStiff = (sp.axle == "F") and LAUNCH_FRONT_SPRING_MULT or LAUNCH_REAR_SPRING_MULT
    elseif sp.axle == "F" then
      sp.targetSustainedStiff = clamp(modeSpringMult + heaveStiffF + (0.28 * dive), 0.55, 2.55)
    else
      sp.targetSustainedStiff = clamp(modeSpringMult * towRearMult + heaveStiffR + (0.30 * squat), 0.55, 2.55)
    end
  end

  if launchState >= 1 then
    if not state.launchRearDampActive then
      applyLaunchRearDampers()
    end
  elseif state.launchRearDampActive then
    state.launchRearDampActive = false
    restoreAdaptiveDampers()
  end

  local avgRate = dt > 0 and (((state.currentFrontDeltaM - prevFrontM) + (state.currentRearDeltaM - prevRearM)) * 0.5 / dt) or 0
  updateAudio(dt, avgRate)

  state.currentHeightMmF = floor(state.currentFrontDeltaM * 1000 + 0.5)
  state.currentHeightMmR = floor(state.currentRearDeltaM * 1000 + 0.5)

  electrics.values.evAirActive = 1
  electrics.values.evAirTrackMode = 0
  electrics.values.evAirPreset = persistentPrefs.presetKey
  electrics.values.evAirPlatform = "street"
  electrics.values.evAirPlatformActive = 0
  electrics.values.evAirHeightFrontMm = state.currentHeightMmF
  electrics.values.evAirHeightRearMm = state.currentHeightMmR
  electrics.values.evAirRakeMm = state.currentHeightMmR - state.currentHeightMmF
  electrics.values.evAirAeroHeaveMm = state.aeroHeaveMm
  electrics.values.evAirAntiDive = floor(state.antiDiveIntensity * 100 + 0.5)
  electrics.values.evAirNoseLift = state.noseLiftActive and 1 or 0
  electrics.values.evAirKneel = state.parkKneelActive and 1 or 0
  electrics.values.evAirAntiSquatActive = (state.antiSquatIntensity > 0.10) and 1 or 0
  electrics.values.evAirHsAssist = state.highwayLowered and 1 or 0
end

local function registerQuickAccessMenu()
  if (not state.active and not state.hasBladeArb) or not core_quickAccess or state.hasRegisteredQuickAccess then
    return
  end
  state.hasRegisteredQuickAccess = true

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/",
    generator = function(entries)
      if state.trackAirEnabled and state.active then
        local preset = TRACK_PRESETS[persistentPrefs.presetKey] or TRACK_PRESETS.track
        local platLabel = (persistentPrefs.trackPlatformMode == "active") and "ACTIVE" or "PURE"
        table.insert(entries, {
          title = "Track Air Suspension",
          desc = string.format("%s | %s (%+d / %+d mm)", preset.name, platLabel, state.currentHeightMmF, state.currentHeightMmR),
          ["goto"] = "/root/playerVehicle/vehicleFeatures/etk800_ev_airsusp/",
          icon = "axleLift",
          priority = 24,
          uniqueID = "etk800_ev_airsusp"
        })
      elseif state.active then
        local presetName = (PRESETS[persistentPrefs.presetKey] and PRESETS[persistentPrefs.presetKey].name) or "Auto"
        table.insert(entries, {
          title = "EV Air Suspension",
          desc = string.format("%s (%+d / %+d mm)", presetName, state.currentHeightMmF, state.currentHeightMmR),
          ["goto"] = "/root/playerVehicle/vehicleFeatures/etk800_ev_airsusp/",
          icon = "axleLift",
          priority = 24,
          uniqueID = "etk800_ev_airsusp"
        })
      elseif state.hasBladeArb then
        local fPos = persistentPrefs.frontBladePos or state.frontBladeInitPos
        local rPos = persistentPrefs.rearBladePos or state.rearBladeInitPos
        table.insert(entries, {
          title = "Blade Sway Bars",
          desc = string.format("Front %d/5 | Rear %d/5", fPos, rPos),
          ["goto"] = "/root/playerVehicle/vehicleFeatures/etk800_ev_blade_arb/",
          icon = "material_tune",
          priority = 24,
          uniqueID = "etk800_ev_blade_arb"
        })
      end
    end
  })

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/etk800_ev_airsusp/",
    generator = function(entries)
      if not state.active then
        return
      end

      if state.trackAirEnabled then
        local isPlatformActive = (persistentPrefs.trackPlatformMode == "active")
        table.insert(entries, {
          title = "Platform: " .. TRACK_PLATFORM_NAMES[persistentPrefs.trackPlatformMode],
          desc = isPlatformActive and "Aero-Heave + Anti-Dive + Anti-Squat Active (Click for Pure)" or "100% Static Garage Rates (Click for Active)",
          icon = "material_tune",
          priority = 5,
          color = isPlatformActive and "#F59E0B" or "#38BDF8",
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
          onSelect = function()
            toggleTrackPlatform()
            return { "reload" }
          end
        })

        for idx, k in ipairs(TRACK_PRESET_ORDER) do
          local p = TRACK_PRESETS[k]
          local e = {
            title = p.name,
            desc = p.desc,
            icon = k == "pit_jack" and "axleLift" or "material_tune",
            priority = idx * 10,
            originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
            onSelect = function()
              setPreset(k, false)
              return { "reload" }
            end
          }
          if persistentPrefs.presetKey == k then
            e.color = "#EF4444"
          end
          table.insert(entries, e)
        end

        if persistentPrefs.manualFrontMm ~= 0 or persistentPrefs.manualRearMm ~= 0 then
          table.insert(entries, {
            title = "Reset Manual Trim",
            desc = string.format("Current Trim: %+d / %+d mm", persistentPrefs.manualFrontMm, persistentPrefs.manualRearMm),
            icon = "material_tune",
            priority = 50,
            originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
            onSelect = function()
              resetManualTrim()
              return { "reload" }
            end
          })
        end

        if state.bladeArbs.F then
          local fPos = persistentPrefs.frontBladePos or state.frontBladeInitPos
          table.insert(entries, {
            title = string.format("Front Blade ARB: Pos %d/5 (%d%%)", fPos, floor(bladeMult(fPos) * 100 + 0.5)),
            icon = "material_tune",
            priority = 60,
            originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
            onSelect = function()
              cycleFrontBladeArb()
              return { "reload" }
            end
          })
        end
        if state.bladeArbs.R then
          local rPos = persistentPrefs.rearBladePos or state.rearBladeInitPos
          table.insert(entries, {
            title = string.format("Rear Blade ARB: Pos %d/5 (%d%%)", rPos, floor(bladeMult(rPos) * 100 + 0.5)),
            icon = "material_tune",
            priority = 70,
            originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
            onSelect = function()
              cycleRearBladeArb()
              return { "reload" }
            end
          })
        end
        return
      end

      for idx, k in ipairs(PRESET_ORDER) do
        local p = PRESETS[k]
        local e = {
          title = p.name,
          icon = k == "high" and "axleLift" or "material_tune",
          priority = idx * 10,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
          onSelect = function()
            setPreset(k, false)
            return { "reload" }
          end
        }
        if persistentPrefs.presetKey == k then
          e.color = "#0EA5E9"
        end
        table.insert(entries, e)
      end

      table.insert(entries, {
        title = state.noseLiftRequested and "Front Nose Lift: ON (+45 mm)" or "Front Nose Lift: OFF (+45 mm)",
        desc = "Manual +45 mm lift below 40 km/h (auto-retracts >45 km/h)",
        icon = "axleLift",
        priority = 75,
        color = state.noseLiftRequested and "#0EA5E9" or nil,
        originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
        onSelect = function()
          toggleNoseLift()
          return { "reload" }
        end
      })

      if not state.disableParkKneel then
        table.insert(entries, {
          title = persistentPrefs.parkKneelEnabled and "Park Kneel: ON (-12 mm)" or "Park Kneel: OFF",
          icon = "powerOnOff",
          priority = 80,
          color = persistentPrefs.parkKneelEnabled and "#22C55E" or nil,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
          onSelect = function()
            toggleParkKneel()
            return { "reload" }
          end
        })
      end

      if state.bladeArbs.F then
        local fPos = persistentPrefs.frontBladePos or state.frontBladeInitPos
        table.insert(entries, {
          title = string.format("Front Blade ARB: Pos %d/5 (%d%%)", fPos, floor(bladeMult(fPos) * 100 + 0.5)),
          icon = "material_tune",
          priority = 90,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
          onSelect = function()
            cycleFrontBladeArb()
            return { "reload" }
          end
        })
      end
      if state.bladeArbs.R then
        local rPos = persistentPrefs.rearBladePos or state.rearBladeInitPos
        table.insert(entries, {
          title = string.format("Rear Blade ARB: Pos %d/5 (%d%%)", rPos, floor(bladeMult(rPos) * 100 + 0.5)),
          icon = "material_tune",
          priority = 95,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_airsusp" },
          onSelect = function()
            cycleRearBladeArb()
            return { "reload" }
          end
        })
      end
    end
  })

  core_quickAccess.addEntry({
    level = "/root/playerVehicle/vehicleFeatures/etk800_ev_blade_arb/",
    generator = function(entries)
      if not state.hasBladeArb then
        return
      end
      if state.bladeArbs.F then
        local fPos = persistentPrefs.frontBladePos or state.frontBladeInitPos
        table.insert(entries, {
          title = string.format("Front Blade ARB: Pos %d/5 (%d%%)", fPos, floor(bladeMult(fPos) * 100 + 0.5)),
          icon = "material_tune",
          priority = 10,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_blade_arb" },
          onSelect = function()
            cycleFrontBladeArb()
            return { "reload" }
          end
        })
      end
      if state.bladeArbs.R then
        local rPos = persistentPrefs.rearBladePos or state.rearBladeInitPos
        table.insert(entries, {
          title = string.format("Rear Blade ARB: Pos %d/5 (%d%%)", rPos, floor(bladeMult(rPos) * 100 + 0.5)),
          icon = "material_tune",
          priority = 20,
          originalActionInfo = { level = "/root/playerVehicle/vehicleFeatures/", uniqueID = "etk800_ev_blade_arb" },
          onSelect = function()
            cycleRearBladeArb()
            return { "reload" }
          end
        })
      end
    end
  })
end

local function reset(jbeamData)
  state.noseLiftRequested = false
  state.noseLiftActive = false
  state.highwayLowered = false
  state.hasMovedOrShifted = false
  state.parkKneelHoldTimer = 0
  state.parkKneelActive = false
  state.launchRearDampActive = false
  state.activeOffsetFrontM = 0
  state.activeOffsetRearM = 0
  state.aeroHeaveMm = 0
  state.antiDiveIntensity = 0
  state.antiSquatIntensity = 0
  state.prevVFwd = 0

  discoverBeams()
  applyAllBladeArbs()
  if not state.trackAirEnabled then
    applyAdaptiveSwaybars(state.activeSwaybarMode, state.activeRearSwaybarMode)
  end

  if state.frontSmoother then state.frontSmoother:set(0) end
  if state.rearSmoother then state.rearSmoother:set(0) end
  if state.activeOffsetFrontSmoother then state.activeOffsetFrontSmoother:set(0) end
  if state.activeOffsetRearSmoother then state.activeOffsetRearSmoother:set(0) end
  if state.longAccelSmoother then state.longAccelSmoother:reset() end

  if state.active then
    -- Preserve user's preset/manual/kneel/platform/blade prefs across Ctrl+R reset (SUS-06)
    local initSpringMult = 1.0
    if state.trackAirEnabled then
      local preset = TRACK_PRESETS[persistentPrefs.presetKey] or TRACK_PRESETS.track
      initSpringMult = preset.springMult or 1.0
    else
      initSpringMult = MODE_SPRING_MULT[state.activeModeKey] or 1.0
    end
    for _, sp in pairs(state.springs) do
      sp.sustainedStiffMult = initSpringMult
      sp.targetSustainedStiff = initSpringMult
    end
    local fMm = state.frontAirEnabled and computeModeOffsetMm("F") or 0
    local rMm = state.rearAirEnabled and computeModeOffsetMm("R") or 0
    state.currentFrontDeltaM = fMm * 0.001
    state.currentRearDeltaM = rMm * 0.001
    if state.frontSmoother then state.frontSmoother:set(state.currentFrontDeltaM) end
    if state.rearSmoother then state.rearSmoother:set(state.currentRearDeltaM) end
    state.currentHeightMmF = fMm
    state.currentHeightMmR = rMm
    updateFixedStep(0.01)
    restoreAdaptiveDampers()
  end
end

local function init(jbeamData)
  local cfg = jbeamData or {}
  state.frontAirEnabled = cfg.frontAirEnabled == true or false
  state.rearAirEnabled = cfg.rearAirEnabled == true or false
  state.frontTrackAir = cfg.frontTrackAir == true or false
  state.rearTrackAir = cfg.rearTrackAir == true or false
  state.trackAirEnabled = state.frontTrackAir or state.rearTrackAir
  state.disableParkKneel = (cfg.disableParkKneel == true) or state.trackAirEnabled
  state.disableAutoNoseLift = (cfg.disableAutoNoseLift == true) or state.trackAirEnabled
  state.frontProfile = cfg.frontProfile or "standard"
  state.rearProfile = cfg.rearProfile or "standard"
  state.frontMinMm = tonumber(cfg.frontMinMm) or -15
  state.frontMaxMm = tonumber(cfg.frontMaxMm) or 55
  state.rearMinMm = tonumber(cfg.rearMinMm) or -15
  state.rearMaxMm = tonumber(cfg.rearMaxMm) or 55
  state.staticRakeMm = tonumber(cfg.staticRakeMm) or 0
  state.frontBladeArb = cfg.frontBladeArb == true or false
  state.rearBladeArb = cfg.rearBladeArb == true or false
  state.frontBladeInitPos = clamp(floor((tonumber(cfg.frontBladeInitPos) or 3) + 0.5), BLADE_POS_MIN, BLADE_POS_MAX)
  state.rearBladeInitPos = clamp(floor((tonumber(cfg.rearBladeInitPos) or 3) + 0.5), BLADE_POS_MIN, BLADE_POS_MAX)

  -- Factory defaults only on first spawn (new vehicle); Ctrl+R invokes reset() instead (SUS-06)
  if not persistentPrefs.initialized then
    persistentPrefs.initialized = true
    persistentPrefs.presetKey = state.trackAirEnabled and "track" or "auto"
    persistentPrefs.manualFrontMm = 0
    persistentPrefs.manualRearMm = 0
    persistentPrefs.parkKneelEnabled = not state.disableParkKneel
    persistentPrefs.trackPlatformMode = (cfg.defaultTrackPlatform == "pure") and "pure" or "active"
    persistentPrefs.frontBladePos = state.frontBladeInitPos
    persistentPrefs.rearBladePos = state.rearBladeInitPos
  end

  if state.trackAirEnabled then
    if not TRACK_PRESETS[persistentPrefs.presetKey] then
      persistentPrefs.presetKey = "track"
    end
    if persistentPrefs.trackPlatformMode ~= "pure" and persistentPrefs.trackPlatformMode ~= "active" then
      persistentPrefs.trackPlatformMode = "active"
    end
  else
    if not PRESETS[persistentPrefs.presetKey] then
      persistentPrefs.presetKey = "auto"
    end
  end
  if state.disableParkKneel then
    persistentPrefs.parkKneelEnabled = false
  end
  if persistentPrefs.frontBladePos == nil then
    persistentPrefs.frontBladePos = state.frontBladeInitPos
  end
  if persistentPrefs.rearBladePos == nil then
    persistentPrefs.rearBladePos = state.rearBladeInitPos
  end

  local valveRate = state.trackAirEnabled and 0.11 or 0.065
  state.frontSmoother = newTemporalSmoothing(valveRate, valveRate)
  state.rearSmoother = newTemporalSmoothing(valveRate, valveRate)
  state.activeOffsetFrontSmoother = newTemporalSmoothing(0.18, 0.14)
  state.activeOffsetRearSmoother = newTemporalSmoothing(0.18, 0.14)
  state.longAccelSmoother = newTemporalSmoothingNonLinear(14)

  state.noseLiftRequested = false
  state.noseLiftActive = false
  state.highwayLowered = false
  state.hasMovedOrShifted = false
  state.parkKneelHoldTimer = 0
  state.parkKneelActive = false
  state.launchRearDampActive = false
  state.activeOffsetFrontM = 0
  state.activeOffsetRearM = 0
  state.aeroHeaveMm = 0
  state.antiDiveIntensity = 0
  state.antiSquatIntensity = 0
  state.prevVFwd = 0

  discoverBeams()
  applyAllBladeArbs()
  registerQuickAccessMenu()

  electrics.values.evAirActive = state.active and 1 or 0
  electrics.values.evAirTrackMode = (state.active and state.trackAirEnabled) and 1 or 0
  electrics.values.evAirPreset = persistentPrefs.presetKey
  electrics.values.evAirPlatform = state.trackAirEnabled and persistentPrefs.trackPlatformMode or "street"
  electrics.values.evAirPlatformActive = (state.trackAirEnabled and persistentPrefs.trackPlatformMode == "active") and 1 or 0
  electrics.values.evAirHeightFrontMm = 0
  electrics.values.evAirHeightRearMm = 0
  electrics.values.evAirRakeMm = floor(state.staticRakeMm + 0.5)
  electrics.values.evAirAeroHeaveMm = 0
  electrics.values.evAirAntiDive = 0
  electrics.values.evAirNoseLift = 0
  electrics.values.evAirKneel = 0
  electrics.values.evAirAntiSquatActive = 0
  electrics.values.evAirHsAssist = 0
  electrics.values.evBladeArbFrontPos = state.bladeArbs.F and persistentPrefs.frontBladePos or 0
  electrics.values.evBladeArbRearPos = state.bladeArbs.R and persistentPrefs.rearBladePos or 0
end

local function initSounds(jbeamData)
  local pumpNode = findNodeIndex({ "r1", "evb3", "f4r" })
  state.pumpSoundLoop = obj:createSFXSource2("event:>Vehicle>Hydraulics>Pump_01", "AudioDefaultLoop3D", "evAirPump", pumpNode, 0)
  state.releaseSoundLoop = obj:createSFXSource2("event:>Vehicle>Hydraulics>Release_01", "AudioDefaultLoop3D", "evAirRelease", pumpNode, 0)
  state.isPumpPlaying = false
  state.isReleasePlaying = false
end

local function resetSounds()
  if state.pumpSoundLoop then
    obj:stopSFX(state.pumpSoundLoop)
  end
  if state.releaseSoundLoop then
    obj:stopSFX(state.releaseSoundLoop)
  end
  state.isPumpPlaying = false
  state.isReleasePlaying = false
end

local function getState()
  return {
    evAirPresetKey = persistentPrefs.presetKey,
    evAirManualFrontMm = persistentPrefs.manualFrontMm,
    evAirManualRearMm = persistentPrefs.manualRearMm,
    evAirParkKneelEnabled = persistentPrefs.parkKneelEnabled,
    evAirTrackPlatformMode = persistentPrefs.trackPlatformMode,
    evBladeArbFrontPos = persistentPrefs.frontBladePos,
    evBladeArbRearPos = persistentPrefs.rearBladePos
  }
end

local function setState(data)
  if not data then
    return
  end
  if type(data.evAirPresetKey) == "string" and activePresetTable()[data.evAirPresetKey] then
    persistentPrefs.presetKey = data.evAirPresetKey
  end
  if type(data.evAirManualFrontMm) == "number" then
    persistentPrefs.manualFrontMm = clamp(data.evAirManualFrontMm, -25, 35)
  end
  if type(data.evAirManualRearMm) == "number" then
    persistentPrefs.manualRearMm = clamp(data.evAirManualRearMm, -25, 35)
  end
  if type(data.evAirParkKneelEnabled) == "boolean" and not state.disableParkKneel then
    persistentPrefs.parkKneelEnabled = data.evAirParkKneelEnabled
  end
  if type(data.evAirTrackPlatformMode) == "string" and (data.evAirTrackPlatformMode == "active" or data.evAirTrackPlatformMode == "pure") then
    persistentPrefs.trackPlatformMode = data.evAirTrackPlatformMode
  end
  if type(data.evBladeArbFrontPos) == "number" then
    persistentPrefs.frontBladePos = clamp(floor(data.evBladeArbFrontPos + 0.5), BLADE_POS_MIN, BLADE_POS_MAX)
  end
  if type(data.evBladeArbRearPos) == "number" then
    persistentPrefs.rearBladePos = clamp(floor(data.evBladeArbRearPos + 0.5), BLADE_POS_MIN, BLADE_POS_MAX)
  end
  applyAllBladeArbs()
end

local function serialize()
  return getState()
end

local function deserialize(data)
  if not data then
    return
  end
  setState(data)
  electrics.values.evAirPreset = persistentPrefs.presetKey
  if state.active then
    local fMm = state.frontAirEnabled and computeModeOffsetMm("F") or 0
    local rMm = state.rearAirEnabled and computeModeOffsetMm("R") or 0
    state.currentFrontDeltaM = fMm * 0.001
    state.currentRearDeltaM = rMm * 0.001
    if state.frontSmoother then state.frontSmoother:set(state.currentFrontDeltaM) end
    if state.rearSmoother then state.rearSmoother:set(state.currentRearDeltaM) end
    state.currentHeightMmF = fMm
    state.currentHeightMmR = rMm
    electrics.values.evAirHeightFrontMm = fMm
    electrics.values.evAirHeightRearMm = rMm
    updateFixedStep(0.01)
  end
end

local function isLaunchStanceReady()
  if not state.active or state.trackAirEnabled then
    return true
  end
  local frontOk = (not state.frontAirEnabled) or (abs(state.currentFrontDeltaM - (state.frontMinMm * 0.001)) <= 0.005)
  local rearOk = (not state.rearAirEnabled) or (abs(state.currentRearDeltaM - (state.rearMaxMm * 0.001)) <= 0.005)
  return frontOk and rearOk
end

local function getAirState()
  return {
    active = state.active,
    trackAirEnabled = state.trackAirEnabled,
    trackPlatformMode = state.trackAirEnabled and persistentPrefs.trackPlatformMode or "street",
    presetKey = persistentPrefs.presetKey,
    frontMm = state.currentHeightMmF,
    rearMm = state.currentHeightMmR,
    rakeMm = floor(state.staticRakeMm + (state.currentHeightMmR - state.currentHeightMmF) + 0.5),
    aeroHeaveMm = state.aeroHeaveMm,
    antiDive = state.antiDiveIntensity,
    antiSquat = state.antiSquatIntensity,
    frontBladePos = state.bladeArbs.F and persistentPrefs.frontBladePos or nil,
    rearBladePos = state.bladeArbs.R and persistentPrefs.rearBladePos or nil,
    noseLiftActive = state.noseLiftActive,
    parkKneelActive = state.parkKneelActive,
    antiSquatActive = (state.antiSquatIntensity > 0.10),
    highwayLowered = state.highwayLowered
  }
end

M.init = init
M.reset = reset
M.initSounds = initSounds
M.resetSounds = resetSounds
M.updateFixedStep = updateFixedStep
M.updateGFX = updateGFX
M.setPreset = setPreset
M.cyclePreset = cyclePreset
M.raiseHeight = raiseHeight
M.lowerHeight = lowerHeight
M.resetManualTrim = resetManualTrim
M.toggleParkKneel = toggleParkKneel
M.setNoseLift = setNoseLift
M.toggleNoseLift = toggleNoseLift
M.setTrackPlatform = setTrackPlatform
M.toggleTrackPlatform = toggleTrackPlatform
M.setBladeArbPos = setBladeArbPos
M.cycleFrontBladeArb = cycleFrontBladeArb
M.cycleRearBladeArb = cycleRearBladeArb
M.setDriveModeProfile = setDriveModeProfile
M.setTrailerAttached = setTrailerAttached
M.isLaunchStanceReady = isLaunchStanceReady
M.getAirState = getAirState
M.getState = getState
M.setState = setState
M.serialize = serialize
M.deserialize = deserialize

return M
