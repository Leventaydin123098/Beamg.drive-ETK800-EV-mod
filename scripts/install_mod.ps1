param(
    [switch]$Apply,
    [string]$SourceDir = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev\src",
    [string]$BeamNGModsDir = "C:\Users\Levent\AppData\Local\BeamNG\BeamNG.drive\current\mods",
    [string]$ModName = "etk800_ev"
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
$ValidatorScript = Join-Path $ProjectRoot "scripts\validate_mod.mjs"
$BackupsRoot = Join-Path $ProjectRoot "backups"
$ManifestDir = Join-Path $ProjectRoot "docs\validation\install_latest"
$ManifestPath = Join-Path $ManifestDir "installation.json"
$TargetDir = Join-Path (Join-Path $BeamNGModsDir "unpacked") $ModName
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

Write-Host "=== ETK 800 EV Safe Installer ($ModName) ==="
Write-Host ("Mode: " + ($(if ($Apply) { "APPLY (Write Enabled)" } else { "DRY-RUN (Read-Only)" })))
Write-Host "SourceDir: $SourceDir"
Write-Host "TargetDir: $TargetDir"

# 1. Check whether BeamNG.drive is running
$beamProcs = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^BeamNG\.drive' }
$gameRunning = [bool]$beamProcs
Write-Host ("BeamNG.drive running: " + $gameRunning)
if ($Apply -and $gameRunning) {
    throw "ABORTED: BeamNG.drive is currently running. Close the game before running -Apply."
}

# 2. Scan BeamNG mods folder for potential duplicate/conflicting copies
$duplicateHits = @()
if (Test-Path $BeamNGModsDir) {
    $zipHits = Get-ChildItem -Path $BeamNGModsDir -Recurse -File -Filter "*.zip" -ErrorAction SilentlyContinue |
        Where-Object { $_.BaseName -match 'etk800.*ev|ev.*etk800' }
    foreach ($z in $zipHits) {
        $duplicateHits += $z.FullName
    }
    $unpackedRoot = Join-Path $BeamNGModsDir "unpacked"
    if (Test-Path $unpackedRoot) {
        $dirHits = Get-ChildItem -Path $unpackedRoot -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match 'etk800.*ev|ev.*etk800' -and $_.FullName -ne $TargetDir }
        foreach ($d in $dirHits) {
            $duplicateHits += $d.FullName
        }
    }
}
Write-Host ("Duplicate/conflicting mod copies detected: " + $duplicateHits.Count)
foreach ($dup in $duplicateHits) {
    Write-Host "  CONFLICT_CANDIDATE: $dup"
}
if ($Apply -and $duplicateHits.Count -gt 0) {
    throw "ABORTED: Conflicting mod copies exist in $BeamNGModsDir. Resolve duplicates before -Apply."
}

# 3. Collect deliverable source files and compute SHA-256
if (!(Test-Path $SourceDir)) {
    throw "SourceDir not found: $SourceDir"
}
$sourceFiles = Get-ChildItem -Path $SourceDir -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -ne ".gitkeep" } |
    Sort-Object FullName

$fileManifest = @()
foreach ($f in $sourceFiles) {
    $rel = $f.FullName.Substring($SourceDir.Length).TrimStart('\', '/').Replace('\', '/')
    $hash = (Get-FileHash -Path $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $fileManifest += [PSCustomObject]@{
        relativePath = $rel
        sizeBytes    = $f.Length
        sha256       = $hash
    }
}

Write-Host ("Deliverable source files found: " + $fileManifest.Count)
foreach ($item in $fileManifest) {
    Write-Host ("  + " + $item.relativePath + " (" + $item.sizeBytes + " B) sha256=" + $item.sha256.Substring(0, 12) + "...")
}

# 4. Dry-Run exits safely here without writing anything to BeamNG folders
if (!$Apply) {
    Write-Host "DRY-RUN COMPLETE: No files were copied or modified in BeamNG user/game directories."
    exit 0
}

# 5. Apply flow (only when -Apply is explicitly provided)
if ($fileManifest.Count -eq 0) {
    throw "ABORTED: src/ contains 0 deliverable mod files. Nothing to install."
}

Write-Host "Running local validator before installation..."
& node $ValidatorScript
if ($LASTEXITCODE -ne 0) {
    throw "ABORTED: validate_mod.mjs failed with exit code $LASTEXITCODE."
}

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$backupPath = $null
if (Test-Path $TargetDir) {
    $backupPath = Join-Path $BackupsRoot ("${ModName}_$timestamp")
    New-Item -ItemType Directory -Force -Path $backupPath | Out-Null
    Copy-Item -Path (Join-Path $TargetDir "*") -Destination $backupPath -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Backup created: $backupPath"
    Remove-Item -Path $TargetDir -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $TargetDir | Out-Null
foreach ($item in $fileManifest) {
    $srcFile = Join-Path $SourceDir ($item.relativePath.Replace('/', '\'))
    $dstFile = Join-Path $TargetDir ($item.relativePath.Replace('/', '\'))
    $dstParent = Split-Path -Path $dstFile -Parent
    if (!(Test-Path $dstParent)) {
        New-Item -ItemType Directory -Force -Path $dstParent | Out-Null
    }
    Copy-Item -Path $srcFile -Destination $dstFile -Force
}

# 6. Post-install SHA-256 disk verification
$mismatches = @()
foreach ($item in $fileManifest) {
    $dstFile = Join-Path $TargetDir ($item.relativePath.Replace('/', '\'))
    if (!(Test-Path $dstFile)) {
        $mismatches += "MISSING: $($item.relativePath)"
        continue
    }
    $diskHash = (Get-FileHash -Path $dstFile -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($diskHash -ne $item.sha256) {
        $mismatches += "HASH_MISMATCH: $($item.relativePath) expected=$($item.sha256) got=$diskHash"
    }
}
if ($mismatches.Count -gt 0) {
    throw ("POST-INSTALL VERIFICATION FAILED:`n" + ($mismatches -join "`n"))
}

# 7. Write installation.json (UTF-8 without BOM)
New-Item -ItemType Directory -Force -Path $ManifestDir | Out-Null
$installRecord = [PSCustomObject]@{
    installedAtUtc = (Get-Date).ToUniversalTime().ToString("o")
    modName        = $ModName
    targetDir      = $TargetDir
    backupDir      = $backupPath
    fileCount      = $fileManifest.Count
    sha256Verified = $true
    files          = $fileManifest
}
$jsonOut = ($installRecord | ConvertTo-Json -Depth 6) + "`n"
[System.IO.File]::WriteAllText($ManifestPath, $jsonOut, $Utf8NoBom)

Write-Host "INSTALL SUCCEEDED: $($fileManifest.Count) files installed and SHA-256 verified."
Write-Host "Manifest saved: $ManifestPath"
