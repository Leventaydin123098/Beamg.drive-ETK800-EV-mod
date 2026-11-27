param(
    [string]$GameDir = "C:\Program Files (x86)\Steam\steamapps\common\BeamNG.drive",
    [string]$OutputPath = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\docs\validation\etk800_reference_snapshot.json"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$vehDir = Join-Path $GameDir "content\vehicles"
$etkZipPath = Join-Path $vehDir "etk800.zip"
$etkcZipPath = Join-Path $vehDir "etkc.zip"
$commonZipPath = Join-Path $vehDir "common.zip"
$exePath = Join-Path $GameDir "BeamNG.drive.exe"

if (!(Test-Path $etkZipPath)) { throw "Missing etk800.zip at $etkZipPath" }
if (!(Test-Path $exePath)) { throw "Missing BeamNG.drive.exe at $exePath" }

$gameVersion = (Get-Item $exePath).VersionInfo.ProductVersion
$etkZipSha256 = (Get-FileHash -Path $etkZipPath -Algorithm SHA256).Hash.ToLowerInvariant()

function Read-ZipText($zipArchive, [string]$entryName) {
    $entry = $zipArchive.GetEntry($entryName)
    if (!$entry) { return $null }
    $sr = New-Object System.IO.StreamReader($entry.Open())
    $txt = $sr.ReadToEnd()
    $sr.Close()
    return $txt
}

function Find-SharedSlotRefs([string]$zipPath, [string]$pattern) {
    $hits = @()
    if (!(Test-Path $zipPath)) { return $hits }
    $za = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
    foreach ($e in ($za.Entries | Where-Object { $_.Name -like "*.jbeam" })) {
        $sr = New-Object System.IO.StreamReader($e.Open())
        $t = $sr.ReadToEnd()
        $sr.Close()
        if ($t -match $pattern) {
            $hits += $e.FullName
        }
    }
    $za.Dispose()
    return ($hits | Sort-Object)
}

function Parse-NodeMap([string]$jbeamText) {
    $map = @{}
    $ms = [regex]::Matches($jbeamText, '\[\s*"([a-zA-Z0-9_]+)"\s*,\s*([-0-9.]+)\s*,\s*([-0-9.]+)\s*,\s*([-0-9.]+)')
    foreach ($m in $ms) {
        $id = $m.Groups[1].Value
        if (!$map.ContainsKey($id)) {
            $map[$id] = [PSCustomObject]@{
                x = [double]$m.Groups[2].Value
                y = [double]$m.Groups[3].Value
                z = [double]$m.Groups[4].Value
            }
        }
    }
    return $map
}

$sharedSlotExposure = [PSCustomObject]@{
    etk800Zip = @(Find-SharedSlotRefs $etkZipPath '"etk_engine"|"etk_DSE"')
    etkcZip   = @(Find-SharedSlotRefs $etkcZipPath '"etk_engine"|"etk_DSE"')
    commonZip = @(Find-SharedSlotRefs $commonZipPath '"etk_engine"|"etk_DSE"')
}

$etkZa = [System.IO.Compression.ZipFile]::OpenRead($etkZipPath)
$etkZipEntryCount = $etkZa.Entries.Count

$sedanText = Read-ZipText $etkZa "vehicles/etk800/etk800_body_sedan.jbeam"
$wagonText = Read-ZipText $etkZa "vehicles/etk800/etk800_body_wagon.jbeam"
$fuelText  = Read-ZipText $etkZa "vehicles/etk800/etk800_fueltank.jbeam"
$diffFText = Read-ZipText $etkZa "vehicles/etk800/etk800_differential_F.jbeam"
$diffRText = Read-ZipText $etkZa "vehicles/etk800/etk800_differential_R.jbeam"
$utText    = Read-ZipText $etkZa "vehicles/etk800/etk800_undertray.jbeam"
$dashText  = Read-ZipText $etkZa "vehicles/etk800/etk800_interior.jbeam"
$suspFText = Read-ZipText $etkZa "vehicles/etk800/etk800_suspension_F.jbeam"
$suspRText = Read-ZipText $etkZa "vehicles/etk800/etk800_suspension_R.jbeam"
$etkZa.Dispose()

$sedNodes  = Parse-NodeMap $sedanText
$wagNodes  = Parse-NodeMap $wagonText
$fuelNodes = Parse-NodeMap $fuelText
$dfNodes   = Parse-NodeMap $diffFText
$drNodes   = Parse-NodeMap $diffRText
$utNodes   = Parse-NodeMap $utText
$dashNodes = Parse-NodeMap $dashText

$keyBodyNodeIds = @(
    "f1rr","f1r","f1l","f1ll",
    "f2rr","f2r","f2l","f2ll",
    "f3rr","f3r","f3l","f3ll",
    "f4rr","f4r","f4l","f4ll",
    "f5r","f5l","f7r","f7l","f8r","f8l","f9r","f9l",
    "f10rr","f10ll","f11rr","f11ll","f12rr","f12ll","f13rr","f13ll",
    "r1rr","r1","r1ll","r2rr","r2ll","r3rr","r3","r3ll"
)

$diffs = @()
foreach ($id in $keyBodyNodeIds) {
    $s = $sedNodes[$id]
    $w = $wagNodes[$id]
    if ($null -eq $s -or $null -eq $w) {
        $diffs += [PSCustomObject]@{ node = $id; issue = "missing"; sedan = $s; wagon = $w }
    } elseif ($s.x -ne $w.x -or $s.y -ne $w.y -or $s.z -ne $w.z) {
        $diffs += [PSCustomObject]@{ node = $id; issue = "coord_mismatch"; sedan = $s; wagon = $w }
    }
}

$sedanVsWagonKeyNodeDiffs = [PSCustomObject]@{
    checkedNodeCount = $keyBodyNodeIds.Count
    diffCount        = $diffs.Count
    diffs            = @($diffs)
}

if ($diffs.Count -ne 0) {
    throw "Expected 0 Sedan vs Wagon key node diffs, got $($diffs.Count)"
}

$measuredBodyMap = [ordered]@{}
foreach ($id in $keyBodyNodeIds) {
    $measuredBodyMap[$id] = $sedNodes[$id]
}

$measuredRadSupport = [ordered]@{
    f14r = $sedNodes["f14r"]
    f14l = $sedNodes["f14l"]
    f15_center = $sedNodes["f15"]
    f15r_sedan = $sedNodes["f15r"]
    f15l_sedan = $sedNodes["f15l"]
    f15r_wagon = $wagNodes["f15r"]
    f15l_wagon = $wagNodes["f15l"]
}

$measuredFuelMap = [ordered]@{}
foreach ($id in @("ft1","ft1l","ft1r","ft2","ft2l","ft2r","ft3","ft3l","ft3r")) {
    if ($fuelNodes.ContainsKey($id)) { $measuredFuelMap[$id] = $fuelNodes[$id] }
}

$measuredUndertrayMap = [ordered]@{}
foreach ($id in @("ut1r","ut1","ut1l","ut2r","ut2","ut2l","ut3r","ut3","ut3l")) {
    if ($utNodes.ContainsKey($id)) { $measuredUndertrayMap[$id] = $utNodes[$id] }
}

$measuredDashMap = [ordered]@{}
foreach ($id in @("dsh1r","dsh1","dsh1l","dsh2r","dsh2","dsh2l","dsh3","dsh4","dsh5")) {
    if ($dashNodes.ContainsKey($id)) { $measuredDashMap[$id] = $dashNodes[$id] }
}

$measuredNodes = [PSCustomObject]@{
    bodyShared  = $measuredBodyMap
    radiatorSupportUpper = $measuredRadSupport
    fuelTank    = $measuredFuelMap
    differentials = [PSCustomObject]@{
        fdiff = $dfNodes["fdiff"]
        rdiff = $drNodes["rdiff"]
    }
    undertray   = $measuredUndertrayMap
    dashboard   = $measuredDashMap
}

$suspensionMatrix = [PSCustomObject]@{
    wheelbaseMeters = 2.81
    front = [PSCustomObject]@{
        yMeters           = -1.40
        zMeters           = 0.33
        standardXExpr     = '$trackoffset_F+0.26'
        wideXExpr         = '$trackoffset_F+0.29'
        wideBrakeOffsetX  = 0.04
        differentialSlot  = "etk800_differential_F"
        wheelSlot         = "wheel_F_5"
        wheeldataSlot     = "etk800_wheeldata_F"
        strutSlotStandard = "etk800_strut_F"
        strutSlotWide     = "etk800_strut_F_wide"
        travel            = [PSCustomObject]@{
            standardPrecompressionRange = 0.11
            liftedPrecompressionRange   = 0.152
            softBumpShortBoundRange     = 0.045
            hardBumpShortBoundRange     = 0.075
            hardBumpBoundZone           = 0.05
            hardBumpLongBoundRange      = 0.08
        }
    }
    rear = [PSCustomObject]@{
        yMeters           = 1.41
        zMeters           = 0.33
        standardXExpr     = '$trackoffset_R+0.275'
        wideXExpr         = '$trackoffset_R+0.30'
        wideBrakeOffsetX  = 0.04
        differentialSlot  = "etk800_differential_R"
        wheelSlot         = "wheel_R_5"
        wheeldataSlot     = "etk800_wheeldata_R"
        springSlotStandard = "etk800_spring_R"
        springSlotWide     = "etk800_spring_R_wide"
        shockSlotStandard  = "etk800_shock_R"
        shockSlotWide      = "etk800_shock_R_wide"
        travel            = [PSCustomObject]@{
            standardSpringPrecompression = 0.121
            wideTtSpringPrecompression   = 0.097
            liftedSoftBumpShortBound     = 0.015
            standardHardBumpShortBound   = 0.08
            liftedHardBumpShortBound     = 0.07
            hardBumpBoundZone            = 0.05
        }
    }
}

$clearanceEnvelopes = [PSCustomObject]@{
    underfloorBattery_BAT01 = [PSCustomObject]@{
        capacitiesKwh = @(65, 85, 105)
        xRangeMeters  = @(-0.62, 0.62)
        yRangeMeters  = @(-0.84, 0.99)
        zRangeMeters  = @(0.20, 0.32)
        notes         = "Clears front full-lock sweep (y=-0.95), rear arch (y=+1.06), rockers (+/-0.84), and undertray lowest line (ut3 z=0.185)."
    }
    compactRearBattery_BAT02 = [PSCustomObject]@{
        capacitiesKwh = @(40)
        xRangeMeters  = @(-0.52, 0.52)
        yRangeMeters  = @(0.72, 1.05)
        zRangeMeters  = @(0.26, 0.44)
        notes         = "Matches rear-seat fueltank zone (ft1..ft3r) and clears rdiff (y=1.41) by >350 mm."
    }
    frunk_EXT09 = [PSCustomObject]@{
        xRangeMeters  = @(-0.38, 0.38)
        yRangeMeters  = @(-1.82, -1.00)
        zRangeMeters  = @(0.46, 0.74)
        notes         = "Sits between f10..f13 front rails and clears front e-axle fdiff (z=0.36) underneath."
    }
    pointTurnTrigger_DRV09 = [PSCustomObject]@{
        refNodes         = @("dsh3", "dsh4", "dsh2")
        parkingBrakeRef  = [PSCustomObject]@{ x = 0.180; y = 0.000; z = -0.063 }
        proposedOffset   = [PSCustomObject]@{ x = 0.115; y = -0.045; z = -0.063 }
        notes            = "Center-console trigger adjacent to parkingBrake in dsh3/dsh4/dsh2 reference frame."
    }
}

$snapshot = [PSCustomObject]@{
    generatedAtUtc          = (Get-Date).ToUniversalTime().ToString("o")
    gameVersion             = $gameVersion
    etk800ZipSha256         = $etkZipSha256
    etk800ZipEntryCount     = $etkZipEntryCount
    sharedSlotExposure      = $sharedSlotExposure
    sedanVsWagonKeyNodeDiffs = $sedanVsWagonKeyNodeDiffs
    measuredNodes           = $measuredNodes
    suspensionMatrix        = $suspensionMatrix
    clearanceEnvelopes      = $clearanceEnvelopes
}

$outDir = Split-Path -Parent $OutputPath
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$jsonOut = ($snapshot | ConvertTo-Json -Depth 10) + "`n"
[System.IO.File]::WriteAllText($OutputPath, $jsonOut, $Utf8NoBom)

Write-Host "ETK800 REFERENCE SNAPSHOT GENERATED"
Write-Host "GameVersion: $gameVersion"
Write-Host "etk800.zip SHA-256: $etkZipSha256 (entries=$etkZipEntryCount)"
Write-Host "Shared slot exposure -> etk800=$($sharedSlotExposure.etk800Zip.Count), etkc=$($sharedSlotExposure.etkcZip.Count), common=$($sharedSlotExposure.commonZip.Count)"
Write-Host "Sedan vs Wagon key node diffs: $($sedanVsWagonKeyNodeDiffs.diffCount) / $($sedanVsWagonKeyNodeDiffs.checkedNodeCount)"
Write-Host "Output: $OutputPath"
