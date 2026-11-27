param(
    [string]$Level = "smallgrid",
    [int]$WatchdogSec = 240
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
$BeamNGExe = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\Bin64\BeamNG.drive.x64.exe"
$BeamNGWorkDir = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive"
$BeamNGUserDir = Join-Path $env:LOCALAPPDATA "BeamNG\BeamNG.drive\current"
$TempLuaPath = Join-Path $BeamNGUserDir "lua\ge\extensions\util\evQaAcceptance.lua"
$UserReportPath = Join-Path $BeamNGUserDir "qa_acceptance_v1.0.0.json"
$OutReportPath = Join-Path $ProjectRoot "docs\validation\qa_acceptance_v1.0.0.json"
$LogPath = Join-Path $BeamNGUserDir "beamng.log"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$runningBeam = Get-Process -Name "BeamNG.drive*" -ErrorAction SilentlyContinue
if ($runningBeam) {
    throw "ABORTED: BeamNG.drive is already running (PID: $($runningBeam.Id -join ',')). Close it before running QA acceptance."
}

if (!(Test-Path $BeamNGExe)) {
    throw "BEAMNG_NOT_FOUND: $BeamNGExe"
}

$luaParent = Split-Path -Path $TempLuaPath -Parent
if (!(Test-Path $luaParent)) {
    New-Item -ItemType Directory -Path $luaParent -Force | Out-Null
}
if (Test-Path $UserReportPath) {
    Remove-Item -Path $UserReportPath -Force -ErrorAction SilentlyContinue
}

$luaContent = @"
-- Temporary automated in-game QA acceptance extension (QA-05..QA-09)
local M = {}

M.dependencies = { "core_vehicles", "core_jobsystem", "core_vehicle_manager", "core_vehicle_partmgmt" }

local started = false
local startClock = os.clock()
local WATCHDOG_SEC = $WatchdogSec
local reqSeq = 0
local replies = {}

function M.onVluaReply(reqId, jsonStr)
  replies[reqId] = jsonDecode(jsonStr) or {}
end

local function evalVlua(job, veh, bodyCode, timeoutSec)
  reqSeq = reqSeq + 1
  local id = reqSeq
  replies[id] = nil
  local wrapped = string.format([[
local function __qaRun()
%s
end
local __ok, __res = pcall(__qaRun)
if not __ok then
  __res = { __err = tostring(__res) }
end
if __res == nil then __res = {} end
obj:queueGameEngineLua(string.format("if util_evQaAcceptance and util_evQaAcceptance.onVluaReply then util_evQaAcceptance.onVluaReply(%%d, %%q) end", %d, jsonEncode(__res)))
]], bodyCode, id)
  veh:queueLuaCommand(wrapped)
  local t0 = os.clock()
  local lim = timeoutSec or 10.0
  while replies[id] == nil and (os.clock() - t0) < lim do
    job.sleep(0.05)
  end
  local out = replies[id]
  replies[id] = nil
  return out
end

local function waitForPlayerVehicle(job, timeoutSec)
  local t0 = os.clock()
  local lim = timeoutSec or 15.0
  while (os.clock() - t0) < lim do
    local veh = getPlayerVehicle(0)
    if veh then
      return veh
    end
    job.sleep(0.1)
  end
  return nil
end

local function shiftToGear(job, veh, targetGear)
  veh:queueLuaCommand(string.format([[
    if controller.mainController and controller.mainController.setGearboxMode then
      controller.mainController.setGearboxMode("realistic")
    end
    local idxMap = { P = 1, N = 0, R = -1, D = 2 }
    local g = (electrics.values or {}).gear
    if g ~= %q and controller.mainController and controller.mainController.shiftToGearIndex and idxMap[%q] ~= nil then
      controller.mainController.shiftToGearIndex(idxMap[%q])
    end
  ]], targetGear, targetGear, targetGear))
  job.sleep(0.5)
  local chk = evalVlua(job, veh, 'return { gear = (electrics.values or {}).gear }')
  if chk and chk.gear == targetGear then
    return true
  end
  -- Fallback: probe indices -1..3
  for _, idx in ipairs({ 1, 0, -1, 2, 3 }) do
    veh:queueLuaCommand(string.format('if controller.mainController and controller.mainController.shiftToGearIndex then controller.mainController.shiftToGearIndex(%d) end', idx))
    job.sleep(0.25)
    local c = evalVlua(job, veh, 'return { gear = (electrics.values or {}).gear }')
    if c and c.gear == targetGear then
      return true
    end
  end
  return false
end

local function runQa05(job)
  core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/rennspecht_8eR_quad.pc" })
  job.sleep(3.5)
  local veh = waitForPlayerVehicle(job, 10.0)
  if not veh then
    return { status = "FAILED", error = "Vehicle failed to spawn" }
  end

  local spawnChk = evalVlua(job, veh, [[
    local ev = electrics.values or {}
    return { kneel = ev.evAirKneel or 0, driveMode = ev.evDriveMode, airPreset = ev.evAirPreset }
  ]])
  if not spawnChk then
    return { status = "FAILED", error = "VLUA timeout on spawn check" }
  end

  -- Switch to realistic gearbox and shift to P
  shiftToGear(job, veh, "P")

  local function sampleStationary(expectedGear)
    local p0 = nil
    local maxTorque, maxFric, maxCoef, maxSpd, maxAng, maxDrift = 0, 0, 0, 0, 0, 0
    local lastGear = nil
    for i = 1, 20 do
      local r = evalVlua(job, veh, [[
        local ev = electrics.values or {}
        local engines = powertrain.getDevicesByCategory("engine") or {}
        local mT, mF, mC = 0, 0, 0
        for _, dev in ipairs(engines) do
          if dev.type == "electricMotor" then
            mT = math.max(mT, math.abs(dev.outputTorque1 or 0))
            mF = math.max(mF, math.abs(dev.friction or 0) + math.abs(dev.dynamicFriction or 0))
            mC = math.max(mC, math.abs(dev.torqueCoef or 0))
          end
        end
        local spd = obj:getVelocity():length()
        local rx, ry, rz = obj:getRollPitchYawAngularVelocity()
        local ang = math.max(math.abs(rx or 0), math.abs(ry or 0), math.abs(rz or 0))
        local p = obj:getPosition()
        return { gear = ev.gear, t = mT, f = mF, c = mC, spd = spd, ang = ang, px = p.x, py = p.y, pz = p.z }
      ]])
      if not r or r.__err then
        return { ok = false, error = (r and r.__err) or "VLUA timeout" }
      end
      lastGear = r.gear
      if not p0 then
        p0 = { x = r.px, y = r.py, z = r.pz }
      else
        local dx, dy, dz = r.px - p0.x, r.py - p0.y, r.pz - p0.z
        maxDrift = math.max(maxDrift, math.sqrt(dx * dx + dy * dy + dz * dz))
      end
      maxTorque = math.max(maxTorque, r.t)
      maxFric = math.max(maxFric, r.f)
      maxCoef = math.max(maxCoef, r.c)
      maxSpd = math.max(maxSpd, r.spd)
      maxAng = math.max(maxAng, r.ang)
      job.sleep(0.1)
    end
    return {
      ok = (lastGear == expectedGear) and (maxFric == 0) and (maxCoef == 0) and (maxTorque < 0.05) and (maxSpd < 0.08) and (maxAng < 0.05) and (maxDrift < 0.035),
      gear = lastGear,
      maxAbsMotorTorqueNm = maxTorque,
      maxMotorFriction = maxFric,
      maxTorqueCoef = maxCoef,
      maxSpeedMs = maxSpd,
      maxAngVelRadS = maxAng,
      posDriftM = maxDrift
    }
  end

  local resP = sampleStationary("P")

  -- Shift to N and release parking brake
  shiftToGear(job, veh, "N")
  veh:queueLuaCommand('input.event("parkingbrake", 0, 1)')
  job.sleep(2.0)
  local resN = sampleStationary("N")

  local passed = (spawnChk.kneel == 0) and resP.ok and resN.ok
  return {
    status = passed and "PASSED" or "FAILED",
    freshSpawnKneel = spawnChk.kneel,
    park = resP,
    neutral = resN
  }
end

local function runQa06(job)
  local veh = waitForPlayerVehicle(job, 10.0)
  if not veh then
    return { status = "FAILED", error = "No player vehicle" }
  end
  veh:setPositionRotation(0, 0, 0.25, 0, 0, 0, 1)
  job.sleep(1.5)

  veh:queueLuaCommand([[
    local dm = controller.getController("driveModes")
    if dm and dm.setDriveMode then dm.setDriveMode("race", true) end
    local tv = controller.getController("etk800EvTractionTV")
    if tv and tv.setTvProfile then tv.setTvProfile("race", true) end
    if controller.mainController and controller.mainController.setGearboxMode then
      controller.mainController.setGearboxMode("arcade")
    end
    input.event("parkingbrake", 0, 1)
    input.event("steering", 0, 1)
  ]])
  job.sleep(0.4)

  local base = evalVlua(job, veh, [[
    local p = obj:getPosition()
    local f = obj:getDirectionVector():normalized()
    local u = obj:getDirectionVectorUp():normalized()
    local r = f:cross(u):normalized()
    return { px = p.x, py = p.y, fx = f.x, fy = f.y, rx = r.x, ry = r.y }
  ]])
  if not base then
    return { status = "FAILED", error = "VLUA timeout reading launch baseline" }
  end

  local peakSpeedKmh, maxAbsSteer, maxAbsTvDiff, maxLatDevM, maxHeadDriftDeg = 0, 0, 0, 0, 0
  local brokenBeams = 0

  veh:queueLuaCommand('input.event("throttle", 1, 1); input.event("steering", 0, 1)')
  for step = 1, 80 do
    if step == 51 then
      veh:queueLuaCommand('input.event("steering", 0.025, 1)')
    end
    job.sleep(0.05)
    local s = evalVlua(job, veh, [[
      local ev = electrics.values or {}
      local p = obj:getPosition()
      local f = obj:getDirectionVector():normalized()
      local st = obj:calcBeamStats()
      return {
        spdKmh = math.abs(ev.wheelspeed or 0) * 3.6,
        steer = math.abs(ev.steering_input or 0),
        tvDiff = math.abs(ev.evTvDiff or 0),
        px = p.x, py = p.y,
        fx = f.x, fy = f.y,
        broken = (st and st.beams_broken) or 0
      }
    ]])
    if s and not s.__err then
      peakSpeedKmh = math.max(peakSpeedKmh, s.spdKmh)
      maxAbsSteer = math.max(maxAbsSteer, s.steer)
      maxAbsTvDiff = math.max(maxAbsTvDiff, s.tvDiff)
      if step <= 50 then
        local dx, dy = s.px - base.px, s.py - base.py
        local lat = math.abs(dx * base.rx + dy * base.ry)
        maxLatDevM = math.max(maxLatDevM, lat)
        local dot = math.max(-1, math.min(1, s.fx * base.fx + s.fy * base.fy))
        local angDeg = math.deg(math.acos(dot))
        maxHeadDriftDeg = math.max(maxHeadDriftDeg, angDeg)
      end
      brokenBeams = math.max(brokenBeams, s.broken)
    end
  end
  veh:queueLuaCommand('input.event("throttle", 0, 1); input.event("steering", 0, 1); input.event("brake", 1, 1)')
  job.sleep(1.5)
  veh:queueLuaCommand('input.event("brake", 0, 1)')

  local passed = (peakSpeedKmh >= 100.0) and (maxAbsSteer <= 0.035) and (maxAbsTvDiff < 1e-5) and (maxLatDevM < 6.0) and (maxHeadDriftDeg < 3.0) and (brokenBeams == 0)
  return {
    status = passed and "PASSED" or "FAILED",
    peakSpeedKmh = peakSpeedKmh,
    maxAbsSteer = maxAbsSteer,
    maxAbsTvDiff = maxAbsTvDiff,
    maxLateralDeviationM = maxLatDevM,
    maxHeadingDriftDeg = maxHeadDriftDeg,
    brokenBeams = brokenBeams
  }
end

local function runDropTestForConfig(job, cfgPath)
  core_vehicles.replaceVehicle("etk800", { config = cfgPath })
  job.sleep(3.0)
  local veh = waitForPlayerVehicle(job, 10.0)
  if not veh then
    return { ok = false, error = "Failed to spawn " .. cfgPath }
  end

  local rest = evalVlua(job, veh, [[
    local ev = electrics.values or {}
    local p = obj:getPosition()
    local minZ = 999
    if v and v.data and v.data.nodes then
      for cid, nd in pairs(v.data.nodes) do
        if type(nd.name) == "string" and string.sub(nd.name, 1, 3) == "evb" then
          local np = obj:getNodePosition(cid)
          if np then
            local wz = p.z + np.z
            if wz < minZ then minZ = wz end
          end
        end
      end
    end
    return { restBatteryWorldZ = minZ, evAirActive = ev.evAirActive or 0 }
  ]])
  if not rest or rest.__err then
    return { ok = false, error = "VLUA timeout reading resting clearance" }
  end

  -- Install lightweight vehicle-side peak/min sampler for high-rate impact capture
  veh:queueLuaCommand([[
    __qaDropStats = { peakVertG = 0, minBatteryWorldZ = 999, prevVz = nil }
  ]])

  local pos = vec3(veh:getPosition())
  local rot = quatFromDir(vec3(veh:getDirectionVector()), vec3(veh:getDirectionVectorUp()))
  veh:setPositionRotation(pos.x, pos.y, pos.z + 0.65, rot.x, rot.y, rot.z, rot.w)

  local peakVertG = 0
  local minBatZ = 999
  local brokenBeams = 0
  local brokenWheels = 0
  local evAirActive = 0

  for i = 1, 50 do
    job.sleep(0.05)
    local s = evalVlua(job, veh, [[
      local ev = electrics.values or {}
      local p = obj:getPosition()
      local minZ = 999
      if v and v.data and v.data.nodes then
        for cid, nd in pairs(v.data.nodes) do
          if type(nd.name) == "string" and string.sub(nd.name, 1, 3) == "evb" then
            local np = obj:getNodePosition(cid)
            if np then
              local wz = p.z + np.z
              if wz < minZ then minZ = wz end
            end
          end
        end
      end
      local gz = math.abs((sensors and (sensors.gz2 or sensors.gz) or 0) / 9.81)
      local st = obj:calcBeamStats()
      local bw = 0
      for _, wd in pairs(wheels.wheels) do
        if wd.isBroken then bw = bw + 1 end
      end
      return { gz = gz, minZ = minZ, broken = (st and st.beams_broken) or 0, bw = bw, air = ev.evAirActive or 0 }
    ]])
    if s and not s.__err then
      peakVertG = math.max(peakVertG, s.gz)
      minBatZ = math.min(minBatZ, s.minZ)
      brokenBeams = math.max(brokenBeams, s.broken)
      brokenWheels = math.max(brokenWheels, s.bw)
      evAirActive = s.air
    end
  end

  local ok = (peakVertG >= 2.0) and (brokenBeams == 0) and (brokenWheels == 0) and (minBatZ > 0.02) and (evAirActive == 1)
  return {
    ok = ok,
    config = cfgPath,
    restBatteryWorldZ = rest.restBatteryWorldZ,
    peakVertG = peakVertG,
    minBatteryWorldZ = minBatZ,
    brokenBeams = brokenBeams,
    brokenWheels = brokenWheels,
    evAirActive = evAirActive
  }
end

local function runQa07(job)
  local streetRes = runDropTestForConfig(job, "vehicles/etk800/rennspecht_8eR_quad.pc")
  local trackRes = runDropTestForConfig(job, "vehicles/etk800/kurzschluss_500.pc")
  local passed = streetRes.ok and trackRes.ok
  return {
    status = passed and "PASSED" or "FAILED",
    streetAir = streetRes,
    trackAir = trackRes
  }
end

local function runQa08(job)
  local cfgPath = "vehicles/etk800/840xe_sedan_AWD.pc"
  core_vehicles.replaceVehicle("etk800", { config = cfgPath })
  job.sleep(3.0)
  local veh = waitForPlayerVehicle(job, 10.0)
  if not veh then
    return { status = "FAILED", error = "Failed to spawn 840xe_sedan_AWD" }
  end

  local function readState(targetVeh)
    return evalVlua(job, targetVeh, [[
      local ev = electrics.values or {}
      return {
        driveMode = ev.evDriveMode,
        airPreset = ev.evAirPreset,
        airKneel = ev.evAirKneel or 0,
        airNoseLift = ev.evAirNoseLift or 0
      }
    ]])
  end

  local fresh1 = readState(veh)
  local fresh1Ok = fresh1 and fresh1.driveMode == "comfort" and fresh1.airPreset == "auto" and fresh1.airKneel == 0 and fresh1.airNoseLift == 0

  veh:queueLuaCommand([[
    local dm = controller.getController("driveModes")
    if dm and dm.setDriveMode then dm.setDriveMode("sport", true) end
    local air = controller.getController("etk800EvAirSuspension")
    if air and air.setPreset then air.setPreset("high", true) end
  ]])
  job.sleep(1.5)
  local modified = readState(veh)

  resetGameplay(0)
  job.sleep(2.0)
  local afterReset = readState(veh)
  local resetOk = afterReset and afterReset.driveMode == "sport" and afterReset.airPreset == "high" and afterReset.airKneel == 0

  core_vehicle_manager.reloadVehicle(0)
  job.sleep(4.0)
  veh = waitForPlayerVehicle(job, 10.0)
  local afterCtrlR = veh and readState(veh) or nil
  local ctrlROk = afterCtrlR and afterCtrlR.driveMode == "sport" and afterCtrlR.airPreset == "high" and afterCtrlR.airKneel == 0

  core_vehicles.replaceVehicle("etk800", { config = cfgPath })
  job.sleep(3.0)
  veh = waitForPlayerVehicle(job, 10.0)
  local fresh2 = veh and readState(veh) or nil
  local fresh2Ok = fresh2 and fresh2.driveMode == "comfort" and fresh2.airPreset == "auto" and fresh2.airKneel == 0

  local passed = fresh1Ok and resetOk and ctrlROk and fresh2Ok
  return {
    status = passed and "PASSED" or "FAILED",
    freshSpawn1 = fresh1,
    afterSetSportHigh = modified,
    afterResetPhysics = afterReset,
    afterCtrlRReload = afterCtrlR,
    freshSpawn2 = fresh2
  }
end

local function runQa09(job)
  core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/844_150_A.pc" })
  job.sleep(2.5)
  local veh = waitForPlayerVehicle(job, 10.0)
  if not veh then
    return { status = "FAILED", error = "Failed to spawn vanilla 844_150_A" }
  end

  local cfg = core_vehicle_partmgmt.getConfig()
  if not cfg or not cfg.parts then
    cfg = jsonReadFile("vehicles/etk800/844_150_A.pc")
  end
  if not cfg or not cfg.parts then
    return { status = "FAILED", error = "Could not load vanilla 844_150_A config" }
  end

  cfg.parts.etk_engine = "etk800_ev_frontbay"
  cfg.parts.etk800_fueltank = "etk800_ev_battery_65_liion"
  cfg.parts.etk800_differential_R = "etk800_ev_eaxle_R_single"
  cfg.parts.etk800_ev_motor_R = "etk800_ev_motor_R_100"
  cfg.parts.etk800_ev_diff_R = "etk800_ev_diff_R_open"
  cfg.parts.etk800_ev_halfshafts_R = "etk800_ev_halfshafts_R"
  cfg.parts.etk_DSE = "etk800_ev_DSE"
  cfg.parts.etk800_radiator = "etk800_ev_radiator_standard"
  cfg.parts.skin_gauges = "etk800_ev_gauges_metric"

  cfg.parts.etk800_driveshaft_R = ""
  cfg.parts.etk800_exhausttips_i4 = ""
  cfg.parts.etk_transmission = ""
  cfg.parts.etk_transfer_case = ""
  cfg.parts.etk_converter = ""
  cfg.parts.etk_exhaust_i4_2_0_petrol = nil
  cfg.parts["etk_exhaust_i4_2.0_petrol"] = ""
  cfg.parts["etk_intake_i4_2.0_petrol"] = ""
  cfg.parts.etk_oilpan_i4 = ""
  cfg.parts["etk_engine_i4_2.0_ecu"] = ""
  cfg.parts["etk_engine_i4_2.0_internals"] = ""
  cfg.parts.etk_enginemounts = ""
  cfg.parts.etk_engine_ecu_speedlimit = ""

  cfg.vars = cfg.vars or {}
  cfg.vars["$fuel"] = 65

  local okSet = pcall(core_vehicle_partmgmt.setConfig, cfg)
  if not okSet then
    core_vehicles.replaceVehicle("etk800", { config = cfg })
  end
  job.sleep(4.0)
  veh = waitForPlayerVehicle(job, 10.0)
  if not veh then
    return { status = "FAILED", error = "Converted vehicle missing after setConfig" }
  end

  local convInfo = evalVlua(job, veh, [[
    local ev = electrics.values or {}
    local evDrive = controller.getController("etk800EvDrive")
    local ds = evDrive and evDrive.getDrivetrainState() or {}
    local st = obj:calcBeamStats()
    return {
      evMotorCount = ev.evMotorCount or 0,
      evHasRearMotor = ev.evHasRearMotor or 0,
      evHasFrontMotor = ev.evHasFrontMotor or 0,
      topology = ds.topology,
      evBatteryKwh = ev.evBatteryKwh or 0,
      evDriveMode = ev.evDriveMode,
      brokenBeams = (st and st.beams_broken) or 0
    }
  ]])
  if not convInfo or convInfo.__err then
    return { status = "FAILED", error = "VLUA timeout after conversion" }
  end

  -- Drive forward in Arcade mode
  veh:queueLuaCommand([[
    if controller.mainController and controller.mainController.setGearboxMode then
      controller.mainController.setGearboxMode("arcade")
    end
    input.event("parkingbrake", 0, 1)
    input.event("throttle", 1.0, 1)
  ]])
  local peakFwdKmh = 0
  for i = 1, 35 do
    job.sleep(0.1)
    local sp = evalVlua(job, veh, [[
      local fwd = obj:getDirectionVector():normalized()
      local vFwd = obj:getVelocity():dot(fwd)
      return { fwdKmh = vFwd * 3.6 }
    ]])
    if sp and not sp.__err then
      peakFwdKmh = math.max(peakFwdKmh, sp.fwdKmh)
    end
  end

  veh:queueLuaCommand('input.event("throttle", 0, 1); input.event("brake", 1, 1)')
  job.sleep(2.4)
  veh:queueLuaCommand('input.event("brake", 0, 1)')

  -- Reverse test in realistic mode
  shiftToGear(job, veh, "R")
  veh:queueLuaCommand('input.event("throttle", 0.5, 1)')
  local minSignedSpeedMs = 0
  for i = 1, 15 do
    job.sleep(0.1)
    local sp = evalVlua(job, veh, [[
      local fwd = obj:getDirectionVector():normalized()
      local vFwd = obj:getVelocity():dot(fwd)
      return { vFwd = vFwd, gear = (electrics.values or {}).gear }
    ]])
    if sp and not sp.__err then
      minSignedSpeedMs = math.min(minSignedSpeedMs, sp.vFwd)
    end
  end

  veh:queueLuaCommand('input.event("throttle", 0, 1); input.event("brake", 1, 1)')
  job.sleep(1.8)
  veh:queueLuaCommand('input.event("brake", 0, 1)')
  shiftToGear(job, veh, "P")
  local parkChk = evalVlua(job, veh, [[
    local ev = electrics.values or {}
    local engines = powertrain.getDevicesByCategory("engine") or {}
    local mT = 0
    for _, dev in ipairs(engines) do
      if dev.type == "electricMotor" then mT = math.max(mT, math.abs(dev.outputTorque1 or 0)) end
    end
    return { gear = ev.gear, maxAbsMotorTorqueNm = mT }
  ]])

  local passed = (convInfo.evMotorCount == 1)
    and (convInfo.evHasRearMotor == 1)
    and (convInfo.evHasFrontMotor == 0)
    and (convInfo.topology == "RWD_SINGLE")
    and (convInfo.evBatteryKwh > 50)
    and (convInfo.evDriveMode == "comfort")
    and (convInfo.brokenBeams == 0)
    and (peakFwdKmh >= 25.0)
    and (minSignedSpeedMs <= -2.0)
    and (parkChk and parkChk.gear == "P" and parkChk.maxAbsMotorTorqueNm < 0.05)

  return {
    status = passed and "PASSED" or "FAILED",
    conversion = convInfo,
    peakFwdKmh = peakFwdKmh,
    minSignedSpeedMs = minSignedSpeedMs,
    parkCheck = parkChk
  }
end

local function startSuite()
  if started then return end
  started = true

  core_jobsystem.create(function(job)
    job.sleep(2.0)
    log("I", "evQaAcceptance", "Starting QA-05..QA-09 acceptance suite on $Level")

    local gates = {}
    local ok5, r5 = pcall(runQa05, job)
    gates["QA-05"] = ok5 and r5 or { status = "FAILED", error = tostring(r5) }
    log("I", "evQaAcceptance", "QA-05=" .. tostring(gates["QA-05"].status))

    local ok6, r6 = pcall(runQa06, job)
    gates["QA-06"] = ok6 and r6 or { status = "FAILED", error = tostring(r6) }
    log("I", "evQaAcceptance", "QA-06=" .. tostring(gates["QA-06"].status))

    local ok7, r7 = pcall(runQa07, job)
    gates["QA-07"] = ok7 and r7 or { status = "FAILED", error = tostring(r7) }
    log("I", "evQaAcceptance", "QA-07=" .. tostring(gates["QA-07"].status))

    local ok8, r8 = pcall(runQa08, job)
    gates["QA-08"] = ok8 and r8 or { status = "FAILED", error = tostring(r8) }
    log("I", "evQaAcceptance", "QA-08=" .. tostring(gates["QA-08"].status))

    local ok9, r9 = pcall(runQa09, job)
    gates["QA-09"] = ok9 and r9 or { status = "FAILED", error = tostring(r9) }
    log("I", "evQaAcceptance", "QA-09=" .. tostring(gates["QA-09"].status))

    local allPassed = true
    for _, k in ipairs({ "QA-05", "QA-06", "QA-07", "QA-08", "QA-09" }) do
      if not gates[k] or gates[k].status ~= "PASSED" then
        allPassed = false
      end
    end

    local report = {
      version = "1.0.0",
      level = "$Level",
      status = allPassed and "PASSED" or "FAILED",
      gates = gates
    }
    writeFile("qa_acceptance_v1.0.0.json", jsonEncode(report))
    log("I", "evQaAcceptance", "EV_QA_ACCEPTANCE_DONE status=" .. tostring(report.status))
    job.sleep(0.5)
    shutdown(0)
  end)
end

local function onWorldReadyState(state)
  if state == 2 then
    startSuite()
  end
end

local function onUpdate(dtReal, dtSim, dtRaw)
  if (os.clock() - startClock) > WATCHDOG_SEC then
    log("W", "evQaAcceptance", "Watchdog timeout reached, shutting down")
    shutdown(4)
    return
  end
  if worldReadyState == 2 and not started then
    startSuite()
  end
end

M.onWorldReadyState = onWorldReadyState
M.onUpdate = onUpdate

return M
"@

try {
    [System.IO.File]::WriteAllText($TempLuaPath, $luaContent, $Utf8NoBom)
    Write-Output ("LAUNCHING_BEAMNG_QA: -level {0} -onLevelLoad_ext util/evQaAcceptance" -f $Level)
    $proc = Start-Process -FilePath $BeamNGExe -ArgumentList "-level", $Level, "-onLevelLoad_ext", "util/evQaAcceptance" -WorkingDirectory $BeamNGWorkDir -PassThru -Wait
    Write-Output ("BEAMNG_EXIT_CODE: {0}" -f $proc.ExitCode)
    if ($proc.ExitCode -ne 0) {
        throw "BEAMNG_QA_FAILED: BeamNG.drive exited with code $($proc.ExitCode)."
    }
    if (!(Test-Path $UserReportPath)) {
        throw "QA_REPORT_MISSING: Expected $UserReportPath was not written by evQaAcceptance.lua."
    }

    $rawJson = Get-Content -Path $UserReportPath -Raw -Encoding UTF8
    $reportObj = $rawJson | ConvertFrom-Json

    $logErrors = @()
    if (Test-Path $LogPath) {
        $hits = Select-String -Path $LogPath -Pattern "\|E\|.*(etk800Ev|etk800_ev|evQaAcceptance)" -ErrorAction SilentlyContinue
        foreach ($h in $hits) {
            $logErrors += $h.Line
        }
    }

    $finalObj = [PSCustomObject]@{
        generatedAtUtc  = (Get-Date).ToUniversalTime().ToString("o")
        version         = "1.0.0"
        level           = $Level
        status          = if (($reportObj.status -eq "PASSED") -and ($logErrors.Count -eq 0)) { "PASSED" } else { "FAILED" }
        beamngLogErrors = @($logErrors)
        gates           = $reportObj.gates
    }

    $outParent = Split-Path -Path $OutReportPath -Parent
    if (!(Test-Path $outParent)) {
        New-Item -ItemType Directory -Path $outParent -Force | Out-Null
    }
    $formatted = ($finalObj | ConvertTo-Json -Depth 10) + "`n"
    [System.IO.File]::WriteAllText($OutReportPath, $formatted, $Utf8NoBom)
    Write-Output ("QA_REPORT_SAVED: {0}" -f $OutReportPath)

    if ($finalObj.status -ne "PASSED") {
        Write-Output $formatted
        throw "QA_ACCEPTANCE_FAILED: One or more QA gates or beamng.log checks failed."
    }
    Write-Output ("QA_ACCEPTANCE_PASSED: 5/5 gates (QA-05..QA-09), {0} mod errors in beamng.log" -f $logErrors.Count)
} finally {
    if (Test-Path $TempLuaPath) {
        Remove-Item -Path $TempLuaPath -Force -ErrorAction SilentlyContinue
        Write-Output "CLEANUP_TMP_LUA: Removed $TempLuaPath"
    }
    if (Test-Path $UserReportPath) {
        Remove-Item -Path $UserReportPath -Force -ErrorAction SilentlyContinue
    }
}
