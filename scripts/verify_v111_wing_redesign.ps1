param(
    [string]$Level = "smallgrid",
    [int]$WatchdogSec = 300,
    [int]$MaxBytes = 2097152
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
$BeamNGExe = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\Bin64\BeamNG.drive.x64.exe"
$BeamNGWorkDir = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive"
$BeamNGUserDir = Join-Path $env:LOCALAPPDATA "BeamNG\BeamNG.drive\current"
$ScreenshotsDir = Join-Path $BeamNGUserDir "screenshots"
$TempLuaPath = Join-Path $BeamNGUserDir "lua\ge\extensions\util\evV111WingVerify.lua"
$UserReportPath = Join-Path $BeamNGUserDir "v111_wing_verify.json"
$OutReportPath = Join-Path $ProjectRoot "docs\validation\v111_wing_verify.json"
$OutShotsDir = Join-Path $ProjectRoot "docs\validation\v111_wing_redesign"
$LogPath = Join-Path $BeamNGUserDir "beamng.log"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$runningBeam = Get-Process -Name "BeamNG.drive*" -ErrorAction SilentlyContinue
if ($runningBeam) {
    throw "ABORTED: BeamNG.drive is already running (PID: $($runningBeam.Id -join ',')). Close it before running verification."
}

$luaParent = Split-Path -Path $TempLuaPath -Parent
if (!(Test-Path $luaParent)) { New-Item -ItemType Directory -Path $luaParent -Force | Out-Null }
if (!(Test-Path $ScreenshotsDir)) { New-Item -ItemType Directory -Path $ScreenshotsDir -Force | Out-Null }
if (!(Test-Path $OutShotsDir)) { New-Item -ItemType Directory -Path $OutShotsDir -Force | Out-Null }
if (Test-Path $UserReportPath) { Remove-Item -Path $UserReportPath -Force -ErrorAction SilentlyContinue }

$shotNames = @(
    "01_stage3_airbrake_top.png",
    "02_stage3_airbrake_rear.png",
    "03_stage3_airbrake_under.png",
    "04_stage1_airbrake_top.png",
    "05_stage1_airbrake_rear.png",
    "06_stage2_airbrake_top.png",
    "07_stowed_closed.png"
)
foreach ($sn in $shotNames) {
    $p = Join-Path $ScreenshotsDir $sn
    if (Test-Path $p) { Remove-Item -Path $p -Force -ErrorAction SilentlyContinue }
}

$luaContent = @"
-- Automated in-game v1.1.1 active rear wing redesign & in-place airbrake verification
local M = {}

M.dependencies = { "render_renderViews", "core_vehicles", "core_jobsystem" }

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
local function __vRun()
%s
end
local __ok, __res = pcall(__vRun)
if not __ok then __res = { __err = tostring(__res) } end
if __res == nil then __res = {} end
obj:queueGameEngineLua(string.format("if util_evV111WingVerify and util_evV111WingVerify.onVluaReply then util_evV111WingVerify.onVluaReply(%%d, %%q) end", %d, jsonEncode(__res)))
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
    if controller.mainController and controller.mainController.shiftToGearIndex and idxMap[%q] ~= nil then
      controller.mainController.shiftToGearIndex(idxMap[%q])
    end
  ]], targetGear, targetGear))
  job.sleep(0.4)
end

local function captureShot(job, veh, filename, relOffset, lookRelOffset, fov)
  local center = vec3(veh:getPosition()) + vec3(0, 0, 0.55)
  local fwd = vec3(veh:getDirectionVector()):normalized()
  local up = vec3(veh:getDirectionVectorUp()):normalized()
  local right = fwd:cross(up):normalized()

  local camPos = center + right * relOffset.x + fwd * relOffset.y + up * relOffset.z
  local target = center + right * lookRelOffset.x + fwd * lookRelOffset.y + up * lookRelOffset.z
  local camRot = quatFromDir((target - camPos):normalized(), vec3(0, 0, 1))

  local done = false
  render_renderViews.takeScreenshot({
    renderViewName = "evV111Shot",
    screenshotDelay = 0.05,
    resolution = vec3(1920, 1080, 0),
    downscaleFactor = 1,
    copyMainViewExposure = true,
    usePostEffects = true,
    allowAntialiasing = true,
    rot = camRot,
    pos = camPos,
    fov = fov or 34,
    nearPlane = 0.1,
    filename = filename,
    renderViewMaskBit = 63,
  }, function(success)
    done = true
  end)

  local waitStart = os.clock()
  while not done and (os.clock() - waitStart) < 10.0 do
    job.sleep(0.05)
  end
end

local function testInPlaceStage(job, veh, dmode, targetKmh, expectedStage, shotTop, shotRear)
  veh:setPositionRotation(0, 0, 0.25, 0, 0, 0, 1)
  job.sleep(0.8)
  shiftToGear(job, veh, "D")
  veh:queueLuaCommand(string.format([[
    local dm = controller.getController("driveModes"); if dm then dm.setDriveMode(%q, true) end
    local ae = controller.getController("etk800EvActiveAero"); if ae then ae.setAeroMode("auto") end
    electrics.values.throttleOverride = 1.0
    electrics.values.brakeOverride = 0.0
  ]], dmode))

  local targetMs = targetKmh / 3.6
  local t0 = os.clock()
  while (os.clock() - t0) < 18.0 do
    local st = evalVlua(job, veh, 'return { spd = obj:getVelocity():length(), stg = (electrics.values or {}).evAeroStage or 0 }')
    if st and st.spd >= targetMs and st.stg == expectedStage then break end
    job.sleep(0.15)
  end
  job.sleep(0.35)
  local beforeBrake = evalVlua(job, veh, 'local ae = controller.getController("etk800EvActiveAero"); local rk = ae and ae.getRearKinematics and ae.getRearKinematics() or {}; return { spdKmh = obj:getVelocity():length() * 3.6, stg = (electrics.values or {}).evAeroStage or 0, pitch = (electrics.values or {}).evAeroRearPitchDeg or 0, rSpread = rk.rSpread or -1, rCenter = rk.rCenter or -1, rFinFoldDeg = rk.rFinFoldDeg or -1, rArmDeg = rk.rArmDeg or -1 }')

  -- Apply hard brake and capture peak pitch & stage
  veh:queueLuaCommand('electrics.values.throttleOverride = 0.0; electrics.values.brakeOverride = 0.90')
  local peakPitch = 0
  local minStageDuringBrake = 99
  local maxStageDuringBrake = 0
  local capturedMidBrake = false
  local midKin = nil
  for i = 1, 14 do
    job.sleep(0.08)
    local s = evalVlua(job, veh, 'local ae = controller.getController("etk800EvActiveAero"); local rk = ae and ae.getRearKinematics and ae.getRearKinematics() or {}; return { spdKmh = obj:getVelocity():length() * 3.6, stg = (electrics.values or {}).evAeroStage or 0, pitch = (electrics.values or {}).evAeroRearPitchDeg or 0, rSpread = rk.rSpread or -1, rCenter = rk.rCenter or -1, rFinFoldDeg = rk.rFinFoldDeg or -1, rArmDeg = rk.rArmDeg or -1 }')
    if s then
      if s.pitch > peakPitch then peakPitch = s.pitch end
      if s.stg > maxStageDuringBrake then maxStageDuringBrake = s.stg end
      if s.stg < minStageDuringBrake then minStageDuringBrake = s.stg end
      if not capturedMidBrake and s.pitch >= 38.0 then
        capturedMidBrake = true
        midKin = s
        if shotTop then
          if simTimeAuthority and simTimeAuthority.pause then
            simTimeAuthority.pause(true)
          elseif bullettime and bullettime.pause then
            bullettime.pause(true)
          end
          be:setPhysicsSpeedFactor(0.0)
          job.sleep(0.1)
          captureShot(job, veh, "screenshots/" .. shotTop, vec3(-1.85, -3.75, 1.55), vec3(0.0, -1.95, 0.55), 34)
          if shotRear then
            captureShot(job, veh, "screenshots/" .. shotRear, vec3(0.0, -3.20, 0.72), vec3(0.0, -1.95, 0.55), 30)
          end
          be:setPhysicsSpeedFactor(1.0)
          if simTimeAuthority and simTimeAuthority.pause then
            simTimeAuthority.pause(false)
          elseif bullettime and bullettime.pause then
            bullettime.pause(false)
          end
        end
      end
    end
  end
  veh:queueLuaCommand('electrics.values.throttleOverride = nil; electrics.values.brakeOverride = nil')
  local kin = midKin or beforeBrake
  local kinOk = false
  if kin then
    if expectedStage == 1 then
      kinOk = (kin.rSpread <= 0.02) and (kin.rFinFoldDeg >= 269.0)
    elseif expectedStage == 2 then
      kinOk = (kin.rSpread >= 0.98) and (kin.rCenter >= 0.98) and (kin.rFinFoldDeg <= 1.0)
    else
      kinOk = (kin.rSpread >= 0.98) and (kin.rCenter >= 0.98) and (kin.rFinFoldDeg <= 1.0) and (kin.rArmDeg >= 84.0)
    end
  end
  local ok = beforeBrake and (beforeBrake.stg == expectedStage) and (peakPitch >= 40.0) and (maxStageDuringBrake == 4) and kinOk
  return {
    ok = ok,
    dmode = dmode,
    beforeBrakeStage = beforeBrake and beforeBrake.stg or -1,
    beforeBrakeKmh = beforeBrake and math.floor(beforeBrake.spdKmh + 0.5) or 0,
    peakPitchDeg = peakPitch,
    maxStageDuringBrake = maxStageDuringBrake,
    capturedMidBrake = capturedMidBrake,
    rSpread = kin and kin.rSpread or -1,
    rCenter = kin and kin.rCenter or -1,
    rFinFoldDeg = kin and kin.rFinFoldDeg or -1,
    rArmDeg = kin and kin.rArmDeg or -1,
    kinOk = kinOk
  }
end

local function runAll(job)
  if core_environment and core_environment.setTimeOfDay then
    pcall(core_environment.setTimeOfDay, { time = 0.0, play = false })
  end
  core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/848xe_quad_400.pc" })
  job.sleep(3.5)
  local veh = waitForPlayerVehicle(job, 12.0)
  if not veh then
    jsonWriteFile("v111_wing_verify.json", { status = "FAILED", error = "NO_VEHICLE" }, true)
    shutdown(1)
    return
  end

  -- 1. Static Stage 3 Airbrake (46 deg) multi-angle closeups + Manual Race Full Open + Stowed
  veh:queueLuaCommand('local ae = controller.getController("etk800EvActiveAero"); if ae then ae.setAeroMode("airbrake") end')
  local tAb = os.clock()
  while (os.clock() - tAb) < 6.0 do
    local rk = evalVlua(job, veh, 'local ae = controller.getController("etk800EvActiveAero"); return (ae and ae.getRearKinematics) and ae.getRearKinematics() or {}')
    if rk and (rk.rSpread or 0) >= 0.98 and (rk.rFinFoldDeg or 270) <= 1.0 and (rk.rPitchDeg or 0) >= 44.0 then
      break
    end
    job.sleep(0.1)
  end
  captureShot(job, veh, "screenshots/01_stage3_airbrake_top.png", vec3(-1.25, -3.05, 1.45), vec3(0.0, -1.95, 0.55), 32)
  captureShot(job, veh, "screenshots/02_stage3_airbrake_rear.png", vec3(0.0, -3.10, 0.68), vec3(0.0, -1.95, 0.52), 28)
  captureShot(job, veh, "screenshots/03_stage3_airbrake_under.png", vec3(-0.75, -2.85, 0.25), vec3(0.0, -1.95, 0.52), 28)

  veh:queueLuaCommand('local ae = controller.getController("etk800EvActiveAero"); if ae then ae.setAeroMode("stow") end')
  job.sleep(2.4)
  captureShot(job, veh, "screenshots/07_stowed_closed.png", vec3(-1.35, -3.15, 1.25), vec3(0.0, -1.95, 0.52), 32)

  -- Manual Race (Stage 3: Full Open) from Stowed
  veh:queueLuaCommand('local ae = controller.getController("etk800EvActiveAero"); if ae then ae.setAeroMode("race") end')
  local tRace = os.clock()
  local raceRk = nil
  while (os.clock() - tRace) < 6.0 do
    raceRk = evalVlua(job, veh, 'local ae = controller.getController("etk800EvActiveAero"); return (ae and ae.getRearKinematics) and ae.getRearKinematics() or {}')
    if raceRk and (raceRk.rSpread or 0) >= 0.98 and (raceRk.rCenter or 0) >= 0.98 and (raceRk.rFinFoldDeg or 270) <= 1.0 and (raceRk.rArmDeg or 0) >= 84.0 and (raceRk.rPitchDeg or 0) >= 20.0 then
      break
    end
    job.sleep(0.1)
  end
  local manualRaceOk = raceRk and (raceRk.rSpread or 0) >= 0.98 and (raceRk.rCenter or 0) >= 0.98 and (raceRk.rFinFoldDeg or 270) <= 1.0 and (raceRk.rArmDeg or 0) >= 84.0 and (raceRk.rPitchDeg or 0) >= 20.0 or false
  veh:queueLuaCommand('local ae = controller.getController("etk800EvActiveAero"); if ae then ae.setAeroMode("stow") end')
  job.sleep(2.0)

  -- 2. In-Place Airbrake Telemetry + Dynamic Mid-Brake Shots
  local s1 = testInPlaceStage(job, veh, "sport", 112, 1, "04_stage1_airbrake_top.png", "05_stage1_airbrake_rear.png")
  local s2 = testInPlaceStage(job, veh, "sport", 150, 2, "06_stage2_airbrake_top.png", nil)
  local s3 = testInPlaceStage(job, veh, "race", 178, 3, nil, nil)

  local allOk = manualRaceOk and s1.ok and s2.ok and s3.ok
  local report = {
    version = "1.1.1",
    status = allOk and "PASSED" or "FAILED",
    manualRace = {
      ok = manualRaceOk,
      rSpread = raceRk and raceRk.rSpread or -1,
      rCenter = raceRk and raceRk.rCenter or -1,
      rFinFoldDeg = raceRk and raceRk.rFinFoldDeg or -1,
      rArmDeg = raceRk and raceRk.rArmDeg or -1,
      rPitchDeg = raceRk and raceRk.rPitchDeg or -1
    },
    inPlaceAirbrake = { stage1 = s1, stage2 = s2, stage3 = s3 }
  }
  jsonWriteFile("v111_wing_verify.json", report, true)
  job.sleep(0.3)
  shutdown(0)
end

function M.onClientStartMission()
  if started then return end
  started = true
  startClock = os.clock()
  core_jobsystem.create(runAll)
end

function M.onUpdate(dt)
  if started and (os.clock() - startClock) > WATCHDOG_SEC then
    jsonWriteFile("v111_wing_verify.json", { version = "1.1.1", status = "FAILED", error = "WATCHDOG_TIMEOUT" }, true)
    shutdown(0)
  end
end

return M
"@

[System.IO.File]::WriteAllText($TempLuaPath, $luaContent, $Utf8NoBom)

function Resize-PngForRemote {
    param([string]$FilePath, [int]$LimitBytes)
    $item = Get-Item $FilePath
    if ($item.Length -lt $LimitBytes) { return }
    $origBytes = [System.IO.File]::ReadAllBytes($FilePath)
    $scale = 0.75
    $tmpPath = "$FilePath.tmp.png"
    try {
        while ($scale -ge 0.40) {
            $ms = New-Object System.IO.MemoryStream(, $origBytes)
            $img = [System.Drawing.Image]::FromStream($ms)
            try {
                $newW = [int][math]::Round($img.Width * $scale)
                $newH = [int][math]::Round($img.Height * $scale)
                $bmp = New-Object System.Drawing.Bitmap($newW, $newH)
                try {
                    $g = [System.Drawing.Graphics]::FromImage($bmp)
                    try {
                        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                        $g.DrawImage($img, 0, 0, $newW, $newH)
                    } finally { $g.Dispose() }
                    $bmp.Save($tmpPath, [System.Drawing.Imaging.ImageFormat]::Png)
                } finally { $bmp.Dispose() }
            } finally { $img.Dispose(); $ms.Dispose() }
            if ((Get-Item $tmpPath).Length -lt $LimitBytes) { break }
            $scale = [math]::Round($scale * 0.90, 3)
        }
        Move-Item -Path $tmpPath -Destination $FilePath -Force
    } finally {
        if (Test-Path $tmpPath) { Remove-Item -Path $tmpPath -Force -ErrorAction SilentlyContinue }
    }
}

try {
    $args = "-level $Level -onLevelLoad_ext util/evV111WingVerify"
    Write-Host "LAUNCHING_BEAMNG_V111_WING_VERIFY: $args"
    $proc = Start-Process -FilePath $BeamNGExe -WorkingDirectory $BeamNGWorkDir -ArgumentList $args -PassThru
    $exited = $proc.WaitForExit(($WatchdogSec + 30) * 1000)
    if (-not $exited) { $proc.Kill(); throw "V111_WING_VERIFY_TIMEOUT" }
    Write-Host "BEAMNG_EXIT_CODE: $($proc.ExitCode)"
    if (!(Test-Path $UserReportPath)) { throw "REPORT_MISSING: $UserReportPath" }
    Copy-Item -Force $UserReportPath $OutReportPath
    Add-Type -AssemblyName System.Drawing
    foreach ($sn in $shotNames) {
        $src = Join-Path $ScreenshotsDir $sn
        if (Test-Path $src) {
            Resize-PngForRemote -FilePath $src -LimitBytes $MaxBytes
            Copy-Item -Force $src (Join-Path $OutShotsDir $sn)
            $len = (Get-Item (Join-Path $OutShotsDir $sn)).Length
            Write-Host "SHOT_OK: $sn ($len bytes)"
        } else {
            Write-Host "SHOT_MISSING: $sn"
        }
    }
    Get-Content -Raw $OutReportPath
} finally {
    if (Test-Path $TempLuaPath) { Remove-Item -Path $TempLuaPath -Force -ErrorAction SilentlyContinue }
}
