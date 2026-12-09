param(
    [ValidateSet('Chinese', 'English', 'Russian', 'French', 'German', 'Japanese')]
    [string] $Language = 'Chinese',
    [string] $InstallDir,
    [switch] $Status
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
if (-not $InstallDir) {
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
    $validLocations = @($locations | Where-Object {
        $_ -and
        (Test-Path -LiteralPath (Join-Path $_ 'Neo4j Desktop 2.exe') -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $_ 'resources\app.asar') -PathType Leaf)
    } | ForEach-Object { (Get-Item -LiteralPath $_).FullName } | Select-Object -Unique)
    if ($validLocations.Count -ne 1) {
        throw 'Could not identify one Neo4j Desktop 2 installation. Specify its directory with -InstallDir.'
    }
    $InstallDir = $validLocations[0]
}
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
$original = "$archive.en-US.bak"
$staged = Join-Path $PSScriptRoot 'app.zh-CN.asar'
$englishHash = '201a21870b41fcccf5ad6acb14bd1a74adacbad3f0fd743af87231835c800ac7'
$chineseHash = '3f476bfd67eff28014b13fa58de0ad543162d27c5f6727f2bea749beccc879fe'
$legacyArchives = @{
    'a37d4bde2d4848a95ab5ab165928e439081e2817eac81fc19d9adefbf6bd9749' = 'ChineseLegacy'
    '6252f9afef8471f5dedbc29939ab7162d6b2881be2e6b038b9c3db5799a692f2' = 'ChineseLegacy'
    '6fbcafaed76fcd66999c4769f3251a08f208be5060e35c45f557e7f3248b5612' = 'Russian'
    'b05fc463bdb14116d46655768fcfb51e35d82eb0b8fed33f462f4ba9ae52ea1f' = 'French'
    '45fc9e08205ed8f5ac621882352f3793d2ca4aa23c596bdab3c75a599f395bbf' = 'German'
    'b2e298de12b4b207ee8474e57eb306c8dcc7e9b77ebe59747fab525da3b98129' = 'Japanese'
}
$patchManifest = Join-Path $PSScriptRoot 'LanguagePatches.json'
$patches = @{}
$archiveHashes = @{ English = $englishHash; Chinese = $chineseHash }
if (Test-Path -LiteralPath $patchManifest -PathType Leaf) {
    $manifest = Get-Content -LiteralPath $patchManifest -Raw | ConvertFrom-Json
    foreach ($name in @('Chinese', 'Russian', 'French', 'German', 'Japanese')) {
        $entry = $manifest.$name
        if ($entry.ArchiveHash -notmatch '^[0-9a-f]{64}$' -or $entry.PatchHash -notmatch '^[0-9a-f]{64}$') {
            throw 'The language package manifest is invalid.'
        }
        $patches[$name] = $entry
        $archiveHashes[$name] = $entry.ArchiveHash
    }
}

function Get-ArchiveHash([string] $Path) {
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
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
    $current = Get-ArchiveHash $archive
    $currentLanguage = if ($legacyArchives.ContainsKey($current)) { $legacyArchives[$current] } else { 'Unknown' }
    foreach ($name in $archiveHashes.Keys) {
        if ($archiveHashes[$name] -eq $current) { $currentLanguage = $name; break }
    }
    [pscustomobject]@{
        InstallDir = $InstallDir
        Language = $currentLanguage
        IsLegacy = $legacyArchives.ContainsKey($current)
        EnglishBackupExists = (Test-Path -LiteralPath $original -PathType Leaf)
    } | ConvertTo-Json -Compress
    return
}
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
        throw 'Unexpected installed archive. Use the original Neo4j Desktop 2.3.2 Windows build.'
    }
    $backup = [NullString]::Value
    if (Test-Path -LiteralPath $original -PathType Leaf) {
        if ((Get-ArchiveHash $original) -ne $englishHash) { throw 'The English backup failed hash verification.' }
        $buildInput = $original
    } elseif ($current -eq $englishHash) {
        $backup = $original
        $buildInput = $archive
    } else {
        throw 'The English backup was not found.'
    }

    $temporary = "$archive.$([Guid]::NewGuid().ToString('N')).tmp"
    try {
        if ($Language -eq 'English') {
            Copy-Item -LiteralPath $buildInput -Destination $temporary
        } elseif ($patches.ContainsKey($Language)) {
            $patch = Join-Path $PSScriptRoot "patches\$Language.patch"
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
        if ((Get-ArchiveHash $archive) -ne $current) { throw 'The installed archive changed during patching.' }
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
