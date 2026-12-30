param([string]$Godot = "C:\Godot\Godot_v4.8-stable_win64_console.exe",
      [ValidateRange(1,10000)][int]$Count=100, [ValidateRange(1,16)][int]$Workers=6)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $jobs = foreach ($first in 1..$Workers) {
        Start-Process -FilePath $Godot -WindowStyle Hidden -PassThru -WorkingDirectory $PWD -ArgumentList "--headless --quit-after 4 --script tests/compare_v3.gd -- $Count $first $Workers 100 v3-$first" -RedirectStandardOutput "builds/v3-$first.log" -RedirectStandardError "builds/v3-$first.err"
    }
    foreach ($job in $jobs) { $job.WaitForExit() }
    foreach ($first in 1..$Workers) {
        if ((Select-String 'ERROR|Assertion' "builds/v3-$first.err") -or
            -not (Select-String 'PASS comparison' "builds/v3-$first.log")) {
            throw "Failed shard $first"
        }
    }
    python -X utf8 tests/report_v3.py $Count $Workers
    if ($LASTEXITCODE) {throw 'Failed report'}
} finally {
    Pop-Location
}
