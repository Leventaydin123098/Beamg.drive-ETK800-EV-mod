param(
    [string]$Vehicle = "etk800",
    [string[]]$Configs = @("all_ev"),
    [string]$Level = "showroom_v2_lighting_simple",
    [string]$FramingMode = "procedural",
    [int]$Width = 800,
    [int]$Height = 448,
    [int]$SuperSampling = 3,
    [switch]$LowBeams,
    [bool]$SyncOfficialToSrc = $true,
    [switch]$InstallMod,
    [string]$OutputDir = "",
    [int]$MaxBytes = 2097152,
    [switch]$ListConfigs,
    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
$ValidatorScript = Join-Path $ProjectRoot "scripts\validate_mod.mjs"
$InstallerScript = Join-Path $ProjectRoot "scripts\install_mod.ps1"
$BeamNGExe = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive\Bin64\BeamNG.drive.x64.exe"
$BeamNGWorkDir = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive"
$BeamNGUserDir = Join-Path $env:LOCALAPPDATA "BeamNG\BeamNG.drive\current"
$UserVehDir = Join-Path $BeamNGUserDir "vehicles\$Vehicle"
$ModVehDir = Join-Path $BeamNGUserDir "mods\unpacked\etk800_ev\vehicles\$Vehicle"
$SrcVehDir = Join-Path $ProjectRoot "src\vehicles\$Vehicle"
$TempLuaPath = Join-Path $BeamNGUserDir "lua\ge\extensions\util\evConfigThumbShoot.lua"
$LogPath = Join-Path $BeamNGUserDir "beamng.log"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$ValidFramingModes = @("procedural", "legacy", "isometric")
if ($ValidFramingModes -notcontains $FramingMode) {
    throw "INVALID_FRAMING_MODE: '$FramingMode'. Valid values: $($ValidFramingModes -join ', ')"
}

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

function Find-ExistingThumbnail {
    param(
        [string]$BaseName,
        [string]$TargetVehicle
    )
    $places = @(
        [PSCustomObject]@{ Source = "user";         Dir = (Join-Path $BeamNGUserDir "vehicles\$TargetVehicle") },
        [PSCustomObject]@{ Source = "unpacked_mod"; Dir = (Join-Path $BeamNGUserDir "mods\unpacked\etk800_ev\vehicles\$TargetVehicle") },
        [PSCustomObject]@{ Source = "project_src";  Dir = (Join-Path $ProjectRoot "src\vehicles\$TargetVehicle") }
    )
    foreach ($pl in $places) {
        foreach ($ext in @(".jpg", ".png")) {
            $cand = Join-Path $pl.Dir ($BaseName + $ext)
            if (Test-Path $cand) {
                $fi = Get-Item $cand
                return [PSCustomObject]@{
                    Exists = $true
                    Source = $pl.Source
                    Path   = $cand
                    Bytes  = $fi.Length
                }
            }
        }
    }
    return [PSCustomObject]@{
        Exists = $false
        Source = "none"
        Path   = ""
        Bytes  = 0
    }
}

function Get-DiscoveredConfigs {
    param([string]$TargetVehicle)

    $searchRoots = @(
        [PSCustomObject]@{ Source = "user_personal"; InGame = $true;  Dir = $UserVehDir },
        [PSCustomObject]@{ Source = "official_mod";  InGame = $true;  Dir = $ModVehDir },
        [PSCustomObject]@{ Source = "project_src";   InGame = $false; Dir = $SrcVehDir }
    )

    $officialFileSet = @{}
    if (Test-Path $SrcVehDir) {
        Get-ChildItem -Path $SrcVehDir -Filter "*.pc" -File -ErrorAction SilentlyContinue | ForEach-Object {
            $officialFileSet[$_.Name.ToLowerInvariant()] = $true
        }
    }

    $inGameFileSet = @{}
    foreach ($dir in @($UserVehDir, $ModVehDir)) {
        if (Test-Path $dir) {
            Get-ChildItem -Path $dir -Filter "*.pc" -File -ErrorAction SilentlyContinue | ForEach-Object {
                $inGameFileSet[$_.Name.ToLowerInvariant()] = $true
            }
        }
    }

    $byFile = [ordered]@{}
    foreach ($root in $searchRoots) {
        if (!(Test-Path $root.Dir)) { continue }
        $pcFiles = Get-ChildItem -Path $root.Dir -Filter "*.pc" -File -ErrorAction SilentlyContinue | Sort-Object Name
        foreach ($f in $pcFiles) {
            $key = $f.Name.ToLowerInvariant()
            if ($byFile.Contains($key)) {
                continue
            }

            $isOfficial = $officialFileSet.ContainsKey($key)
            $availableInGame = $inGameFileSet.ContainsKey($key)
            $displayName = $f.BaseName
            $hasEvParts = $false
            $parseOk = $true

            $infoCandidates = @(
                (Join-Path $f.DirectoryName ("info_" + $f.BaseName + ".json")),
                (Join-Path $SrcVehDir ("info_" + $f.BaseName + ".json"))
            )
            foreach ($ic in $infoCandidates) {
                if (Test-Path $ic) {
                    try {
                        $infoObj = (Get-Content -Path $ic -Raw -Encoding UTF8) | ConvertFrom-Json
                        if ($infoObj.Configuration) {
                            $displayName = [string]$infoObj.Configuration
                            break
                        }
                    } catch {}
                }
            }

            try {
                $raw = Get-Content -Path $f.FullName -Raw -Encoding UTF8
                $obj = $raw | ConvertFrom-Json
                if ($obj.Configuration) {
                    $displayName = [string]$obj.Configuration
                }
                if ($obj.parts) {
                    foreach ($prop in $obj.parts.PSObject.Properties) {
                        $val = [string]$prop.Value
                        $slot = [string]$prop.Name
                        if ($val -match '^etk800_ev_|_ev_' -or $slot -match '^etk800_ev_') {
                            $hasEvParts = $true
                            break
                        }
                    }
                }
            } catch {
                $parseOk = $false
            }

            $isEv = $isOfficial -or $hasEvParts -or ($f.BaseName -match '(^|[\s_-])ev($|[\s_-])')
            $thumbInfo = Find-ExistingThumbnail -BaseName $f.BaseName -TargetVehicle $TargetVehicle
            $sourceLabel = if ($isOfficial) {
                if ($availableInGame) { "official_mod" } else { "official_src_only" }
            } else {
                "user_personal"
            }

            $byFile[$key] = [PSCustomObject]@{
                ConfigKey       = $f.BaseName
                FileName        = $f.Name
                DisplayName     = $displayName
                FullPath        = $f.FullName
                BeamNGConfig    = "vehicles/$TargetVehicle/$($f.Name)"
                Source          = $sourceLabel
                IsOfficialMod   = $isOfficial
                IsEvConfig      = $isEv
                AvailableInGame = $availableInGame
                ParseOk         = $parseOk
                HasThumbnail    = $thumbInfo.Exists
                ThumbnailSource = $thumbInfo.Source
                ThumbnailBytes  = $thumbInfo.Bytes
            }
        }
    }

    return @($byFile.Values)
}

function Find-ConfigMatch {
    param(
        [object[]]$Discovered,
        [string]$Query
    )
    $qTrim = $Query.Trim()
    $qBase = (Strip-PcExtension -Value $qTrim).Trim()
    $qNorm = Normalize-Key -Value $qTrim

    foreach ($c in $Discovered) {
        if ($c.FileName.Equals($qTrim, [System.StringComparison]::OrdinalIgnoreCase) -or
            $c.ConfigKey.Equals($qBase, [System.StringComparison]::OrdinalIgnoreCase) -or
            $c.DisplayName.Equals($qBase, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $c
        }
    }
    foreach ($c in $Discovered) {
        if ((Normalize-Key -Value $c.ConfigKey) -eq $qNorm -or
            (Normalize-Key -Value $c.DisplayName) -eq $qNorm) {
            return $c
        }
    }
    return $null
}

function Resolve-TargetConfigs {
    param(
        [object[]]$Discovered,
        [string[]]$ConfigArgs
    )

    $tokens = @()
    foreach ($item in $ConfigArgs) {
        foreach ($part in ($item -split ',')) {
            $t = $part.Trim()
            if ($t) { $tokens += $t }
        }
    }
    if ($tokens.Count -eq 0) {
        $tokens = @("all_ev")
    }

    $resolved = @()
    $seen = @{}

    foreach ($tok in $tokens) {
        $lower = $tok.ToLowerInvariant()
        if ($lower -eq "all_ev") {
            foreach ($c in $Discovered) {
                if ($c.IsEvConfig -and $c.AvailableInGame -and (-not $seen.ContainsKey($c.ConfigKey.ToLowerInvariant()))) {
                    $seen[$c.ConfigKey.ToLowerInvariant()] = $true
                    $resolved += $c
                }
            }
        } elseif ($lower -eq "official") {
            foreach ($c in $Discovered) {
                if ($c.IsOfficialMod -and $c.AvailableInGame -and (-not $seen.ContainsKey($c.ConfigKey.ToLowerInvariant()))) {
                    $seen[$c.ConfigKey.ToLowerInvariant()] = $true
                    $resolved += $c
                }
            }
        } elseif ($lower -eq "all") {
            foreach ($c in $Discovered) {
                if ($c.AvailableInGame -and (-not $seen.ContainsKey($c.ConfigKey.ToLowerInvariant()))) {
                    $seen[$c.ConfigKey.ToLowerInvariant()] = $true
                    $resolved += $c
                }
            }
        } else {
            $match = Find-ConfigMatch -Discovered $Discovered -Query $tok
            if (-not $match) {
                $avail = ($Discovered | ForEach-Object { $_.ConfigKey }) -join ", "
                throw "CONFIG_NOT_FOUND: '$tok' not found for vehicle '$Vehicle'. Available: $avail"
            }
            if (-not $match.AvailableInGame) {
                throw "CONFIG_NOT_INSTALLED: '$($match.FileName)' only exists in project src and is not installed to BeamNG yet. Run install_mod.ps1 -Apply first."
            }
            $k = $match.ConfigKey.ToLowerInvariant()
            if (-not $seen.ContainsKey($k)) {
                $seen[$k] = $true
                $resolved += $match
            }
        }
    }

    if ($resolved.Count -eq 0) {
        throw "NO_CONFIGS_RESOLVED: No eligible installed configs matched selector ($($tokens -join ', ')) for vehicle '$Vehicle'."
    }
    return $resolved
}

function Ensure-JpgUnderLimit {
    param(
        [string]$FilePath,
        [int]$LimitBytes
    )
    $item = Get-Item $FilePath
    $origBytes = [System.IO.File]::ReadAllBytes($FilePath)
    $msCheck = New-Object System.IO.MemoryStream(, $origBytes)
    $imgCheck = [System.Drawing.Image]::FromStream($msCheck)
    $origW = $imgCheck.Width
    $origH = $imgCheck.Height
    $imgCheck.Dispose()
    $msCheck.Dispose()

    if ($item.Length -lt $LimitBytes) {
        Write-Output ("[OK_THUMB] {0}: {1}x{2}, {3} bytes (< {4})" -f $item.Name, $origW, $origH, $item.Length, $LimitBytes)
        return
    }

    $oldSize = $item.Length
    $scale = 0.75
    $tmpPath = "$FilePath.tmp.jpg"
    $finalW = $origW
    $finalH = $origH
    $jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" } | Select-Object -First 1
    $encParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, 90L)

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
                    $bmp.Save($tmpPath, $jpegCodec, $encParams)
                } finally {
                    $bmp.Dispose()
                }
                $finalW = $newW
                $finalH = $newH
            } finally {
                $img.Dispose()
                $ms.Dispose()
            }

            if ((Get-Item $tmpPath).Length -lt $LimitBytes) {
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
    Write-Output ("[RESIZED_THUMB] {0}: {1} -> {2} bytes ({3}x{4}, scale={5})" -f $item.Name, $oldSize, $verifiedSize, $finalW, $finalH, $scale)
}

function Write-ThumbExtensionLua {
    param(
        [string]$LuaOutPath,
        [string]$TargetVehicle,
        [object[]]$TargetConfigs,
        [string]$Framing,
        [int]$OutWidth,
        [int]$OutHeight,
        [int]$OutSuperSampling,
        [bool]$UseLowBeams
    )

    $parentDir = Split-Path -Path $LuaOutPath -Parent
    if (!(Test-Path $parentDir)) {
        New-Item -ItemType Directory -Path $parentDir -Force | Out-Null
    }

    $escVeh = $TargetVehicle.Replace('\', '\\').Replace('"', '\"')
    $escFraming = $Framing.Replace('\', '\\').Replace('"', '\"')
    $lowBeamsLua = if ($UseLowBeams) { "true" } else { "false" }

    $targetLines = New-Object System.Collections.Generic.List[string]
    foreach ($c in $TargetConfigs) {
        $escCfg = $c.ConfigKey.Replace('\', '\\').Replace('"', '\"')
        $targetLines.Add("  { model = ""$escVeh"", config = ""$escCfg"" },")
    }
    $targetsBlock = $targetLines -join "`n"
    $watchdogSec = [math]::Max(180, ($TargetConfigs.Count * 45))

    $luaContent = @"
-- Temporary automated config thumbnail generator using BeamNG's native util_screenshotCreator pipeline
local M = {}

M.dependencies = {
  "util_screenshotCreator",
  "util_screenshotCreator_settings",
  "util_screenshotCreator_job",
  "util_screenshotCreator_framingManager",
  "core_vehicles",
  "core_jobsystem"
}

local TARGET_VEHICLE = "$escVeh"
local FRAMING_MODE = "$escFraming"
local OUT_WIDTH = $OutWidth
local OUT_HEIGHT = $OutHeight
local OUT_SUPERSAMPLING = $OutSuperSampling
local USE_LOW_BEAMS = $lowBeamsLua
local WATCHDOG_SEC = $watchdogSec

local TARGETS = {
$targetsBlock
}

local started = false
local startClock = os.clock()

local function startThumbRun()
  if started then return end
  started = true

  core_jobsystem.create(function(job)
    local waitVehStart = os.clock()
    while not getPlayerVehicle(0) and (os.clock() - waitVehStart) < 15.0 do
      job.sleep(0.2)
    end
    -- Allow showroom_v2_lighting_simple flowgraph & studio scene to finish loading
    job.sleep(2.5)

    local modelData = core_vehicles.getModel(TARGET_VEHICLE)
    local availableConfigs = modelData and modelData.configs or {}
    for _, t in ipairs(TARGETS) do
      if not availableConfigs[t.config] then
        log("E", "evConfigThumbShoot", "Missing config in core_vehicles.getModel: " .. tostring(t.model) .. "/" .. tostring(t.config))
        shutdown(2)
        return
      end
    end

    util_screenshotCreator_settings.resetToDefaults()
    local ctrls = util_screenshotCreator_settings.getControls()
    ctrls.outputDestination[0] = 0 -- Vehicle thumbnails ("vehicles/")
    util_screenshotCreator_settings.setImageResolution(OUT_WIDTH, OUT_HEIGHT)
    ctrls.superSampling[0] = OUT_SUPERSAMPLING
    ctrls.lowBeamsEnabled[0] = USE_LOW_BEAMS
    ctrls.shippedConfigsOnly[0] = false
    ctrls.cameraOverlayEnabled[0] = false
    ctrls.includeMarginInScreenshot[0] = false
    ctrls.sample[0] = false
    ctrls.comparison[0] = false

    local modeOk, modeErr = util_screenshotCreator_framingManager.setSelectedModeId(FRAMING_MODE)
    if not modeOk then
      log("E", "evConfigThumbShoot", "Failed to set framing mode: " .. tostring(modeErr))
      shutdown(2)
      return
    end

    log("I", "evConfigThumbShoot", string.format("Starting thumbnail job for %d config(s) at %dx%d (SS=%d, framing=%s)", #TARGETS, OUT_WIDTH, OUT_HEIGHT, OUT_SUPERSAMPLING, FRAMING_MODE))

    local okStart = util_screenshotCreator_job.startWork({
      targets = TARGETS,
      shippedConfigsOnly = false,
      onlyMissingThumbnails = false,
      lowBeamsEnabled = USE_LOW_BEAMS,
      framingModeId = FRAMING_MODE,
      cameraOverridePolicy = "ignore",
      sample = false,
      comparison = false
    })

    if not okStart then
      log("E", "evConfigThumbShoot", "util_screenshotCreator_job.startWork returned false")
      shutdown(2)
      return
    end

    -- Wait via isRunning() because screenshotCreator_ui.onUpdate() consumes runDone every frame
    local waitJobStart = os.clock()
    while util_screenshotCreator_job.isRunning() and (os.clock() - waitJobStart) < WATCHDOG_SEC do
      job.sleep(0.25)
    end

    if util_screenshotCreator_job.isRunning() then
      log("E", "evConfigThumbShoot", "Thumbnail job timed out while still running")
      util_screenshotCreator_job.stop()
      job.sleep(0.5)
      shutdown(3)
      return
    end

    local review = util_screenshotCreator_job.getReviewData()
    local results = review and review.configs or {}
    local doneCount = 0
    for _, res in ipairs(results) do
      log("I", "evConfigThumbShoot", string.format("Item %s | status=%s | cam=%s | path=%s", tostring(res.vehName), tostring(res.status), tostring(res.camName), tostring(res.thumbnailPath)))
      if res.status == "done" then
        doneCount = doneCount + 1
      end
    end

    local allOk = (#results == #TARGETS) and (doneCount == #TARGETS)
    log("I", "evConfigThumbShoot", string.format("EV_CONFIG_THUMB_DONE ok=%s done=%d/%d", tostring(allOk), doneCount, #TARGETS))
    job.sleep(0.5)
    shutdown(allOk and 0 or 1)
  end)
end

local function onWorldReadyState(state)
  if state == 2 then
    startThumbRun()
  end
end

local function onUpdate(dtReal, dtSim, dtRaw)
  if (os.clock() - startClock) > (WATCHDOG_SEC + 30) then
    log("W", "evConfigThumbShoot", "Global watchdog timeout reached, shutting down")
    shutdown(4)
    return
  end
  if worldReadyState == 2 and not started then
    startThumbRun()
  end
end

M.onWorldReadyState = onWorldReadyState
M.onUpdate = onUpdate

return M
"@

    [System.IO.File]::WriteAllText($LuaOutPath, $luaContent, $Utf8NoBom)
}

# --- Main Flow ---

$discovered = Get-DiscoveredConfigs -TargetVehicle $Vehicle

if ($ListConfigs) {
    Write-Output "=== Discovered Configurations for Vehicle '$Vehicle' ==="
    if ($discovered.Count -eq 0) {
        Write-Output "(none)"
        exit 0
    }
    $discovered |
        Select-Object ConfigKey, DisplayName, Source, IsOfficialMod, IsEvConfig, AvailableInGame, HasThumbnail, ThumbnailSource |
        Format-Table -AutoSize
    exit 0
}

$targetConfigs = Resolve-TargetConfigs -Discovered $discovered -ConfigArgs $Configs
$officialTargets = @($targetConfigs | Where-Object { $_.IsOfficialMod })
$personalTargets = @($targetConfigs | Where-Object { -not $_.IsOfficialMod })

Write-Output ("TARGETS_OK: count={0} | Level={1} | Size={2}x{3} | SS={4} | Framing={5} | LowBeams={6}" -f $targetConfigs.Count, $Level, $Width, $Height, $SuperSampling, $FramingMode, ([bool]$LowBeams))
foreach ($tc in $targetConfigs) {
    Write-Output ("  - {0} ({1}) [{2}]" -f $tc.ConfigKey, $tc.DisplayName, $tc.Source)
}

if ($CheckOnly) {
    exit 0
}

$runningBeam = Get-Process -Name "BeamNG.drive*" -ErrorAction SilentlyContinue
if ($runningBeam) {
    throw "ABORTED: BeamNG.drive is already running (PID: $($runningBeam.Id -join ',')). Close it before capturing automated config thumbnails."
}

if (!(Test-Path $BeamNGExe)) {
    throw "BEAMNG_NOT_FOUND: $BeamNGExe"
}

if (!(Test-Path $UserVehDir)) {
    New-Item -ItemType Directory -Path $UserVehDir -Force | Out-Null
}

# Track pre-existing user-folder .jpg files for official mod configs so cleanup never touches unrelated files
$preExistingUserOfficialThumbs = @{}
foreach ($oc in $officialTargets) {
    $userJpg = Join-Path $UserVehDir ($oc.ConfigKey + ".jpg")
    if (Test-Path $userJpg) {
        $preExistingUserOfficialThumbs[$userJpg.ToLowerInvariant()] = $true
    }
}

$captureStartTime = Get-Date
try {
    Write-ThumbExtensionLua -LuaOutPath $TempLuaPath -TargetVehicle $Vehicle -TargetConfigs $targetConfigs -Framing $FramingMode -OutWidth $Width -OutHeight $Height -OutSuperSampling $SuperSampling -UseLowBeams ([bool]$LowBeams)
    Write-Output ("LAUNCHING_BEAMNG: -level {0} -onLevelLoad_ext util/evConfigThumbShoot" -f $Level)
    $proc = Start-Process -FilePath $BeamNGExe -ArgumentList "-level", $Level, "-onLevelLoad_ext", "util/evConfigThumbShoot" -WorkingDirectory $BeamNGWorkDir -PassThru -Wait
    Write-Output ("BEAMNG_EXIT_CODE: {0}" -f $proc.ExitCode)
    if ($proc.ExitCode -ne 0) {
        if (Test-Path $LogPath) {
            Write-Output "--- Relevant beamng.log lines ---"
            Select-String -Path $LogPath -Pattern "evConfigThumbShoot|screenshotCreator|\|E\|" | Select-Object -Last 25 | ForEach-Object { $_.Line }
        }
        throw "BEAMNG_FAILED: BeamNG.drive exited with code $($proc.ExitCode)."
    }
} finally {
    if (Test-Path $TempLuaPath) {
        Remove-Item -Path $TempLuaPath -Force -ErrorAction SilentlyContinue
        Write-Output "CLEANUP_TMP_LUA: Removed $TempLuaPath"
    }
}

Add-Type -AssemblyName System.Drawing

$capturedFiles = @()
$missingFiles = @()
foreach ($tc in $targetConfigs) {
    $jpgPath = Join-Path $UserVehDir ($tc.ConfigKey + ".jpg")
    if (!(Test-Path $jpgPath)) {
        $missingFiles += $jpgPath
        continue
    }
    $fi = Get-Item $jpgPath
    if ($fi.Length -le 0 -or $fi.LastWriteTime -lt $captureStartTime.AddSeconds(-2)) {
        $missingFiles += "$jpgPath (stale or empty)"
        continue
    }
    Ensure-JpgUnderLimit -FilePath $jpgPath -LimitBytes $MaxBytes
    $capturedFiles += [PSCustomObject]@{
        Config   = $tc
        UserPath = $jpgPath
    }
}

if ($missingFiles.Count -gt 0) {
    if (Test-Path $LogPath) {
        Write-Output "--- Relevant beamng.log lines ---"
        Select-String -Path $LogPath -Pattern "evConfigThumbShoot|screenshotCreator|\|E\|" | Select-Object -Last 25 | ForEach-Object { $_.Line }
    }
    throw ("MISSING_THUMBNAILS: " + ($missingFiles -join "; "))
}

if ($OutputDir) {
    if (!(Test-Path $OutputDir)) {
        New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
    }
    foreach ($cf in $capturedFiles) {
        $destOut = Join-Path $OutputDir ([System.IO.Path]::GetFileName($cf.UserPath))
        Copy-Item -Path $cf.UserPath -Destination $destOut -Force
    }
    Write-Output ("COPIED_TO_OUTPUT_DIR: {0} ({1} files)" -f $OutputDir, $capturedFiles.Count)
}

$syncedOfficialCount = 0
if ($SyncOfficialToSrc) {
    foreach ($cf in $capturedFiles) {
        if ($cf.Config.IsOfficialMod) {
            if (!(Test-Path $SrcVehDir)) {
                New-Item -ItemType Directory -Path $SrcVehDir -Force | Out-Null
            }
            $srcDest = Join-Path $SrcVehDir ($cf.Config.ConfigKey + ".jpg")
            Copy-Item -Path $cf.UserPath -Destination $srcDest -Force
            Write-Output ("SYNCED_OFFICIAL_TO_SRC: {0}" -f $srcDest)
            $syncedOfficialCount++
        } else {
            Write-Output ("KEPT_PERSONAL_IN_USER_DIR: {0} (Rule P15: not copied to src/)" -f $cf.UserPath)
        }
    }
}

if ($InstallMod -and $syncedOfficialCount -gt 0) {
    Write-Output "Running validate_mod.mjs..."
    & node $ValidatorScript
    if ($LASTEXITCODE -ne 0) {
        throw "VALIDATION_FAILED: validate_mod.mjs exited with code $LASTEXITCODE"
    }

    Write-Output "Running install_mod.ps1 -Apply..."
    & powershell -NoProfile -ExecutionPolicy Bypass -File $InstallerScript -Apply
    if ($LASTEXITCODE -ne 0) {
        throw "INSTALL_FAILED: install_mod.ps1 -Apply exited with code $LASTEXITCODE"
    }

    # Verify installed mod thumbnails and remove temporary official copies from user vehicles dir to avoid VFS shadowing
    foreach ($cf in $capturedFiles) {
        if ($cf.Config.IsOfficialMod) {
            $modThumb = Join-Path $ModVehDir ($cf.Config.ConfigKey + ".jpg")
            $srcThumb = Join-Path $SrcVehDir ($cf.Config.ConfigKey + ".jpg")
            if (!(Test-Path $modThumb)) {
                throw "MOD_THUMB_MISSING_AFTER_INSTALL: $modThumb"
            }
            $srcHash = (Get-FileHash -Path $srcThumb -Algorithm SHA256).Hash
            $modHash = (Get-FileHash -Path $modThumb -Algorithm SHA256).Hash
            if ($srcHash -ne $modHash) {
                throw "MOD_THUMB_HASH_MISMATCH: $modThumb"
            }
            if (-not $preExistingUserOfficialThumbs.ContainsKey($cf.UserPath.ToLowerInvariant())) {
                Remove-Item -Path $cf.UserPath -Force
                Write-Output ("CLEANED_USER_SHADOW: Removed temporary {0} (loaded from unpacked mod)" -f $cf.UserPath)
            }
        }
    }
} elseif ($InstallMod) {
    Write-Output "INSTALL_SKIPPED: No official mod configs were in target selection."
}

Write-Output ("CAPTURE_CONFIG_THUMBNAILS_COMPLETE: {0} thumbnail(s) generated successfully." -f $capturedFiles.Count)
