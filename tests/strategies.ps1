param([int]$Count=3, [switch]$Paired, [string]$Godot="C:\Godot\Godot_v4.8-stable_win64_console.exe")
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $suffix = ''
    if ($Paired) {
        $suffix = ' paired'
        New-Item -ItemType Directory -Force builds/compare092 | Out-Null
        foreach ($name in 'game','bloom_move') {
            $source = git show "0cf46c3:systems/$name.gd"
            if ($LASTEXITCODE) {throw 'Missing baseline 0cf46c3'}
            $source.Replace('res://systems/bloom_move.gd','res://builds/compare092/bloom_move.gd') | Set-Content -Encoding UTF8 "builds/compare092/$name.gd"
        }
    }
    $jobs = foreach ($first in 1,26,51,76) {
        $last = $first + 24
        Start-Process -WindowStyle Hidden -FilePath $Godot -PassThru -WorkingDirectory $PWD -ArgumentList "--headless --quit-after 4 --script tests/strategies.gd -- $Count $first $last$suffix" -RedirectStandardOutput "builds/strategies_$first.log" -RedirectStandardError "builds/strategies_$first.err"
    }
    foreach ($job in $jobs) { $job.WaitForExit() }
    foreach ($first in 1,26,51,76) {
        Get-Content "builds/strategies_$first.log" -Tail 5
        if ((Select-String 'ERROR|Assertion' "builds/strategies_$first.err") -or -not (Select-String 'PASS strategies' "builds/strategies_$first.log")) {throw "Failed at $first"}
    }
} finally {
    Pop-Location
}
