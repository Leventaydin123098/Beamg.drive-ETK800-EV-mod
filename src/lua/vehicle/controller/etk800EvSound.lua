-- This Source Code Form is subject to the terms of the bCDDL, v. 1.1.
-- ETK 800 EV Acoustic Soundscape: AVAS (<30 km/h), Reverse Alert & HV Contactor Tones (SND-01, SND-02, SND-05, SND-06)

local M = {}
M.type = "auxiliary"
M.defaultOrder = 560

local abs = math.abs
local clamp = clamp

local AVAS_FWD_MAX_MS = 8.333 -- 30 km/h
local AVAS_REV_MAX_MS = 5.556 -- 20 km/h

local state = {
  avasFwdSound = nil,
  avasRevSound = nil,
  avasState = "stopped",
  contactorNode = 0,
  cabinNode = 0,
  fwdNode = 0,
  revNode = 0,
  primed = false,
  prevIgnitionOn = false,
  prevDriveMode = nil,
  prevPointTurn = 0,
  prevLaunchState = 0
}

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

local function stopAvas()
  if state.avasFwdSound then
    obj:stopSFX(state.avasFwdSound)
  end
  if state.avasRevSound then
    obj:stopSFX(state.avasRevSound)
  end
  state.avasState = "stopped"
end

local function updateAvas(ignitionOn, gear, absSpeed)
  if not state.avasFwdSound or not state.avasRevSound then
    return
  end

  local desired = "stopped"
  if ignitionOn then
    if (gear == "D" or gear == "S" or gear == "M") and absSpeed <= (AVAS_FWD_MAX_MS + 0.56) then
      desired = "forward"
    elseif gear == "R" and absSpeed <= (AVAS_REV_MAX_MS + 0.56) then
      desired = "reverse"
    end
  end

  if desired ~= state.avasState then
    if desired == "forward" then
      obj:playSFX(state.avasFwdSound)
      obj:stopSFX(state.avasRevSound)
    elseif desired == "reverse" then
      obj:playSFX(state.avasRevSound)
      obj:stopSFX(state.avasFwdSound)
    else
      obj:stopSFX(state.avasFwdSound)
      obj:stopSFX(state.avasRevSound)
    end
    state.avasState = desired
  end

  if desired == "forward" then
    local rise = linearScale(absSpeed, 0.0, AVAS_FWD_MAX_MS, 0.40, 1.0)
    local fadeOut = linearScale(absSpeed, 7.50, 8.89, 1.0, 0.0)
    local vol = 0.36 * clamp(rise * fadeOut, 0, 1)
    local pitch = linearScale(absSpeed, 0.0, AVAS_FWD_MAX_MS, 0.85, 1.18)
    obj:setVolumePitchCT(state.avasFwdSound, vol, pitch, clamp(absSpeed / AVAS_FWD_MAX_MS, 0, 1), 0)
  elseif desired == "reverse" then
    local rise = linearScale(absSpeed, 0.0, AVAS_REV_MAX_MS, 0.55, 1.0)
    local fadeOut = linearScale(absSpeed, 4.72, 6.11, 1.0, 0.0)
    local vol = 0.42 * clamp(rise * fadeOut, 0, 1)
    obj:setVolumePitchCT(state.avasRevSound, vol, 1.0, clamp(absSpeed / AVAS_REV_MAX_MS, 0, 1), 0)
  end
end

local function updateSystemTones(ignitionOn)
  local driveMode = electrics.values.evDriveMode
  local pointTurn = (electrics.values.evPointTurn or 0) > 0.5 and 1 or 0
  local launchState = electrics.values.evLaunchControl or 0

  if not state.primed then
    state.primed = true
    state.prevIgnitionOn = ignitionOn
    state.prevDriveMode = driveMode
    state.prevPointTurn = pointTurn
    state.prevLaunchState = launchState
    return
  end

  -- HV Contactor engage/disengage click (SND-05)
  if ignitionOn ~= state.prevIgnitionOn then
    if ignitionOn then
      obj:playSFXOnceCT("event:>Vehicle>Interior>Handbrake_Electric>Electric_01_Lock", state.contactorNode, 0.30, 1.25, 0, 0)
    else
      obj:playSFXOnceCT("event:>Vehicle>Interior>Handbrake_Electric>Electric_01_Unlock", state.contactorNode, 0.24, 1.15, 0, 0)
    end
    state.prevIgnitionOn = ignitionOn
  end

  -- Drive mode switch / Point Turn / Launch Control ready chimes
  if ignitionOn then
    if driveMode and state.prevDriveMode and driveMode ~= state.prevDriveMode then
      obj:playSFXOnceCT("event:>Vehicle>Interior>Indicator>AU5_Click", state.cabinNode, 0.26, 1.12, 0, 0)
    end
    if pointTurn ~= state.prevPointTurn then
      obj:playSFXOnceCT("event:>Vehicle>Interior>Indicator>AU5_Click", state.cabinNode, 0.30, pointTurn == 1 and 1.32 or 0.88, 0, 0)
    end
    if state.prevLaunchState < 2 and launchState == 2 then
      obj:playSFXOnceCT("event:>Vehicle>Interior>Indicator>AU5_Click", state.cabinNode, 0.34, 1.45, 0, 0)
    end
  end

  state.prevDriveMode = driveMode
  state.prevPointTurn = pointTurn
  state.prevLaunchState = launchState
end

local function updateGFX(dt)
  local ignitionOn = (electrics.values.ignitionLevel or 0) > 1
  local gear = electrics.values.gear
  local absSpeed = abs(electrics.values.wheelspeed or 0)

  updateAvas(ignitionOn, gear, absSpeed)
  updateSystemTones(ignitionOn)
end

local function reset()
  stopAvas()
  state.primed = false
end

local function init(jbeamData)
  state.primed = false
  state.avasState = "stopped"
end

local function initSounds(jbeamData)
  state.fwdNode = findNodeIndex({ "f18", "f15", "rad2" })
  state.revNode = findNodeIndex({ "r2", "r1", "evb1" })
  state.contactorNode = findNodeIndex({ "evb1", "f4r", "f8r" })
  state.cabinNode = findNodeIndex({ "dsh2", "f7", "dsh3" })

  state.avasFwdSound = obj:createSFXSource2("event:>Engine>Pedestrian Warning>Version_02", "AudioDefaultLoop3D", "evAvasForward", state.fwdNode, 0)
  state.avasRevSound = obj:createSFXSource2("event:>Engine>Pedestrian Warning>Version_01", "AudioDefaultLoop3D", "evAvasReverse", state.revNode, 0)
  state.avasState = "stopped"
end

local function resetSounds()
  stopAvas()
end

M.init = init
M.reset = reset
M.initSounds = initSounds
M.resetSounds = resetSounds
M.updateGFX = updateGFX

return M
