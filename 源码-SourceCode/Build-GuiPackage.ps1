param(
    [Parameter(Mandatory)]
    [string[]] $OriginalArchive,
    [string] $Output = (Join-Path $PSScriptRoot 'Neo4j-Desktop-Windows-x64-Language-Switcher-v1.2.0.zip'),
    [string] $ExecutableOutput
)

$ErrorActionPreference = 'Stop'
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$node = (Get-Command node.exe -CommandType Application).Source
$originals = @(Resolve-Path -LiteralPath $OriginalArchive | ForEach-Object ProviderPath)
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([IO.Path]::DirectorySeparatorChar)

$stage = Join-Path $tempRoot ('neo4j-language-gui-' + [Guid]::NewGuid().ToString('N'))
$embeddedAssets = "$stage.zip"
$outputPath = [IO.Path]::GetFullPath($Output)
if (-not $ExecutableOutput) {
    $ExecutableOutput = Join-Path ([IO.Path]::GetDirectoryName($outputPath)) 'Neo4jDesktopLanguageSwitcher-v1.2.0.exe'
}
$exePath = [IO.Path]::GetFullPath($ExecutableOutput)
if ($outputPath -eq $exePath) { throw 'The ZIP and executable must use different output paths.' }
$temporaryArchive = $outputPath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
$temporaryExe = $exePath + '.' + [Guid]::NewGuid().ToString('N') + '.tmp'
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    $buildArgs = @((Join-Path $PSScriptRoot 'build-language-patches.cjs'), $originals[0], $stage) +
        @($originals | Select-Object -Skip 1)
    & $node @buildArgs
    if ($LASTEXITCODE -ne 0) { throw 'Failed to build the language resources.' }
    Copy-Item -LiteralPath @(
        (Join-Path $PSScriptRoot 'Switch-Neo4jDesktopLanguage.ps1')
        (Join-Path $PSScriptRoot 'DesktopVersions.json')
    ) -Destination $stage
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
    $resolved = (Resolve-Path -LiteralPath $stage).ProviderPath
    if ($resolved -eq $stage -and [IO.Path]::GetDirectoryName($resolved) -eq $tempRoot) {
        Remove-Item -LiteralPath $resolved -Recurse
    }
    foreach ($temporary in @($temporaryArchive, $temporaryExe, $embeddedAssets)) {
        if (Test-Path -LiteralPath $temporary -PathType Leaf) { Remove-Item -LiteralPath $temporary }
    }
}
