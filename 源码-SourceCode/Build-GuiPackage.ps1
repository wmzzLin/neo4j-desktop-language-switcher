param(
    [Parameter(Mandatory)]
    [string] $OriginalArchive,
    [string] $Output = (Join-Path $PSScriptRoot 'Neo4j-Desktop-2.3.2-Windows-x64-Language-Switcher-v1.1.0.zip'),
    [string] $ExecutableOutput
)

$ErrorActionPreference = 'Stop'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$node = (Get-Command node.exe -CommandType Application).Source
$original = (Resolve-Path -LiteralPath $OriginalArchive).ProviderPath

$stage = Join-Path ([IO.Path]::GetTempPath()) ('neo4j-language-gui-' + [Guid]::NewGuid().ToString('N'))
$embeddedAssets = "$stage.zip"
$outputPath = [IO.Path]::GetFullPath($Output)
if (-not $ExecutableOutput) {
    $ExecutableOutput = Join-Path ([IO.Path]::GetDirectoryName($outputPath)) 'Neo4jDesktopLanguageSwitcher-v1.1.0.exe'
}
$exePath = [IO.Path]::GetFullPath($ExecutableOutput)
if ($outputPath -eq $exePath) { throw 'The ZIP and executable must use different output paths.' }
$temporaryArchive = $outputPath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
$temporaryExe = $exePath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    & $node (Join-Path $PSScriptRoot 'build-language-patches.cjs') $original $stage
    if ($LASTEXITCODE -ne 0) { throw 'Failed to build the language resources.' }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Switch-Neo4jDesktopLanguage.ps1') -Destination $stage
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($stage, $embeddedAssets, [IO.Compression.CompressionLevel]::Optimal, $false)
    $executable = Join-Path $stage 'Neo4jDesktopLanguageSwitcher.exe'
    $compilerArgs = @(
        '/nologo', '/target:winexe', '/platform:x64', '/optimize+', '/codepage:65001',
        "/out:$executable", '/reference:System.Windows.Forms.dll', '/reference:System.Drawing.dll',
        '/reference:System.Runtime.Serialization.dll', '/reference:System.IO.Compression.dll',
        ('/resource:' + (Join-Path $PSScriptRoot 'GuiStrings.tsv') + ',GuiStrings.tsv'),
        ('/resource:' + $embeddedAssets + ',LanguageAssets.zip'),
        (Join-Path $PSScriptRoot 'Neo4jLanguageSwitcher.cs'),
        (Join-Path $PSScriptRoot 'LanguageSwitcherForm.cs')
    )
    & $compiler @compilerArgs
    if ($LASTEXITCODE -ne 0) { throw 'Failed to compile the language switcher.' }
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'README-GUI.zh-CN.txt') -Destination (Join-Path $stage 'README.txt')
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'CHANGELOG.zh-CN.txt') -Destination $stage
    [IO.Compression.ZipFile]::CreateFromDirectory($stage, $temporaryArchive, [IO.Compression.CompressionLevel]::Optimal, $false)
    Copy-Item -LiteralPath $executable -Destination $temporaryExe
    if ([IO.File]::Exists($outputPath)) {
        Move-Item -LiteralPath $temporaryArchive -Destination $outputPath -Force
    } else {
        [IO.File]::Move($temporaryArchive, $outputPath)
    }
    Move-Item -LiteralPath $temporaryExe -Destination $exePath -Force
    Get-Item -LiteralPath $outputPath, $exePath
} finally {
    foreach ($name in @('Neo4jDesktopLanguageSwitcher.exe', 'LanguagePatches.json', 'Switch-Neo4jDesktopLanguage.ps1', 'README.txt', 'CHANGELOG.zh-CN.txt')) {
        $file = Join-Path $stage $name
        if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file }
    }
    $patches = Join-Path $stage 'patches'
    if (Test-Path -LiteralPath $patches -PathType Container) {
        foreach ($name in @('Chinese', 'Russian', 'French', 'German', 'Japanese')) {
            $patch = Join-Path $patches ($name + '.patch')
            if (Test-Path -LiteralPath $patch -PathType Leaf) { Remove-Item -LiteralPath $patch }
        }
        Remove-Item -LiteralPath $patches
    }
    Remove-Item -LiteralPath $stage
    foreach ($temporary in @($temporaryArchive, $temporaryExe, $embeddedAssets)) {
        if (Test-Path -LiteralPath $temporary -PathType Leaf) { Remove-Item -LiteralPath $temporary }
    }
}
