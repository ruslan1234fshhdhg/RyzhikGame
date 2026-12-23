param([string]$Godot = "C:\Godot\Godot_v4.8-stable_win64_console.exe")
$ErrorActionPreference = 'Stop'
Push-Location -LiteralPath $PSScriptRoot
try {
    $root = (Resolve-Path '..\AndroidCheck').Path
    $env:ANDROID_HOME = Join-Path $root 'Sdk'
    $env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
    $env:ANDROID_USER_HOME = Join-Path $root 'android-home'
    $env:TEMP = Join-Path $root 'temp'
    $env:TMP = $env:TEMP
    $apk = Join-Path $PSScriptRoot 'builds\Ryzhik.apk'
    & $Godot --headless --export-debug Android $apk
    if ($LASTEXITCODE) {throw 'Export failed'}
    $tools = Join-Path $env:ANDROID_HOME 'build-tools\36.1.0'
    & (Join-Path $tools 'apksigner.bat') verify --verbose $apk
    if ($LASTEXITCODE) {throw 'Signature verification failed'}
    & (Join-Path $tools 'zipalign.exe') -c -P 16 4 $apk
    if ($LASTEXITCODE) {throw 'Alignment check failed'}
    Get-FileHash $apk
} finally {
    Pop-Location
}
