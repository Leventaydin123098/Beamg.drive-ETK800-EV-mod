param(
    [string]$Level = "smallgrid",
    [string]$OutputDir = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\docs\validation\v110_visual_proofs",
    [int]$MaxBytes = 2097152,
    [int]$WatchdogSec = 300,
    [switch]$OnlyFinUnfold
)

$ErrorActionPreference = "Stop"

$BeamNGExe = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\Bin64\BeamNG.drive.x64.exe"
$BeamNGWorkDir = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive"
$BeamNGUserDir = Join-Path $env:LOCALAPPDATA "BeamNG\BeamNG.drive\current"
$ScreenshotsDir = Join-Path $BeamNGUserDir "screenshots"
$TempLuaPath = Join-Path $BeamNGUserDir "lua\ge\extensions\util\evV110VisualProofs.lua"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$runningBeam = Get-Process -Name "BeamNG.drive*" -ErrorAction SilentlyContinue
if ($runningBeam) {
    throw "ABORTED: BeamNG.drive is already running (PID: $($runningBeam.Id -join ',')). Close it before capturing visual proofs."
}

if (!(Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}
$luaParent = Split-Path -Path $TempLuaPath -Parent
if (!(Test-Path $luaParent)) {
    New-Item -ItemType Directory -Path $luaParent -Force | Out-Null
}

$runTag = "v110proof_" + (Get-Date -Format "yyyyMMdd_HHmmss")

$luaContent = @"
-- Automated v1.1.0 Visual Proof Capture (848xe fin-unfold + 46 deg airbrake + street suspension side profiles)
local M = {}
M.dependencies = { "render_renderViews", "core_vehicles", "core_jobsystem" }

local started = false
local startClock = os.clock()
local WATCHDOG_SEC = $WatchdogSec
local RUN_TAG = "$runTag"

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

local function captureShot(job, veh, fileStem, relOffset, lookRelOffset, fov)
  local ok, bb = pcall(function() return veh:getSpawnWorldOOBB() end)
  local center = (ok and bb) and vec3(bb:getCenter()) or vec3(veh:getPosition())
  local fwd = vec3(veh:getDirectionVector()):normalized()
  local up = vec3(veh:getDirectionVectorUp()):normalized()
  local right = fwd:cross(up):normalized()

  local camPos = center + right * relOffset.x + fwd * relOffset.y + up * relOffset.z
  local target = center + right * lookRelOffset.x + fwd * lookRelOffset.y + up * lookRelOffset.z
  local camRot = quatFromDir((target - camPos):normalized(), vec3(0, 0, 1))

  local done = false
  local okCap = false
  local fname = "screenshots/" .. RUN_TAG .. "_" .. fileStem .. ".png"
  render_renderViews.takeScreenshot({
    renderViewName = "evV110ProofShot",
    screenshotDelay = 0.6,
    resolution = vec3(1920, 1080, 0),
    downscaleFactor = 1,
    copyMainViewExposure = true,
    usePostEffects = true,
    allowAntialiasing = true,
    rot = camRot,
    pos = camPos,
    fov = fov or 32,
    nearPlane = 0.1,
    filename = fname,
    renderViewMaskBit = 63,
  }, function(success)
    okCap = success == true
    done = true
  end)

  local waitStart = os.clock()
  while not done and (os.clock() - waitStart) < 10.0 do
    job.sleep(0.1)
  end
  log("I", "evV110VisualProofs", "Shot " .. fname .. " done=" .. tostring(done) .. " ok=" .. tostring(okCap))
end

local function runAll(job)
  job.sleep(1.2)
  if core_environment and core_environment.setTimeOfDay then
    pcall(core_environment.setTimeOfDay, { time = 0.0, play = false })
  end

  -- Part 1: 848xe_quad_400 Rear Wing Fin-Unfold (225, 180, 90, 0 deg) + 46 deg Airbrake Close-Up
  core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/848xe_quad_400.pc" })
  job.sleep(2.8)
  local veh = waitForPlayerVehicle(job, 12.0)
  if veh then
    -- Start settled in Stage 1 (lifted, narrow, fins stowed at 270 deg under wing)
    veh:queueLuaCommand([[
      local ae = controller.getController("etk800EvActiveAero")
      if ae and ae.setAeroMode then ae.setAeroMode("stage1") end
    ]])
    job.sleep(2.4)

    -- Trigger live Stage 2 unfold (rSpread 0->0.92 in 0.575s, then rFinFoldDeg 270->0 at 340 deg/s)
    -- Pause at exact real-time unfold milestones (~225, ~180, ~90, 0 deg) so the renderer shows live kinematics!
    veh:queueLuaCommand([[
      local ae = controller.getController("etk800EvActiveAero")
      if ae and ae.setAeroMode then ae.setAeroMode("stage2") end
    ]])
    local steps = {
      { deg = 225, dt = 0.72 },
      { deg = 180, dt = 0.13 },
      { deg = 90,  dt = 0.26 },
      { deg = 0,   dt = 0.35 }
    }
    for _, st in ipairs(steps) do
      job.sleep(st.dt)
      simTimeAuthority.pause(true)
      job.sleep(0.15)
      captureShot(job, veh, string.format("01_848xe_fin_%03ddeg", st.deg), vec3(-1.45, -3.15, 0.65), vec3(-0.35, -1.95, 0.32), 28)
      simTimeAuthority.pause(false)
    end

    if not $($OnlyFinUnfold.IsPresent.ToString().ToLower()) then
      veh:queueLuaCommand([[
        local ae = controller.getController("etk800EvActiveAero")
        if ae and ae.setAeroMode then ae.setAeroMode("airbrake") end
      ]])
      job.sleep(2.4)
      captureShot(job, veh, "02_848xe_airbrake_46deg_closeup", vec3(-1.35, -2.95, 0.72), vec3(0.0, -1.95, 0.36), 28)
    end
  end

  if $($OnlyFinUnfold.IsPresent.ToString().ToLower()) then
    job.sleep(0.3)
    shutdown(0)
    return
  end

  -- Part 2: Street Suspension Side-Profile Screenshots (Auto, Low, High)
  local suspConfigs = {
    "840e_sedan_RWD",
    "850e_wagon_RWD",
    "850xe_wagon_AWD",
    "850xce_cross"
  }
  local presets = { "auto", "low", "high" }
  for _, cfg in ipairs(suspConfigs) do
    core_vehicles.replaceVehicle("etk800", { config = "vehicles/etk800/" .. cfg .. ".pc" })
    job.sleep(2.5)
    local sveh = waitForPlayerVehicle(job, 12.0)
    if sveh then
      for _, pKey in ipairs(presets) do
        sveh:queueLuaCommand(string.format([[
          local air = controller.getController("etk800EvAirSuspension")
          if air and air.setPreset then air.setPreset(%q, true) end
        ]], pKey))
        job.sleep(2.6)
        captureShot(job, sveh, string.format("03_susp_%s_%s", cfg, pKey), vec3(-6.2, 0.0, -0.05), vec3(0.0, 0.0, -0.10), 26)
      end
    end
  end

  job.sleep(0.3)
  shutdown(0)
end

function M.onWorldReadyState(st)
  if st == 2 and not started then
    started = true
    startClock = os.clock()
    core_jobsystem.create(runAll)
  end
end

function M.onUpdate(dt)
  if started and (os.clock() - startClock) > WATCHDOG_SEC then
    shutdown(1)
  end
end

return M
"@

[System.IO.File]::WriteAllText($TempLuaPath, $luaContent, $Utf8NoBom)

Add-Type -AssemblyName System.Drawing

function Downscale-ImageUnderLimit {
    param(
        [string]$SrcPath,
        [string]$DstPath,
        [int]$LimitBytes
    )
    Copy-Item -Force $SrcPath $DstPath
    $fi = Get-Item $DstPath
    if ($fi.Length -lt $LimitBytes) {
        return $fi.Length
    }
    $scales = @(0.75, 0.65, 0.55, 0.45, 0.38)
    foreach ($sc in $scales) {
        $img = [System.Drawing.Image]::FromFile($SrcPath)
        try {
            $nw = [int][Math]::Max(640, [Math]::Round($img.Width * $sc))
            $nh = [int][Math]::Max(360, [Math]::Round($img.Height * $sc))
            $bmp = New-Object System.Drawing.Bitmap($nw, $nh)
            try {
                $g = [System.Drawing.Graphics]::FromImage($bmp)
                try {
                    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                    $g.DrawImage($img, 0, 0, $nw, $nh)
                } finally { $g.Dispose() }
                $bmp.Save($DstPath, [System.Drawing.Imaging.ImageFormat]::Png)
            } finally { $bmp.Dispose() }
        } finally { $img.Dispose() }
        $fi = Get-Item $DstPath
        if ($fi.Length -lt $LimitBytes) {
            return $fi.Length
        }
    }
    return (Get-Item $DstPath).Length
}

try {
    $args = "-level $Level -onLevelLoad_ext util/evV110VisualProofs"
    Write-Host "LAUNCHING_BEAMNG_VISUAL_PROOFS: $args"
    $proc = Start-Process -FilePath $BeamNGExe -WorkingDirectory $BeamNGWorkDir -ArgumentList $args -PassThru
    $exited = $proc.WaitForExit(($WatchdogSec + 30) * 1000)
    if (-not $exited) {
        $proc.Kill()
        throw "VISUAL_PROOFS_TIMEOUT"
    }
    Write-Host "BEAMNG_EXIT_CODE: $($proc.ExitCode)"

    $captured = Get-ChildItem -Path $ScreenshotsDir -Filter "$runTag*.png" -File | Sort-Object Name
    if (-not $captured -or $captured.Count -eq 0) {
        throw "NO_SCREENSHOTS_CAPTURED matching $runTag*.png in $ScreenshotsDir"
    }
    foreach ($f in $captured) {
        $cleanName = $f.Name.Substring($runTag.Length + 1)
        $dst = Join-Path $OutputDir $cleanName
        $bytes = Downscale-ImageUnderLimit -SrcPath $f.FullName -DstPath $dst -LimitBytes $MaxBytes
        Remove-Item -Force $f.FullName -ErrorAction SilentlyContinue
        $okStr = if ($bytes -lt $MaxBytes) { "OK" } else { "OVER_LIMIT" }
        Write-Host ("  SHOT: {0} -> {1} bytes ({2})" -f $cleanName, $bytes, $okStr)
    }
    Write-Host "VISUAL_PROOFS_COMPLETE: $($captured.Count) shots saved in $OutputDir"
} finally {
    if (Test-Path $TempLuaPath) {
        Remove-Item -Path $TempLuaPath -Force -ErrorAction SilentlyContinue
        Write-Host "CLEANUP_TMP_LUA: Removed $TempLuaPath"
    }
}
