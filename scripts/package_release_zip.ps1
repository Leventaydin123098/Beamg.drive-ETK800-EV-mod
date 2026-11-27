param(
    [string]$Version = "1.0.0",
    [switch]$SkipValidation
)

$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Users\Levent\.gemini\antigravity\scratch\etk800_ev"
$SrcDir = Join-Path $ProjectRoot "src"
$DistDir = Join-Path $ProjectRoot "dist"
$ChangelogPath = Join-Path $ProjectRoot "CHANGELOG.md"
$ValidatorScript = Join-Path $ProjectRoot "scripts\validate_mod.mjs"
$ZipName = "etk800_ev_v$Version.zip"
$ZipPath = Join-Path $DistDir $ZipName
$ShaPath = "$ZipPath.sha256"
$ManifestPath = Join-Path $DistDir "etk800_ev_v$Version.manifest.json"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

Write-Host "=== ETK 800 EV Official Repo Packager (v$Version) ==="

if (-not $SkipValidation) {
    Write-Host "Running validate_mod.mjs --release..."
    & node $ValidatorScript --release
    if ($LASTEXITCODE -ne 0) {
        throw "ABORTED: validate_mod.mjs --release failed with exit code $LASTEXITCODE."
    }
}

if (!(Test-Path $ChangelogPath)) {
    throw "ABORTED: CHANGELOG.md not found at $ChangelogPath"
}
$changelogRaw = Get-Content -Path $ChangelogPath -Raw -Encoding UTF8
$escapedVer = [regex]::Escape($Version)
if ($changelogRaw -notmatch "(?m)^## \[$escapedVer\] - \d{4}-\d{2}-\d{2}") {
    throw "ABORTED: CHANGELOG.md does not contain a finalized '## [$Version] - YYYY-MM-DD' header."
}
if ($changelogRaw -match "(?m)^## \[$escapedVer\].*Planned") {
    throw "ABORTED: CHANGELOG.md [$Version] still marked as Planned."
}

$forbiddenExts = @(".blend", ".blend1", ".bak", ".tmp", ".pyc")
$forbiddenNames = @("thumbs.db", ".ds_store")
$textExts = @(".jbeam", ".json", ".pc", ".lua", ".dae", ".html", ".js", ".css", ".svg", ".md", ".txt", ".xml")

$srcFiles = Get-ChildItem -Path $SrcDir -Recurse -File -ErrorAction Stop |
    Where-Object { $_.Name -ne ".gitkeep" } |
    Sort-Object FullName

if ($srcFiles.Count -eq 0) {
    throw "ABORTED: No deliverable files found under $SrcDir"
}

$entries = @()
foreach ($f in $srcFiles) {
    $rel = $f.FullName.Substring($SrcDir.Length).TrimStart('\', '/').Replace('\', '/')
    $lowerRel = $rel.ToLowerInvariant()
    $lowerName = $f.Name.ToLowerInvariant()
    $ext = $f.Extension.ToLowerInvariant()

    if (-not ($lowerRel.StartsWith("lua/") -or $lowerRel.StartsWith("vehicles/"))) {
        throw "FORBIDDEN_TOP_LEVEL_PATH: '$rel' must reside under lua/ or vehicles/."
    }
    if ($lowerRel.Contains("/personal/") -or $lowerName.Contains("personal")) {
        throw "P15_VIOLATION: Personal file '$rel' cannot be packaged."
    }
    if (($forbiddenExts -contains $ext) -or ($forbiddenNames -contains $lowerName)) {
        throw "FORBIDDEN_ARCHIVE_FILE: '$rel' is not allowed in release .zip."
    }

    if ($textExts -contains $ext) {
        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
            throw "BOM_DETECTED: '$rel' contains UTF-8 BOM."
        }
    }

    $hash = (Get-FileHash -Path $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $entries += [PSCustomObject]@{
        fullPath     = $f.FullName
        relativePath = $rel
        sizeBytes    = $f.Length
        sha256       = $hash
    }
}

if (!(Test-Path $DistDir)) {
    New-Item -ItemType Directory -Path $DistDir -Force | Out-Null
}
if (Test-Path $ZipPath) {
    Remove-Item -Path $ZipPath -Force
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zipStream = [System.IO.File]::Open($ZipPath, [System.IO.FileMode]::CreateNew)
try {
    $archive = New-Object System.IO.Compression.ZipArchive($zipStream, [System.IO.Compression.ZipArchiveMode]::Create, $false)
    try {
        foreach ($item in $entries) {
            $entry = $archive.CreateEntry($item.relativePath, [System.IO.Compression.CompressionLevel]::Optimal)
            $entryStream = $entry.Open()
            try {
                $inStream = [System.IO.File]::OpenRead($item.fullPath)
                try {
                    $inStream.CopyTo($entryStream)
                } finally {
                    $inStream.Dispose()
                }
            } finally {
                $entryStream.Dispose()
            }
        }
    } finally {
        $archive.Dispose()
    }
} finally {
    $zipStream.Dispose()
}

# Post-packaging ZIP verification
$expectedMap = @{}
foreach ($item in $entries) {
    $expectedMap[$item.relativePath] = $item.sha256
}

$verifyArchive = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
try {
    if ($verifyArchive.Entries.Count -ne $entries.Count) {
        throw "ZIP_ENTRY_COUNT_MISMATCH: Expected $($entries.Count), got $($verifyArchive.Entries.Count)."
    }
    $sha256Alg = [System.Security.Cryptography.SHA256]::Create()
    try {
        foreach ($ze in $verifyArchive.Entries) {
            if ($ze.FullName.Contains('\')) {
                throw "ZIP_BACKSLASH_PATH: Entry '$($ze.FullName)' contains Windows backslash."
            }
            if (-not ($ze.FullName.StartsWith("lua/") -or $ze.FullName.StartsWith("vehicles/"))) {
                throw "ZIP_UNEXPECTED_ROOT: Entry '$($ze.FullName)' outside lua/ or vehicles/."
            }
            if (-not $expectedMap.ContainsKey($ze.FullName)) {
                throw "ZIP_UNEXPECTED_ENTRY: '$($ze.FullName)'."
            }
            $zs = $ze.Open()
            try {
                $hashBytes = $sha256Alg.ComputeHash($zs)
                $gotHash = ([System.BitConverter]::ToString($hashBytes)).Replace("-", "").ToLowerInvariant()
                if ($gotHash -ne $expectedMap[$ze.FullName]) {
                    throw "ZIP_SHA256_MISMATCH: '$($ze.FullName)' expected=$($expectedMap[$ze.FullName]) got=$gotHash"
                }
            } finally {
                $zs.Dispose()
            }
        }
    } finally {
        $sha256Alg.Dispose()
    }
} finally {
    $verifyArchive.Dispose()
}

$zipInfo = Get-Item $ZipPath
$zipSha = (Get-FileHash -Path $ZipPath -Algorithm SHA256).Hash.ToLowerInvariant()
[System.IO.File]::WriteAllText($ShaPath, "$zipSha  $ZipName`n", $Utf8NoBom)

$manifestObj = [PSCustomObject]@{
    version      = $Version
    builtAtUtc   = (Get-Date).ToUniversalTime().ToString("o")
    zipFile      = $ZipName
    zipSizeBytes = $zipInfo.Length
    zipSha256    = $zipSha
    fileCount    = $entries.Count
    entries      = @($entries | ForEach-Object {
        [PSCustomObject]@{
            path      = $_.relativePath
            sizeBytes = $_.sizeBytes
            sha256    = $_.sha256
        }
    })
}
$manifestJson = ($manifestObj | ConvertTo-Json -Depth 6) + "`n"
[System.IO.File]::WriteAllText($ManifestPath, $manifestJson, $Utf8NoBom)

Write-Host ("PACKAGE_SUCCEEDED: dist/{0} ({1} entries, {2} bytes, SHA-256={3})" -f $ZipName, $entries.Count, $zipInfo.Length, $zipSha)
