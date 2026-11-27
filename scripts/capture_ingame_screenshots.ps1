param(
    [string]$Vehicle = "etk800",
    [string]$Preset = "interceptor ev",
    [string]$Level = "smallgrid",
    [string[]]$Shots = @("all"),
    [string]$OutputDir = "",
    [int]$MaxBytes = 2097152,
    [switch]$ListPresets,
    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
$BeamNGExe = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\Bin64\BeamNG.drive.x64.exe"
$BeamNGWorkDir = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive"
$BeamNGUserDir = Join-Path $env:LOCALAPPDATA "BeamNG\BeamNG.drive\current"
$ScreenshotsDir = Join-Path $BeamNGUserDir "screenshots"
$TempLuaPath = Join-Path $BeamNGUserDir "lua\ge\extensions\util\evAeroShoot.lua"
$LogPath = Join-Path $BeamNGUserDir "beamng.log"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

# Shot catalog covering rear wing (4 states), front aero (2 states), and rear diffuser (2 states)
$ShotCatalog = [ordered]@{
    "rear_wing_closed" = [PSCustomObject]@{
        Key       = "rear_wing_closed"
        FileName  = "01_rear_wing_closed.png"
        Label     = "Arka Kanat Kapali (Stow)"
        Subsystem = "rear_wing"
        Mode      = "stow"
        RelOffset = "vec3(-2.6, -4.3, 0.78)"
        LookRel   = "vec3(0.0, -0.5, 0.12)"
        Fov       = 34
    }
    "rear_wing_half_open" = [PSCustomObject]@{
        Key       = "rear_wing_half_open"
        FileName  = "02_rear_wing_half_open.png"
        Label     = "Arka Kanat Yari Acik (Cruise S1)"
        Subsystem = "rear_wing"
        Mode      = "stage1"
        RelOffset = "vec3(-2.65, -4.3, 0.80)"
        LookRel   = "vec3(0.0, -0.5, 0.15)"
        Fov       = 34
    }
    "rear_wing_full_open" = [PSCustomObject]@{
        Key       = "rear_wing_full_open"
        FileName  = "03_rear_wing_full_open.png"
        Label     = "Arka Kanat Full Acik (Race S3)"
        Subsystem = "rear_wing"
        Mode      = "race"
        RelOffset = "vec3(-2.7, -4.3, 0.80)"
        LookRel   = "vec3(0.0, -0.5, 0.16)"
        Fov       = 34
    }
    "rear_wing_airbrake" = [PSCustomObject]@{
        Key       = "rear_wing_airbrake"
        FileName  = "04_rear_wing_airbrake.png"
        Label     = "Arka Kanat Air Brake (46 deg)"
        Subsystem = "rear_wing"
        Mode      = "airbrake"
        RelOffset = "vec3(-2.5, -4.1, 0.92)"
        LookRel   = "vec3(0.0, -0.85, 0.28)"
        Fov       = 34
    }
    "front_closed" = [PSCustomObject]@{
        Key       = "front_closed"
        FileName  = "05_front_closed.png"
        Label     = "On Kisim Kapali (Stow)"
        Subsystem = "front"
        Mode      = "stow"
        RelOffset = "vec3(-2.6, 4.3, 0.55)"
        LookRel   = "vec3(0.0, 0.45, -0.05)"
        Fov       = 34
    }
    "front_open" = [PSCustomObject]@{
        Key       = "front_open"
        FileName  = "06_front_open.png"
        Label     = "On Kisim Acik (Race S3)"
        Subsystem = "front"
        Mode      = "race"
        RelOffset = "vec3(-2.6, 4.3, 0.55)"
        LookRel   = "vec3(0.0, 0.45, -0.05)"
        Fov       = 34
    }
    "diffuser_closed" = [PSCustomObject]@{
        Key       = "diffuser_closed"
        FileName  = "07_diffuser_closed.png"
        Label     = "Difizor Kapali (Stow)"
        Subsystem = "diffuser"
        Mode      = "stow"
        RelOffset = "vec3(-1.35, -3.55, 0.05)"
        LookRel   = "vec3(0.0, -1.9, -0.35)"
        Fov       = 34
    }
    "diffuser_open" = [PSCustomObject]@{
        Key       = "diffuser_open"
        FileName  = "08_diffuser_open.png"
        Label     = "Difizor Acik (Airbrake 24 deg)"
        Subsystem = "diffuser"
        Mode      = "airbrake"
        RelOffset = "vec3(-1.35, -3.55, 0.05)"
        LookRel   = "vec3(0.0, -1.9, -0.35)"
        Fov       = 34
    }
    "track_hero_front" = [PSCustomObject]@{
        Key       = "track_hero_front"
        FileName  = "09_track_hero_front.png"
        Label     = "Track Hero Front"
        Subsystem = "front"
        Mode      = "race"
        RelOffset = "vec3(-3.0, 4.4, 0.78)"
        LookRel   = "vec3(0.0, 0.15, 0.05)"
        Fov       = 34
    }
    "track_hero_rear" = [PSCustomObject]@{
        Key       = "track_hero_rear"
        FileName  = "10_track_hero_rear.png"
        Label     = "Track Hero Rear"
        Subsystem = "rear_wing"
        Mode      = "race"
        RelOffset = "vec3(-3.1, -4.6, 0.95)"
        LookRel   = "vec3(0.0, -0.35, 0.18)"
        Fov       = 34
    }
    "track_cockpit" = [PSCustomObject]@{
        Key       = "track_cockpit"
        FileName  = "11_track_cockpit.png"
        Label     = "Track Digital Cockpit"
        Subsystem = "rear_wing"
        Mode      = "race"
        RelOffset = "vec3(-0.34, 0.08, 0.36)"
        LookRel   = "vec3(-0.34, 1.35, 0.16)"
        Fov       = 44
    }
}

$DefaultShotKeys = @(
    "rear_wing_closed",
    "rear_wing_half_open",
    "rear_wing_full_open",
    "rear_wing_airbrake",
    "front_closed",
    "front_open",
    "diffuser_closed",
    "diffuser_open"
)

function Strip-PcExtension {
    param([string]$Value)
    if ($Value -match '\.pc$') {
        return $Value.Substring(0, $Value.Length - 3)
    }
    return $Value
}

function Normalize-Key {
    param([string]$Value)
    $v = (Strip-PcExtension -Value $Value).Trim().ToLowerInvariant()
    return ($v -replace '[^a-z0-9]+', '_') -replace '^_+|_+$', ''
}

function Resolve-RequestedShots {
    param([string[]]$ShotArgs)
    $tokens = @()
    foreach ($item in $ShotArgs) {
        foreach ($part in ($item -split ',')) {
            $t = $part.Trim().ToLowerInvariant()
            if ($t) { $tokens += $t }
        }
    }
    if ($tokens.Count -eq 0 -or ($tokens -contains "all")) {
        return @($DefaultShotKeys | ForEach-Object { $ShotCatalog[$_] })
    }
    $resolved = @()
    $seen = @{}
    foreach ($t in $tokens) {
        if (-not $ShotCatalog.Contains($t)) {
            $validKeys = ($ShotCatalog.Keys -join ", ")
            throw "UNKNOWN_SHOT: '$t'. Valid values: all, $validKeys"
        }
        if (-not $seen.ContainsKey($t)) {
            $seen[$t] = $true
            $resolved += $ShotCatalog[$t]
        }
    }
    return $resolved
}

function Get-DiscoveredPresets {
    param([string]$TargetVehicle)

    $searchRoots = @(
        [PSCustomObject]@{ Source = "user";         InGame = $true;  Dir = (Join-Path $BeamNGUserDir "vehicles\$TargetVehicle") },
        [PSCustomObject]@{ Source = "unpacked_mod"; InGame = $true;  Dir = (Join-Path $BeamNGUserDir "mods\unpacked\etk800_ev\vehicles\$TargetVehicle") },
        [PSCustomObject]@{ Source = "project_src";  InGame = $false; Dir = (Join-Path $ProjectRoot "src\vehicles\$TargetVehicle") }
    )

    $byFile = [ordered]@{}
    foreach ($root in $searchRoots) {
        if (!(Test-Path $root.Dir)) { continue }
        $pcFiles = Get-ChildItem -Path $root.Dir -Filter "*.pc" -File -ErrorAction SilentlyContinue | Sort-Object Name
        foreach ($f in $pcFiles) {
            $key = $f.Name.ToLowerInvariant()
            if ($byFile.Contains($key)) {
                continue
            }

            $displayName = $f.BaseName
            $hasRearWing = $false
            $hasFrontAero = $false
            $hasDiffuser = $false
            $parseOk = $true

            try {
                $raw = Get-Content -Path $f.FullName -Raw -Encoding UTF8
                $obj = $raw | ConvertFrom-Json
                if ($obj.Configuration) {
                    $displayName = [string]$obj.Configuration
                }
                if ($obj.parts) {
                    $p = $obj.parts
                    $hasRearWing = (($p.etk800_trunk -eq "etk800_ev_trunk_active_aero") -and ($p.etk800_ev_active_wing_R -eq "etk800_ev_wing_R_active")) -or ($p.etk800_spoiler_sedan -eq "etk800_ev_wing_R_track_cup")
                    $hasFrontAero = ($p.etk800_lip_F -eq "etk800_ev_active_aero_F") -or ($p.etk800_lip_F -eq "etk800_ev_splitter_F_track")
                    $hasDiffuser = ($p.etk800_ev_diffuser_R_wide -eq "etk800_ev_diffuser_R_wide_active") -or ($p.etk800_diffuser_R -eq "etk800_ev_diffuser_R_active") -or ($p.etk800_ev_diffuser_R_wide -eq "etk800_ev_diffuser_R_wide_track") -or ($p.etk800_diffuser_R -eq "etk800_ev_diffuser_R_track")
                }
            } catch {
                $parseOk = $false
            }

            $byFile[$key] = [PSCustomObject]@{
                FileName          = $f.Name
                BaseName          = $f.BaseName
                DisplayName       = $displayName
                FullPath          = $f.FullName
                BeamNGConfig      = "vehicles/$TargetVehicle/$($f.Name)"
                Source            = $root.Source
                AvailableInGame   = $root.InGame
                ParseOk           = $parseOk
                HasRearWing       = $hasRearWing
                HasFrontAero      = $hasFrontAero
                HasDiffuser       = $hasDiffuser
                IsFullyCompatible = ($hasRearWing -and $hasFrontAero -and $hasDiffuser)
            }
        }
    }

    return @($byFile.Values)
}

function Get-MissingSubsystems {
    param(
        [object]$PresetObj,
        [string[]]$RequiredSubsystems
    )
    $missing = @()
    foreach ($sub in $RequiredSubsystems) {
        switch ($sub) {
            "rear_wing" {
                if (-not $PresetObj.HasRearWing) {
                    $missing += "rear_wing (requires etk800_trunk=etk800_ev_trunk_active_aero & etk800_ev_active_wing_R=etk800_ev_wing_R_active)"
                }
            }
            "front" {
                if (-not $PresetObj.HasFrontAero) {
                    $missing += "front (requires etk800_lip_F=etk800_ev_active_aero_F)"
                }
            }
            "diffuser" {
                if (-not $PresetObj.HasDiffuser) {
                    $missing += "diffuser (requires etk800_ev_diffuser_R_wide=etk800_ev_diffuser_R_wide_active or etk800_diffuser_R=etk800_ev_diffuser_R_active)"
                }
            }
        }
    }
    return $missing
}

function Find-PresetMatch {
    param(
        [object[]]$Discovered,
        [string]$Query
    )
    $qTrim = $Query.Trim()
    $qBase = (Strip-PcExtension -Value $qTrim).Trim()
    $qNorm = Normalize-Key -Value $qTrim

    foreach ($p in $Discovered) {
        if ($p.FileName.Equals($qTrim, [System.StringComparison]::OrdinalIgnoreCase) -or
            $p.BaseName.Equals($qBase, [System.StringComparison]::OrdinalIgnoreCase) -or
            $p.DisplayName.Equals($qBase, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $p
        }
    }
    foreach ($p in $Discovered) {
        if ((Normalize-Key -Value $p.BaseName) -eq $qNorm -or
            (Normalize-Key -Value $p.DisplayName) -eq $qNorm) {
            return $p
        }
    }
    return $null
}

function Find-CompatibleCounterpart {
    param(
        [object[]]$Discovered,
        [string]$Query,
        [object]$OriginalMatch,
        [string[]]$RequiredSubsystems
    )
    $seedNames = @((Strip-PcExtension -Value $Query).Trim())
    if ($OriginalMatch) {
        $seedNames += $OriginalMatch.BaseName
        $seedNames += $OriginalMatch.DisplayName
    }

    $candidates = @()
    foreach ($seed in $seedNames) {
        if (-not $seed) { continue }
        $candidates += "$seed ev"
        $candidates += "${seed}_ev"
        $candidates += "$seed-ev"
        $candidates += "ev $seed"
        $candidates += "ev_$seed"
    }

    foreach ($cand in $candidates) {
        $match = Find-PresetMatch -Discovered $Discovered -Query $cand
        if ($match -and $match.AvailableInGame) {
            $missing = Get-MissingSubsystems -PresetObj $match -RequiredSubsystems $RequiredSubsystems
            if ($missing.Count -eq 0) {
                return $match
            }
        }
    }
    return $null
}

function Resize-PngForRemote {
    param(
        [string]$FilePath,
        [int]$LimitBytes
    )
    $item = Get-Item $FilePath
    if ($item.Length -lt $LimitBytes) {
        Write-Output ("[OK_SIZE] {0}: {1} bytes (< {2})" -f $item.Name, $item.Length, $LimitBytes)
        return
    }

    $oldSize = $item.Length
    $origBytes = [System.IO.File]::ReadAllBytes($FilePath)
    $scale = 0.75
    $tmpPath = "$FilePath.tmp.png"
    $finalW = 0
    $finalH = 0
    $newSize = $oldSize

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
                        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                        $g.DrawImage($img, 0, 0, $newW, $newH)
                    } finally {
                        $g.Dispose()
                    }
                    $bmp.Save($tmpPath, [System.Drawing.Imaging.ImageFormat]::Png)
                } finally {
                    $bmp.Dispose()
                }
                $finalW = $newW
                $finalH = $newH
            } finally {
                $img.Dispose()
                $ms.Dispose()
            }

            $newSize = (Get-Item $tmpPath).Length
            if ($newSize -lt $LimitBytes) {
                break
            }
            $scale = [math]::Round($scale * 0.90, 3)
        }

        Move-Item -Path $tmpPath -Destination $FilePath -Force
    } finally {
        if (Test-Path $tmpPath) {
            Remove-Item -Path $tmpPath -Force -ErrorAction SilentlyContinue
        }
    }

    $verifiedSize = (Get-Item $FilePath).Length
    if ($verifiedSize -ge $LimitBytes) {
        throw "RESIZE_FAILED: $FilePath remained $verifiedSize bytes (>= $LimitBytes)."
    }
    Write-Output ("[RESIZED] {0}: {1} -> {2} bytes ({3}x{4}, scale={5})" -f $item.Name, $oldSize, $verifiedSize, $finalW, $finalH, $scale)
}

function Write-ShootExtensionLua {
    param(
        [string]$LuaOutPath,
        [string]$TargetVehicle,
        [string]$BeamNGConfig,
        [object[]]$SelectedShots
    )

    $parentDir = Split-Path -Path $LuaOutPath -Parent
    if (!(Test-Path $parentDir)) {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
    }

    $modeOrder = @("stow", "stage1", "race", "airbrake")
    $escVeh = $TargetVehicle.Replace('\', '\\').Replace('"', '\"')
    $escCfg = $BeamNGConfig.Replace('\', '\\').Replace('"', '\"')

    $shotBlocks = New-Object System.Collections.Generic.List[string]
    foreach ($mode in $modeOrder) {
        $modeShots = @($SelectedShots | Where-Object { $_.Mode -eq $mode })
        if ($modeShots.Count -eq 0) { continue }

        $shotBlocks.Add("    veh:queueLuaCommand('local c = controller.getController(""etk800EvActiveAero""); if c and c.setAeroMode then c.setAeroMode(""$mode"") end')")
        $sleepSec = if ($mode -eq "stow") { "2.2" } else { "3.0" }
        $shotBlocks.Add("    job.sleep($sleepSec)")
        foreach ($s in $modeShots) {
            $shotBlocks.Add("    captureShot(""screenshots/$($s.FileName)"", $($s.RelOffset), $($s.LookRel), $($s.Fov))")
        }
        $shotBlocks.Add("")
    }

    $shotsText = ($shotBlocks -join "`n")

    $luaContent = @"
-- Temporary automated in-game screenshot utility (generated by capture_ingame_screenshots.ps1)
local M = {}

M.dependencies = { "render_renderViews", "core_vehicles", "core_jobsystem" }

local started = false
local startClock = os.clock()

local function startShoot()
  if started then return end
  started = true

  core_jobsystem.create(function(job)
    job.sleep(1.5)

    if core_environment and core_environment.setTimeOfDay then
      pcall(core_environment.setTimeOfDay, { time = 0.0, play = false })
    end

    core_vehicles.replaceVehicle("$escVeh", { config = "$escCfg" })
    job.sleep(4.0)

    local veh = getPlayerVehicle(0)
    if not veh then
      log("E", "evAeroShoot", "getPlayerVehicle(0) returned nil")
      shutdown(1)
      return
    end

    veh:queueLuaCommand('electrics.setLightsState(1)')
    veh:queueLuaCommand('local ev = electrics.values or {}; local ok, st = pcall(function() return obj:calcBeamStats() end); local wt = (ok and st and st.total_weight) and string.format("%.1f", st.total_weight) or "na"; log("I", "evAeroShoot", string.format("EV_AERO_TELEMETRY trackOnly=%s powerLimitKw=%s driveMode=%s airTrack=%s airPreset=%s airPlatform=%s aeroTrack=%s flapDeg=%s totalWeightKg=%s", tostring(ev.evTrackOnly), tostring(ev.evPowerLimitKw), tostring(ev.evDriveMode), tostring(ev.evAirTrackMode), tostring(ev.evAirPreset), tostring(ev.evAirPlatform), tostring(ev.evAeroTrackMode), tostring(ev.evAeroRearPitchDeg), wt))')
    job.sleep(0.4)

    local function captureShot(filename, relOffset, lookRelOffset, fov)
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
      render_renderViews.takeScreenshot({
        renderViewName = "evAeroShot",
        screenshotDelay = 1.2,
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
        okCap = success == true
        done = true
      end)

      local waitStart = os.clock()
      while not done and (os.clock() - waitStart) < 10.0 do
        job.sleep(0.1)
      end
      log("I", "evAeroShoot", "Shot " .. tostring(filename) .. " done=" .. tostring(done) .. " ok=" .. tostring(okCap))
    end

$shotsText
    log("I", "evAeroShoot", "EV_AERO_SHOOT_DONE")
    job.sleep(0.3)
    shutdown(0)
  end)
end

local function onWorldReadyState(state)
  if state == 2 then
    startShoot()
  end
end

local function onUpdate(dtReal, dtSim, dtRaw)
  if (os.clock() - startClock) > 130.0 then
    log("W", "evAeroShoot", "Watchdog timeout reached, shutting down")
    shutdown(0)
    return
  end
  if worldReadyState == 2 and not started then
    startShoot()
  end
end

M.onWorldReadyState = onWorldReadyState
M.onUpdate = onUpdate

return M
"@

    [System.IO.File]::WriteAllText($LuaOutPath, $luaContent, $Utf8NoBom)
}

# --- Main Flow ---

$discoveredPresets = Get-DiscoveredPresets -TargetVehicle $Vehicle

if ($ListPresets) {
    Write-Output "=== Discovered Presets for Vehicle '$Vehicle' ==="
    if ($discoveredPresets.Count -eq 0) {
        Write-Output "(none)"
        exit 0
    }
    $discoveredPresets |
        Select-Object FileName, DisplayName, Source, AvailableInGame, HasRearWing, HasFrontAero, HasDiffuser, IsFullyCompatible |
        Format-Table -AutoSize
    exit 0
}

$selectedShots = Resolve-RequestedShots -ShotArgs $Shots
$requiredSubsystems = @($selectedShots | ForEach-Object { $_.Subsystem } | Select-Object -Unique)

$matchedPreset = Find-PresetMatch -Discovered $discoveredPresets -Query $Preset
$resolvedPreset = $null

if ($matchedPreset -and $matchedPreset.AvailableInGame) {
    $missing = Get-MissingSubsystems -PresetObj $matchedPreset -RequiredSubsystems $requiredSubsystems
    if ($missing.Count -eq 0) {
        $resolvedPreset = $matchedPreset
    } else {
        $counterpart = Find-CompatibleCounterpart -Discovered $discoveredPresets -Query $Preset -OriginalMatch $matchedPreset -RequiredSubsystems $requiredSubsystems
        if ($counterpart) {
            Write-Output ("AUTO_RESOLVED_COMPATIBLE_PRESET: Requested '{0}' -> Using compatible version '{1}' ({2})" -f $matchedPreset.FileName, $counterpart.FileName, $counterpart.BeamNGConfig)
            $resolvedPreset = $counterpart
        } else {
            Write-Output ("PRESET_INCOMPATIBLE: '{0}' ({1}) is missing required active aero parts: {2}" -f $matchedPreset.FileName, $matchedPreset.BeamNGConfig, ($missing -join "; "))
        }
    }
} elseif ($matchedPreset -and (-not $matchedPreset.AvailableInGame)) {
    Write-Output ("PRESET_NOT_INSTALLED: '{0}' only exists in '{1}' and is not installed to BeamNG user/mod folders yet." -f $matchedPreset.FileName, $matchedPreset.Source)
} else {
    $counterpart = Find-CompatibleCounterpart -Discovered $discoveredPresets -Query $Preset -OriginalMatch $null -RequiredSubsystems $requiredSubsystems
    if ($counterpart) {
        Write-Output ("AUTO_RESOLVED_COMPATIBLE_PRESET: Requested '{0}' -> Using compatible version '{1}' ({2})" -f $Preset, $counterpart.FileName, $counterpart.BeamNGConfig)
        $resolvedPreset = $counterpart
    } else {
        Write-Output ("PRESET_NOT_FOUND: No preset matching '{0}' found for vehicle '{1}'." -f $Preset, $Vehicle)
    }
}

if (-not $resolvedPreset) {
    $compatibleList = @($discoveredPresets | Where-Object {
        $_.AvailableInGame -and ((Get-MissingSubsystems -PresetObj $_ -RequiredSubsystems $requiredSubsystems).Count -eq 0)
    })
    $compatNames = if ($compatibleList.Count -gt 0) { ($compatibleList | ForEach-Object { $_.FileName }) -join ", " } else { "(none)" }
    Write-Output ("COMPATIBLE_PRESETS: {0}" -f $compatNames)
    Write-Output ("ACTION_REQUIRED: Ask the user whether to create a compatible active-aero version of '{0}', select one of the compatible presets ({1}), or do something else." -f $Preset, $compatNames)
    exit 3
}

Write-Output ("PRESET_OK: {0} ({1}) | Level={2} | Shots={3} | MaxBytes={4}" -f $resolvedPreset.FileName, $resolvedPreset.BeamNGConfig, $Level, (($selectedShots | ForEach-Object { $_.Key }) -join ","), $MaxBytes)

if ($CheckOnly) {
    exit 0
}

$runningBeam = Get-Process -Name "BeamNG.drive*" -ErrorAction SilentlyContinue
if ($runningBeam) {
    throw "ABORTED: BeamNG.drive is already running (PID: $($runningBeam.Id -join ',')). Close it before capturing automated screenshots."
}

if (!(Test-Path $BeamNGExe)) {
    throw "BEAMNG_NOT_FOUND: $BeamNGExe"
}

if (!(Test-Path $ScreenshotsDir)) {
    New-Item -ItemType Directory -Path $ScreenshotsDir -Force | Out-Null
}

foreach ($s in $selectedShots) {
    $oldShot = Join-Path $ScreenshotsDir $s.FileName
    if (Test-Path $oldShot) {
        Remove-Item -Path $oldShot -Force -ErrorAction SilentlyContinue
    }
}

try {
    Write-ShootExtensionLua -LuaOutPath $TempLuaPath -TargetVehicle $Vehicle -BeamNGConfig $resolvedPreset.BeamNGConfig -SelectedShots $selectedShots
    Write-Output ("LAUNCHING_BEAMNG: -level {0} -onLevelLoad_ext util/evAeroShoot" -f $Level)
    $proc = Start-Process -FilePath $BeamNGExe -ArgumentList "-level", $Level, "-onLevelLoad_ext", "util/evAeroShoot" -WorkingDirectory $BeamNGWorkDir -PassThru -Wait
    Write-Output ("BEAMNG_EXIT_CODE: {0}" -f $proc.ExitCode)
    if ($proc.ExitCode -ne 0) {
        throw "BEAMNG_FAILED: BeamNG.drive exited with code $($proc.ExitCode)."
    }
} finally {
    if (Test-Path $TempLuaPath) {
        Remove-Item -Path $TempLuaPath -Force -ErrorAction SilentlyContinue
        Write-Output "CLEANUP_TMP_LUA: Removed $TempLuaPath"
    }
}

Add-Type -AssemblyName System.Drawing

$missingFiles = @()
$finalFiles = @()
foreach ($s in $selectedShots) {
    $shotPath = Join-Path $ScreenshotsDir $s.FileName
    if (!(Test-Path $shotPath)) {
        $missingFiles += $s.FileName
        continue
    }
    Resize-PngForRemote -FilePath $shotPath -LimitBytes $MaxBytes
    $finalFiles += $shotPath
}

if ($missingFiles.Count -gt 0) {
    if (Test-Path $LogPath) {
        Write-Output "--- Relevant beamng.log lines ---"
        Select-String -Path $LogPath -Pattern "evAeroShoot|etk800EvActiveAero|\|E\|" | Select-Object -Last 20 | ForEach-Object { $_.Line }
    }
    throw ("MISSING_SCREENSHOTS: " + ($missingFiles -join ", "))
}

if ($OutputDir) {
    if (!(Test-Path $OutputDir)) {
        New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
    }
    foreach ($srcFile in $finalFiles) {
        $destFile = Join-Path $OutputDir ([System.IO.Path]::GetFileName($srcFile))
        Copy-Item -Path $srcFile -Destination $destFile -Force
    }
    Write-Output ("COPIED_TO_OUTPUT_DIR: {0} ({1} files)" -f $OutputDir, $finalFiles.Count)
}

Write-Output ("CAPTURE_COMPLETE: {0} screenshots ready under {1} (all < {2} bytes)" -f $finalFiles.Count, $ScreenshotsDir, $MaxBytes)
