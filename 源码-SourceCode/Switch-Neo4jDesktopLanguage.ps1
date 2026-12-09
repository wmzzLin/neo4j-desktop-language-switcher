param(
    [ValidateSet('Chinese', 'English', 'Russian', 'French', 'German', 'Japanese')]
    [string] $Language = 'Chinese',
    [string] $InstallDir,
    [switch] $Status
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
$languageNames = @('Chinese', 'Russian', 'French', 'German', 'Japanese')
$profilePath = Join-Path $PSScriptRoot 'DesktopVersions.json'
$profiles = Get-Content -LiteralPath $profilePath -Raw | ConvertFrom-Json
$patchManifest = Join-Path $PSScriptRoot 'LanguagePatches.json'
$manifest = if (Test-Path -LiteralPath $patchManifest -PathType Leaf) {
    Get-Content -LiteralPath $patchManifest -Raw | ConvertFrom-Json
}
$packages = @{}
foreach ($release in $profiles.PSObject.Properties) {
    $packageVersion = $release.Name
    $englishHash = $release.Value.EnglishHash
    $entry = if ($manifest) { $manifest.PSObject.Properties[$packageVersion] }
    $archiveHashes = @{ English = $englishHash }
    $patches = @{}
    if ($entry) {
        if ($entry.Value.EnglishHash -ne $englishHash) { throw 'The language package manifest is invalid.' }
        foreach ($name in $languageNames) {
            $patch = $entry.Value.Patches.$name
            if ($patch.ArchiveHash -notmatch '^[0-9a-f]{64}$' -or $patch.PatchHash -notmatch '^[0-9a-f]{64}$') {
                throw 'The language package manifest is invalid.'
            }
            $patches[$name] = $patch
            $archiveHashes[$name] = $patch.ArchiveHash
        }
    } elseif (-not $manifest -and $release.Value.StandaloneChineseHash) {
        $archiveHashes.Chinese = $release.Value.StandaloneChineseHash
    } else {
        continue
    }
    $legacy = @{}
    foreach ($oldArchive in $release.Value.LegacyArchives.PSObject.Properties) {
        $legacy[$oldArchive.Name] = $oldArchive.Value
    }
    $packages[$packageVersion] = @{
        EnglishHash = $englishHash
        ArchiveHashes = $archiveHashes
        Legacy = $legacy
        Patches = $patches
    }
}
if (-not $packages.Count) { throw 'The language package manifest is invalid.' }

function Get-ArchiveHash([string] $Path) {
    $stream = [IO.File]::OpenRead($Path)
    try {
        $hasher = [Security.Cryptography.SHA256]::Create()
        try { [BitConverter]::ToString($hasher.ComputeHash($stream)).Replace('-', '') }
        finally { $hasher.Dispose() }
    } finally {
        $stream.Dispose()
    }
}

function Get-DesktopVersion([string] $Executable) {
    $info = [Diagnostics.FileVersionInfo]::GetVersionInfo($Executable)
    if ($info.FileVersion -and $info.FileMajorPart -gt 0) {
        '{0}.{1}.{2}' -f $info.FileMajorPart, $info.FileMinorPart, $info.FileBuildPart
    }
}

function Find-DesktopInstallation {
    $uninstallKeys = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*'
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $locations = @(
        Get-ItemProperty -Path $uninstallKeys -ErrorAction SilentlyContinue |
            Where-Object DisplayName -like 'Neo4j Desktop 2*' |
            ForEach-Object {
                if ($_.InstallLocation) { $_.InstallLocation }
                if ($_.DisplayIcon -match '^"?(.+?\.exe)"?(?:,\s*-?\d+)?$') {
                    Split-Path -LiteralPath $Matches[1]
                }
            }
        Join-Path $env:LOCALAPPDATA 'Programs\Neo4j Desktop 2'
        Join-Path $env:ProgramFiles 'Neo4j Desktop 2'
    )
    $candidates = @($locations | Where-Object {
        $_ -and
        (Test-Path -LiteralPath (Join-Path $_ 'Neo4j Desktop 2.exe') -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $_ 'resources\app.asar') -PathType Leaf)
    } | ForEach-Object { (Get-Item -LiteralPath $_).FullName } | Select-Object -Unique)
    if ($candidates.Count -eq 1) { return $candidates[0] }

    $compatible = @(foreach ($folder in $candidates) {
        $version = Get-DesktopVersion (Join-Path $folder 'Neo4j Desktop 2.exe')
        if (-not $version -or -not $packages.ContainsKey($version)) { continue }
        $package = $packages[$version]
        $hash = Get-ArchiveHash (Join-Path $folder 'resources\app.asar')
        if ($hash -in $package.ArchiveHashes.Values -or $package.Legacy.ContainsKey($hash)) {
            [pscustomobject]@{ Path = $folder; Version = [version]$version }
        }
    })
    $compatible = @($compatible | Sort-Object Version -Descending)
    if ($compatible.Count -eq 1 -or ($compatible.Count -gt 1 -and
        $compatible[0].Version -gt $compatible[1].Version)) {
        return $compatible[0].Path
    }
    throw 'Could not identify one Neo4j Desktop 2 installation. Specify its directory with -InstallDir.'
}

if (-not $InstallDir) { $InstallDir = Find-DesktopInstallation }
if (-not (Test-Path -LiteralPath $InstallDir -PathType Container)) {
    throw 'The selected installation directory does not exist.'
}
$InstallDir = (Get-Item -LiteralPath $InstallDir).FullName
$archive = Join-Path $InstallDir 'resources\app.asar'
$desktopExe = Join-Path $InstallDir 'Neo4j Desktop 2.exe'
if (-not (Test-Path -LiteralPath $desktopExe -PathType Leaf) -or
    -not (Test-Path -LiteralPath $archive -PathType Leaf)) {
    throw 'The selected directory does not contain Neo4j Desktop 2.exe and resources\app.asar.'
}
$desktopVersion = Get-DesktopVersion $desktopExe
$package = if ($desktopVersion) { $packages[$desktopVersion] }
$backupForVersion = if ($package) { "$archive.en-US.$desktopVersion.bak" }

function Get-EnglishBackup {
    foreach ($candidate in @($backupForVersion, "$archive.en-US.bak")) {
        if ((Test-Path -LiteralPath $candidate -PathType Leaf) -and
            (Get-ArchiveHash $candidate) -eq $package.EnglishHash) {
            return $candidate
        }
    }
}

function Test-DesktopRunning {
    $running = @(Get-Process -Name 'Neo4j Desktop 2' -ErrorAction SilentlyContinue |
        Where-Object { -not $_.Path -or $_.Path -eq $desktopExe })
    $running.Count -gt 0
}

function Expand-LanguagePatch([string] $BaseArchive, [string] $Patch, [string] $Destination) {
    $base = [IO.File]::OpenRead($BaseArchive)
    try {
        $sourceHeader = New-Object IO.BinaryReader($base)
        $base.Position = 4
        $base.Position = 8L + $sourceHeader.ReadUInt32()
        $delta = [IO.File]::OpenRead($Patch)
        try {
            $patchReader = New-Object IO.BinaryReader($delta)
            $length = $patchReader.ReadUInt32()
            if ($length -lt 16 -or $length -gt 16MB -or (4L + $length) -gt $delta.Length) {
                throw 'The language package header is invalid.'
            }
            $prefix = $patchReader.ReadBytes([int]$length)
            if ($prefix.Length -ne $length) { throw 'The language package header is incomplete.' }
            $target = [IO.File]::Open($Destination, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
            try {
                $target.Write($prefix, 0, $prefix.Length)
                $base.CopyTo($target)
                $delta.CopyTo($target)
            } finally { $target.Dispose() }
        } finally { $delta.Dispose() }
    } finally { $base.Dispose() }
}

if ($Status) {
    $currentLanguage = 'Unknown'
    $isLegacy = $false
    if ($package) {
        $current = Get-ArchiveHash $archive
        $isLegacy = $package.Legacy.ContainsKey($current)
        if ($isLegacy) { $currentLanguage = $package.Legacy[$current] }
        foreach ($name in $package.ArchiveHashes.Keys) {
            if ($package.ArchiveHashes[$name] -eq $current) {
                $currentLanguage = $name
                $isLegacy = $false
                break
            }
        }
    }
    $matchedVersion = if ($currentLanguage -ne 'Unknown') { $desktopVersion }
    [pscustomobject]@{
        InstallDir = $InstallDir
        DesktopVersion = $desktopVersion
        PackageAvailable = ($null -ne $package)
        PatchVersion = $matchedVersion
        Language = $currentLanguage
        IsLegacy = $isLegacy
        EnglishBackupExists = [bool]($package -and (Get-EnglishBackup))
    } | ConvertTo-Json -Compress
    return
}
if (-not $package) { throw 'No language package for the installed Neo4j Desktop version.' }
$englishHash = $package.EnglishHash
$archiveHashes = $package.ArchiveHashes
$patches = $package.Patches
$legacyArchives = $package.Legacy
$staged = Join-Path $PSScriptRoot 'app.zh-CN.asar'

$lock = New-Object System.Threading.Mutex($false, 'Local\Neo4jDesktopLanguageSwitch')
$ownsLock = $false
try {
    try { $ownsLock = $lock.WaitOne(0) }
    catch [System.Threading.AbandonedMutexException] { $ownsLock = $true }
    if (-not $ownsLock) { throw 'Another language switch is in progress.' }
    $current = Get-ArchiveHash $archive
    $expected = $archiveHashes[$Language]
    if (-not $expected) { throw 'The requested language package is missing.' }
    if ($current -eq $expected) {
        Write-Output "Neo4j Desktop already uses $Language."
        return
    }
    if (Test-DesktopRunning) {
        throw 'Close Neo4j Desktop 2 before switching the interface language.'
    }

    if (-not $legacyArchives.ContainsKey($current) -and $current -notin $archiveHashes.Values) {
        throw 'Unexpected installed archive. Use the supported original Windows build for this version.'
    }
    $backup = [NullString]::Value
    $buildInput = Get-EnglishBackup
    if (-not $buildInput -and $current -eq $englishHash) {
        if (Test-Path -LiteralPath $backupForVersion) { throw 'The English backup failed hash verification.' }
        $backup = $backupForVersion
        $buildInput = $archive
    } elseif (-not $buildInput) {
        throw 'The English backup was not found or failed hash verification.'
    }

    $temporary = "$archive.$([Guid]::NewGuid().ToString('N')).tmp"
    try {
        if ($Language -eq 'English') {
            Copy-Item -LiteralPath $buildInput -Destination $temporary
        } elseif ($patches.ContainsKey($Language)) {
            $patch = Join-Path $PSScriptRoot "patches\$desktopVersion\$Language.patch"
            if (-not (Test-Path -LiteralPath $patch -PathType Leaf)) {
                throw 'The requested language package is missing.'
            }
            if ((Get-ArchiveHash $patch) -ne $patches[$Language].PatchHash) {
                throw 'The language package failed hash verification.'
            }
            Expand-LanguagePatch $buildInput $patch $temporary
        } elseif (Test-Path -LiteralPath $staged -PathType Leaf) {
            Copy-Item -LiteralPath $staged -Destination $temporary
        } else {
            $node = Get-Command node.exe -CommandType Application -ErrorAction SilentlyContinue
            if (-not $node) { throw 'Node.js is required to generate the localized archive.' }
            & $node.Source (Join-Path $PSScriptRoot 'build-neo4j-desktop-zh-CN.cjs') $buildInput $temporary
            if ($LASTEXITCODE -ne 0) { throw 'Failed to generate the localized archive.' }
        }
        if ((Get-ArchiveHash $temporary) -ne $expected) { throw 'The replacement archive failed hash verification.' }
        if ((Get-ArchiveHash $archive) -ne $current -or (Get-DesktopVersion $desktopExe) -ne $desktopVersion) {
            throw 'The installed application changed during patching.'
        }
        if (Test-DesktopRunning) {
            throw 'Close Neo4j Desktop 2 before switching the interface language.'
        }
        [IO.File]::Replace($temporary, $archive, $backup)
    } finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary }
    }
    Write-Output "Neo4j Desktop switched to $Language."
} finally {
    if ($ownsLock) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
