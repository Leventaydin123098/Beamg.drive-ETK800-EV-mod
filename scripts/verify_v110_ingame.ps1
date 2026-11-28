param(
    [string]$Level = "smallgrid",
    [int]$WatchdogSec = 540,
    [switch]$OnlyTestA,
    [switch]$OnlyTestD
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
$BeamNGExe = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\Bin64\BeamNG.drive.x64.exe"
$BeamNGWorkDir = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive"
$BeamNGUserDir = Join-Path $env:LOCALAPPDATA "BeamNG\BeamNG.drive\current"
$TempLuaPath = Join-Path $BeamNGUserDir "lua\ge\extensions\util\evV110Verify.lua"
$UserReportPath = Join-Path $BeamNGUserDir "v110_telemetry_verify.json"
$OutReportPath = Join-Path $ProjectRoot "docs\validation\v110_telemetry_verify.json"
$LogPath = Join-Path $BeamNGUserDir "beamng.log"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$runningBeam = Get-Process -Name "BeamNG.drive*" -ErrorAction SilentlyContinue
if ($runningBeam) {
    throw "ABORTED: BeamNG.drive is already running (PID: $($runningBeam.Id -join ',')). Close it before running verification."
}

$luaParent = Split-Path -Path $TempLuaPath -Parent
if (!(Test-Path $luaParent)) {
    New-Item -ItemType Directory -Path $luaParent -Force | Out-Null
}
if (Test-Path $UserReportPath) {
    Remove-Item -Path $UserReportPath -Force -ErrorAction SilentlyContinue
}

$luaContent = @"
-- Automated in-game v1.1.0 telemetry verification (Tests A, B, C, D)
local M = {}

M.dependencies = { "core_vehicles", "core_jobsystem" }

local started = false
local startClock = os.clock()
local simClock = 0.0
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
local function __vRun()
%s
end
local __ok, __res = pcall(__vRun)
if not __ok then __res = { __err = tostring(__res) } end
if __res == nil then __res = {} end
obj:queueGameEngineLua(string.format("if util_evV110Verify and util_evV110Verify.onVluaReply then util_evV110Verify.onVluaReply(%%d, %%q) end", %d, jsonEncode(__res)))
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
    if veh then return veh end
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
  job.sleep(0.4)
  local chk = evalVlua(job, veh, 'return { gear = (electrics.values or {}).gear }')
  if chk and chk.gear == targetGear then return true end
  for _, idx in ipairs({ 2, 1, 0, -1, 3 }) do
    veh:queueLuaCommand(string.format('if controller.mainController and controller.mainController.shiftToGearIndex then controller.mainController.shiftToGearIndex(%d) end', idx))
    job.sleep(0.2)
    local c = evalVlua(job, veh, 'return { gear = (electrics.values or {}).gear }')
    if c and c.gear == targetGear then return true end
  end
  return false
end

local function measureAxleWorldZ(job, veh)
  return evalVlua(job, veh, [[
    local pos = obj:getPosition()
    local fz, fc, rz, rc = 0, 0, 0, 0
    for cid, nd in pairs(v.data.nodes or {}) do
      if nd.name == "fs1l" or nd.name == "fs1r" then
        fz = fz + (pos.z + obj:getNodePosition(cid).z); fc = fc + 1
      elseif nd.name == "r1ll" or nd.name == "r1rr" then
        rz = rz + (pos.z + obj:getNodePosition(cid).z); rc = rc + 1
      end
    end
    return {
      frontZ = fc > 0 and (fz / fc) or 0,
      rearZ = rc > 0 and (rz / rc) or 0,
      evAirHeightFrontMm = (electrics.values or {}).evAirHeightFrontMm or 0,
      evAirHeightRearMm = (electrics.values or {}).evAirHeightRearMm or 0
    }
  ]])
end

-- TEST A: 10/10 Configs Spawn + P->D + Steer + Throttle + Air Ride Heights (+ Vanilla Stock Reference)
local function runTestA(job)
  local vanillaConfigs = { "844_150_A", "856xc_300_A", "rennspecht_8r_A" }
  local vanillaRef = {}
  for _, vcfg in ipairs(vanillaConfigs) do
    core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/" .. vcfg .. ".pc" })
    job.sleep(2.2)
    local vveh = waitForPlayerVehicle(job, 12.0)
    if vveh then
      local vh = measureAxleWorldZ(job, vveh)
      vanillaRef[vcfg] = {
        frontZ = math.floor(vh.frontZ * 1000 + 0.5) / 1000,
        rearZ = math.floor(vh.rearZ * 1000 + 0.5) / 1000
      }
    end
  end

  local configs = {
    "840e_sedan_RWD", "840xe_sedan_AWD", "850e_wagon_RWD", "850xe_wagon_AWD",
    "850xce_cross", "848xe_quad_400", "854e_police_eu", "858e_drift_EV",
    "rennspecht_8eR_quad", "kurzschluss_500"
  }
  local results = {}
  local allOk = true
  for _, cfg in ipairs(configs) do
    core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/" .. cfg .. ".pc" })
    job.sleep(2.4)
    local veh = waitForPlayerVehicle(job, 12.0)
    local base = evalVlua(job, veh, [[
      return {
        broken = beamstate and beamstate.getBrokenBeamCount and beamstate.getBrokenBeamCount() or 0,
        motorCount = (electrics.values or {}).evMotorCount or 0,
        airActive = (electrics.values or {}).evAirActive or 0,
        airTrack = (electrics.values or {}).evAirTrackMode or 0,
        maxKw = (electrics.values or {}).evTotalMaxPowerKw or 0
      }
    ]])

    local heights = nil
    if base and base.airActive == 1 and base.airTrack == 0 then
      local hAuto = measureAxleWorldZ(job, veh)
      veh:queueLuaCommand('local a=controller.getController("etk800EvAirSuspension"); if a then a.setPreset("low", true) end')
      job.sleep(2.2)
      local hLow = measureAxleWorldZ(job, veh)
      veh:queueLuaCommand('local a=controller.getController("etk800EvAirSuspension"); if a then a.setPreset("high", true) end')
      job.sleep(2.8)
      local hHigh = measureAxleWorldZ(job, veh)
      veh:queueLuaCommand('local a=controller.getController("etk800EvAirSuspension"); if a then a.setPreset("auto", true) end')
      job.sleep(1.5)
      heights = {
        autoF = math.floor(hAuto.frontZ * 1000 + 0.5) / 1000,
        autoR = math.floor(hAuto.rearZ * 1000 + 0.5) / 1000,
        lowF = math.floor(hLow.frontZ * 1000 + 0.5) / 1000,
        lowR = math.floor(hLow.rearZ * 1000 + 0.5) / 1000,
        highF = math.floor(hHigh.frontZ * 1000 + 0.5) / 1000,
        highR = math.floor(hHigh.rearZ * 1000 + 0.5) / 1000,
        autoMmF = hAuto.evAirHeightFrontMm,
        lowMmF = hLow.evAirHeightFrontMm,
        highMmF = hHigh.evAirHeightFrontMm
      }
    end

    local frontBalPersist = nil
    if cfg == "840xe_sedan_AWD" then
      veh:queueLuaCommand('local d=controller.getController("etk800EvDrive"); if d and d.setFrontPowerBalanceScale then d.setFrontPowerBalanceScale(0.50) end')
      job.sleep(0.2)
      veh:queueLuaCommand('obj:requestReset(RESET_PHYSICS)')
      job.sleep(0.8)
      local fb = evalVlua(job, veh, 'local d=controller.getController("etk800EvDrive"); return { scale = d and d.getFrontPowerBalanceScale and d.getFrontPowerBalanceScale() or -1 }')
      frontBalPersist = fb and (math.abs(fb.scale - 0.50) < 0.02) or false
      veh:queueLuaCommand('local d=controller.getController("etk800EvDrive"); if d and d.setFrontPowerBalanceScale then d.setFrontPowerBalanceScale(1.0) end')
      job.sleep(0.2)
    end

    local shiftedD = shiftToGear(job, veh, "D")
    veh:queueLuaCommand('input.event("steering", 0.50, 1); electrics.values.throttleOverride = 0.55; electrics.values.brakeOverride = 0')
    job.sleep(1.1)
    local driveChk = evalVlua(job, veh, [[
      local spd = obj:getVelocity():length()
      local _, _, yawAV = obj:getRollPitchYawAngularVelocity()
      electrics.values.throttleOverride = nil
      electrics.values.brakeOverride = nil
      input.event("steering", 0, 1)
      return { speedMs = spd, absYawAV = math.abs(yawAV or 0) }
    ]])
    local ok = base and base.broken == 0 and base.motorCount > 0 and shiftedD and driveChk and driveChk.speedMs > 0.8 and driveChk.absYawAV > 0.04 and (frontBalPersist == nil or frontBalPersist == true)
    if not ok then allOk = false end
    results[cfg] = {
      ok = ok,
      broken = base and base.broken or -1,
      motorCount = base and base.motorCount or 0,
      maxKw = base and math.floor(base.maxKw + 0.5) or 0,
      shiftedD = shiftedD,
      speedMs = driveChk and math.floor(driveChk.speedMs * 100 + 0.5) / 100 or 0,
      absYawAV = driveChk and math.floor(driveChk.absYawAV * 1000 + 0.5) / 1000 or 0,
      frontBalPersist = frontBalPersist,
      heights = heights
    }
  end
  return { status = allOk and "PASSED" or "FAILED", vanillaRef = vanillaRef, configs = results }
end

-- TEST B: 180 km/h Motor Braking / Regen (Sport & Race, Level 4 & One-Pedal)
local function runTestB(job)
  local cases = {
    { cfg = "840e_sedan_RWD",  dmode = "sport", regenIdx = 5, minEntryKmh = 140, minDecel = 1.35 },
    { cfg = "840e_sedan_RWD",  dmode = "race",  regenIdx = 5, minEntryKmh = 140, minDecel = 1.35 },
    { cfg = "850e_wagon_RWD",  dmode = "race",  regenIdx = 6, minEntryKmh = 165, minDecel = 1.80 },
    { cfg = "850xe_wagon_AWD", dmode = "sport", regenIdx = 5, minEntryKmh = 160, minDecel = 1.70 },
    { cfg = "850xe_wagon_AWD", dmode = "race",  regenIdx = 6, minEntryKmh = 165, minDecel = 1.70 },
  }
  local out = {}
  local allOk = true
  local lastCfg = nil
  for _, tc in ipairs(cases) do
    if tc.cfg ~= lastCfg then
      core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/" .. tc.cfg .. ".pc" })
      job.sleep(2.5)
      lastCfg = tc.cfg
    else
      local veh0 = waitForPlayerVehicle(job, 10.0)
      veh0:setPositionRotation(0, 0, 0.35, 0, 0, 0, 1)
      job.sleep(0.6)
    end
    local veh = waitForPlayerVehicle(job, 12.0)
    shiftToGear(job, veh, "D")
    veh:queueLuaCommand(string.format([[
      local dm = controller.getController("driveModes"); if dm then dm.setDriveMode(%q, true) end
      local rg = controller.getController("etk800EvRegenBrake"); if rg then rg.setRegenMode(%d, true) end
      electrics.values.throttleOverride = 1.0
      electrics.values.brakeOverride = 0.0
    ]], tc.dmode, tc.regenIdx))
    -- Accelerate to ~180 km/h (50 m/s) or max 28s sim time
    local t0 = simClock
    while (simClock - t0) < 28.0 do
      local st = evalVlua(job, veh, 'return { spd = obj:getVelocity():length() }')
      if st and st.spd >= 49.5 then break end
      job.sleep(0.25)
    end
    -- Release throttle and measure coast regen for 1.2s sim time
    veh:queueLuaCommand([[
      electrics.values.throttleOverride = 0.0
      electrics.values.brakeOverride = 0.0
    ]])
    job.sleep(0.35)
    local s0 = evalVlua(job, veh, 'return { spd = obj:getVelocity():length(), kw = (electrics.values or {}).evRegenKw or 0, rt = (electrics.values or {}).regenThrottle or 0 }')
    local peakNegKw = s0 and s0.kw or 0
    local peakRt = s0 and s0.rt or 0
    local tStart = simClock
    for _ = 1, 10 do
      job.sleep(0.12)
      local s = evalVlua(job, veh, 'return { spd = obj:getVelocity():length(), kw = (electrics.values or {}).evRegenKw or 0, rt = (electrics.values or {}).regenThrottle or 0 }')
      if s then
        if s.kw < peakNegKw then peakNegKw = s.kw end
        if s.rt > peakRt then peakRt = s.rt end
      end
    end
    local s1 = evalVlua(job, veh, 'electrics.values.throttleOverride = nil; electrics.values.brakeOverride = nil; return { spd = obj:getVelocity():length() }')
    local dtMeas = math.max(simClock - tStart, 0.1)
    local decelMs2 = (s0 and s1) and ((s0.spd - s1.spd) / dtMeas) or 0
    local peakPs = peakNegKw * 1.35962
    local key = tc.cfg .. "_" .. tc.dmode .. "_r" .. tostring(tc.regenIdx)
    local entryKmh = s0 and math.floor(s0.spd * 3.6 + 0.5) or 0
    local ok = (entryKmh >= (tc.minEntryKmh or 140)) and (peakPs <= -75.0) and (decelMs2 >= (tc.minDecel or 1.4))
    if not ok then allOk = false end
    out[key] = {
      ok = ok,
      entryKmh = entryKmh,
      peakRegenKw = math.floor(peakNegKw * 10 + 0.5) / 10,
      peakRegenPs = math.floor(peakPs * 10 + 0.5) / 10,
      peakRegenThrottle = math.floor(peakRt * 1000 + 0.5) / 1000,
      avgDecelMs2 = math.floor(decelMs2 * 100 + 0.5) / 100
    }
  end
  return { status = allOk and "PASSED" or "FAILED", cases = out }
end

-- TEST C: Launch Control Active Aero (848xe Stage 3 ~7 deg, kurzschluss_500 DRS 0 deg)
local function runTestC(job)
  local res = {}
  -- 1. 848xe_quad_400
  core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/848xe_quad_400.pc" })
  job.sleep(2.5)
  local veh = waitForPlayerVehicle(job, 12.0)
  shiftToGear(job, veh, "D")
  veh:queueLuaCommand([[
    local dm = controller.getController("driveModes"); if dm then dm.setDriveMode("sport", true) end
    local ae = controller.getController("etk800EvActiveAero"); if ae then ae.setAeroMode("auto") end
    electrics.values.brakeOverride = 0.90
    electrics.values.throttleOverride = 0.90
  ]])
  job.sleep(2.8)
  local r848 = evalVlua(job, veh, [[
    electrics.values.brakeOverride = nil
    electrics.values.throttleOverride = nil
    return {
      launchState = (electrics.values or {}).evLaunchControl or 0,
      aeroStage = (electrics.values or {}).evAeroStage or 0,
      rearPitchDeg = (electrics.values or {}).evAeroRearPitchDeg or -1
    }
  ]])
  r848.ok = (r848.launchState >= 1) and (r848.aeroStage == 3) and (math.abs(r848.rearPitchDeg - 7.0) <= 1.5)
  res["848xe_quad_400"] = r848

  -- 2. kurzschluss_500
  core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/kurzschluss_500.pc" })
  job.sleep(2.5)
  veh = waitForPlayerVehicle(job, 12.0)
  shiftToGear(job, veh, "D")
  veh:queueLuaCommand([[
    local ae = controller.getController("etk800EvActiveAero"); if ae then ae.setAeroMode("auto") end
    electrics.values.brakeOverride = 0.90
    electrics.values.throttleOverride = 0.90
  ]])
  job.sleep(2.5)
  local rK5 = evalVlua(job, veh, [[
    electrics.values.brakeOverride = nil
    electrics.values.throttleOverride = nil
    return {
      launchState = (electrics.values or {}).evLaunchControl or 0,
      aeroStage = (electrics.values or {}).evAeroStage or 0,
      drsActive = (electrics.values or {}).evAeroDrsActive or 0,
      rearPitchDeg = (electrics.values or {}).evAeroRearPitchDeg or -1
    }
  ]])
  rK5.ok = (rK5.launchState >= 1) and (rK5.drsActive == 1) and (rK5.rearPitchDeg <= 0.5)
  res["kurzschluss_500"] = rK5

  return { status = (r848.ok and rK5.ok) and "PASSED" or "FAILED", vehicles = res }
end

-- TEST D: 250 km/h High-Speed Cornering Lateral G
local function runTestD(job)
  local cases = {
    { cfg = "848xe_quad_400",      dmode = "race",         steerMax = 0.55, minG = 1.35 },
    { cfg = "rennspecht_8eR_quad", dmode = "race",         steerMax = 0.55, minG = 1.35 },
    { cfg = "kurzschluss_500",     dmode = "track_corner", steerMax = 0.65, minG = 1.70 },
  }
  local out = {}
  local allOk = true
  for _, tc in ipairs(cases) do
    core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/" .. tc.cfg .. ".pc" })
    job.sleep(2.5)
    local veh = waitForPlayerVehicle(job, 12.0)
    shiftToGear(job, veh, "D")
    veh:queueLuaCommand(string.format([[
      local dm = controller.getController("driveModes"); if dm then dm.setDriveMode(%q, true) end
      electrics.values.throttleOverride = 1.0
      electrics.values.brakeOverride = 0.0
    ]], tc.dmode))
    -- Accelerate to ~260 km/h (72.2 m/s) so speed stays >= 245 km/h during sweeper entry
    local t0 = simClock
    while (simClock - t0) < 42.0 do
      local st = evalVlua(job, veh, 'return { spd = obj:getVelocity():length() }')
      if st and st.spd >= 72.0 then break end
      job.sleep(0.25)
    end
    -- Ramp DIRECT steering smoothly into high-speed sweeper to find true steady-state peak lateral G
    local peakLatG = 0
    local peakLatG_gx, peakLatG_vyaw = 0, 0
    local dfFAtPeak, dfRAtPeak, speedAtPeak, steerAtPeak, steerActualAtPeak, bsaAtPeak, frontBalAtPeak, heaveAtPeak = 0, 0, 0, 0, 0, 0, 1, 0
    local maxBsaDeg = 0
    local trace = {}
    for step = 1, 20 do
      local frac = math.min(1.0, step / 16.0)
      local stCmd = 0.04 + (tc.steerMax - 0.04) * frac
      veh:queueLuaCommand(string.format('input.event("steering", %.4f, FILTER_DIRECT); electrics.values.throttleOverride = 0.92', stCmd))
      job.sleep(0.22)
      local s = evalVlua(job, veh, [[
        local vel = obj:getVelocity()
        local dirFwd = obj:getDirectionVector()
        local dirUp = obj:getDirectionVectorUp()
        local dirRight = dirFwd:cross(dirUp)
        local vF = vel:dot(dirFwd)
        local vR = vel:dot(dirRight)
        local bsa = math.deg(math.abs(math.atan2(vR, math.max(vF, 5.0))))
        local _, _, yawAV = obj:getRollPitchYawAngularVelocity()
        local latG_gx = math.abs((sensors and sensors.gx2) or 0) / 9.81
        local latG_vyaw = (vF * math.abs(yawAV or 0)) / 9.81
        return {
          spdKmh = vel:length() * 3.6,
          latG_gx = latG_gx,
          latG_vyaw = latG_vyaw,
          bsaDeg = bsa,
          steerActual = (electrics.values or {}).steering_input or 0,
          dfF = (electrics.values or {}).evAeroFrontForceKg or 0,
          dfR = (electrics.values or {}).evAeroRearForceKg or 0,
          frontBal = (electrics.values or {}).evFrontPowerBalance or 1,
          heaveMm = (electrics.values or {}).evAirAeroHeaveMm or 0,
          broken = beamstate and beamstate.getBrokenBeamCount and beamstate.getBrokenBeamCount() or 0
        }
      ]])
      if s then
        if s.bsaDeg > maxBsaDeg then maxBsaDeg = s.bsaDeg end
        if step % 3 == 0 then
          table.insert(trace, string.format("st=%.2f spd=%.0f gx=%.2f vy=%.2f bsa=%.1f", stCmd, s.spdKmh, s.latG_gx, s.latG_vyaw, s.bsaDeg))
        end
        if s.spdKmh >= 200.0 and s.bsaDeg < 18.0 then
          if s.latG_gx > peakLatG_gx then
            peakLatG_gx = s.latG_gx
            dfFAtPeak = s.dfF
            dfRAtPeak = s.dfR
            speedAtPeak = s.spdKmh
            steerAtPeak = stCmd
            steerActualAtPeak = s.steerActual
            bsaAtPeak = s.bsaDeg
            frontBalAtPeak = s.frontBal
            heaveAtPeak = s.heaveMm
          end
          if s.latG_vyaw > peakLatG_vyaw then
            peakLatG_vyaw = s.latG_vyaw
          end
        end
        if s.bsaDeg > 16.0 or s.spdKmh < 185.0 then break end
      end
    end
    peakLatG = peakLatG_gx
    veh:queueLuaCommand('input.event("steering", 0, FILTER_DIRECT); electrics.values.throttleOverride = nil; electrics.values.brakeOverride = nil')
    local broken = evalVlua(job, veh, 'return { b = beamstate and beamstate.getBrokenBeamCount and beamstate.getBrokenBeamCount() or 0 }')
    local bCnt = broken and broken.b or -1
    local ok = (peakLatG >= tc.minG) and (bCnt == 0) and (maxBsaDeg < 25.0)
    if not ok then allOk = false end
    out[tc.cfg] = {
      ok = ok,
      peakLatG = math.floor(peakLatG * 100 + 0.5) / 100,
      peakLatG_vyaw = math.floor(peakLatG_vyaw * 100 + 0.5) / 100,
      speedAtPeakKmh = math.floor(speedAtPeak + 0.5),
      steerAtPeak = math.floor(steerAtPeak * 1000 + 0.5) / 1000,
      steerActualAtPeak = math.floor(steerActualAtPeak * 1000 + 0.5) / 1000,
      bsaAtPeakDeg = math.floor(bsaAtPeak * 10 + 0.5) / 10,
      aeroFrontKg = dfFAtPeak,
      aeroRearKg = dfRAtPeak,
      aeroFrontPct = (dfFAtPeak + dfRAtPeak) > 0 and math.floor((dfFAtPeak * 1000) / (dfFAtPeak + dfRAtPeak) + 0.5) / 10 or 0,
      frontBalAtPeak = math.floor(frontBalAtPeak * 100 + 0.5) / 100,
      heaveMmAtPeak = heaveAtPeak,
      maxBsaDeg = math.floor(maxBsaDeg * 10 + 0.5) / 10,
      broken = bCnt,
      trace = trace
    }
  end
  return { status = allOk and "PASSED" or "FAILED", vehicles = out }
end

local function writeReportAndQuit(report)
  jsonWriteFile("v110_telemetry_verify.json", report, true)
  log("I", "evV110Verify", "REPORT_WRITTEN status=" .. tostring(report.status))
  shutdown(0)
end

local ONLY_TEST_A = $($OnlyTestA.IsPresent.ToString().ToLower())
local ONLY_TEST_D = $($OnlyTestD.IsPresent.ToString().ToLower())

local function runAll(job)
  local rep = { version = "1.1.0", level = "$Level", tests = {} }
  if ONLY_TEST_A then
    local okA, rA = pcall(runTestA, job); rep.tests.testA = okA and rA or { status = "FAILED", error = tostring(rA) }
    rep.status = (rep.tests.testA.status == "PASSED") and "PASSED" or "FAILED"
  elseif ONLY_TEST_D then
    local okD, rD = pcall(runTestD, job); rep.tests.testD = okD and rD or { status = "FAILED", error = tostring(rD) }
    rep.status = (rep.tests.testD.status == "PASSED") and "PASSED" or "FAILED"
  else
    local okA, rA = pcall(runTestA, job); rep.tests.testA = okA and rA or { status = "FAILED", error = tostring(rA) }
    local okB, rB = pcall(runTestB, job); rep.tests.testB = okB and rB or { status = "FAILED", error = tostring(rB) }
    local okC, rC = pcall(runTestC, job); rep.tests.testC = okC and rC or { status = "FAILED", error = tostring(rC) }
    local okD, rD = pcall(runTestD, job); rep.tests.testD = okD and rD or { status = "FAILED", error = tostring(rD) }
    local allPassed = (rep.tests.testA.status == "PASSED") and (rep.tests.testB.status == "PASSED") and (rep.tests.testC.status == "PASSED") and (rep.tests.testD.status == "PASSED")
    rep.status = allPassed and "PASSED" or "FAILED"
  end
  writeReportAndQuit(rep)
end

function M.onClientStartMission()
  if started then return end
  started = true
  startClock = os.clock()
  core_jobsystem.create(runAll)
end

function M.onUpdate(dtReal, dtSim)
  simClock = simClock + (dtSim or dtReal or 0)
  if started and (os.clock() - startClock) > WATCHDOG_SEC then
    writeReportAndQuit({ version = "1.1.0", status = "FAILED", error = "WATCHDOG_TIMEOUT" })
  end
end

return M
"@

[System.IO.File]::WriteAllText($TempLuaPath, $luaContent, $Utf8NoBom)

try {
    $args = "-level $Level -onLevelLoad_ext util/evV110Verify"
    Write-Host "LAUNCHING_BEAMNG_V110_VERIFY: $args"
    $proc = Start-Process -FilePath $BeamNGExe -WorkingDirectory $BeamNGWorkDir -ArgumentList $args -PassThru
    $exited = $proc.WaitForExit(($WatchdogSec + 30) * 1000)
    if (-not $exited) {
        $proc.Kill()
        throw "V110_VERIFY_TIMEOUT"
    }
    Write-Host "BEAMNG_EXIT_CODE: $($proc.ExitCode)"
    if (!(Test-Path $UserReportPath)) {
        throw "V110_VERIFY_REPORT_MISSING: $UserReportPath"
    }
    $outParent = Split-Path -Path $OutReportPath -Parent
    if (!(Test-Path $outParent)) { New-Item -ItemType Directory -Path $outParent -Force | Out-Null }
    Copy-Item -Force $UserReportPath $OutReportPath
    $txt = Get-Content -Raw -Path $OutReportPath
    Write-Host $txt
} finally {
    if (Test-Path $TempLuaPath) {
        Remove-Item -Path $TempLuaPath -Force -ErrorAction SilentlyContinue
        Write-Host "CLEANUP_TMP_LUA: Removed $TempLuaPath"
    }
}
