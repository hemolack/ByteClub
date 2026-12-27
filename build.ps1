param(
    [string]$GodotSteam = 'D:\GodotSteam'
)

$ErrorActionPreference = 'Stop'
$editor = Join-Path $GodotSteam 'godotsteam.461.editor.win64.console.exe'
$templates = Join-Path $GodotSteam 'steam_export_templates\win64'
$release = Get-ChildItem -LiteralPath $templates -Filter 'godotsteam.46?.template.win64.exe' |
    Sort-Object Name -Descending | Select-Object -First 1
if (-not $release) { throw "Missing GodotSteam 4.6.x Windows template in $templates" }

Push-Location $PSScriptRoot
try {
    New-Item -Path 'build' -ItemType Directory -Force | Out-Null
    Set-Content -LiteralPath 'build/.gdignore' -Value ''
    & $editor --headless --import
    if ($LASTEXITCODE) { throw 'Project import failed' }
    & $editor --headless --script tests/verify.gd
    if ($LASTEXITCODE) { throw 'Verification failed' }
    & $editor --headless --script tests/achievements.gd
    if ($LASTEXITCODE) { throw 'Achievement verification failed' }
    & $editor --headless --script tests/tactics.gd
    if ($LASTEXITCODE) { throw 'Tactics verification failed' }
    & $editor --headless --script tests/bot_workshop.gd
    if ($LASTEXITCODE) { throw 'Robot Workshop verification failed' }
    & $editor --headless --script tests/career.gd
    if ($LASTEXITCODE) { throw 'Career verification failed' }
    & $editor --headless --script tests/online.gd
    if ($LASTEXITCODE) { throw 'Multiplayer verification failed' }
    # Let Godot apply the project's icon and version metadata to the Steam
    # template. Keep the cached template outside the distributable folder.
    New-Item -Path '.godot/byte-club' -ItemType Directory -Force | Out-Null
    Copy-Item -LiteralPath $release.FullName -Destination '.godot/byte-club/windows-release.exe' -Force
    & $editor --headless --export-release "Windows Desktop" "build/ByteClub.exe"
    if ($LASTEXITCODE) { throw 'Windows export failed' }
    Copy-Item -LiteralPath (Join-Path $templates 'steam_api64.dll') -Destination 'build' -Force
    Write-Output "Built build/ByteClub.exe with $($release.Name)"
}
finally {
    Pop-Location
}
