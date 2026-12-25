param([string]$Godot = "C:\Godot\Godot_v4.8-stable_win64_console.exe", [switch]$Graphics, [switch]$Compare)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
function Invoke-RyzhikTest {
    param([string]$Name,[string[]]$Parameters,[string]$Marker)
    $log = "builds/$Name.log"
    & $Godot @Parameters *> $log
    $code = $LASTEXITCODE
    Get-Content -Encoding UTF8 $log | Select-Object -Last 3
    if ($code -or (Select-String -Path $log -Pattern 'ERROR:|SCRIPT ERROR|Assertion failed') -or
        ($Marker -and -not (Select-String -Path $log -SimpleMatch $Marker))) {
        throw "Failed: $Name ($log)"
    }
}
try {
    Invoke-RyzhikTest 'import' @('--headless','--import') ''
    Invoke-RyzhikTest 'rules' @('--headless','--quit-after','4','--script','tests/rules.gd') 'PASS rules'
    $simulation = @('--headless','--quit-after','4','--script','tests/simulate.gd')
    if ($Compare) {$simulation += @('--','--trace')}
    Invoke-RyzhikTest 'simulation' $simulation 'PASS 2000 games'
    if ($Compare) {
        node tests/compare.cjs
        if ($LASTEXITCODE) {throw 'Failed: compare.cjs'}
    }
    $jobs = foreach ($first in 1,26,51,76) {
        $last = $first + 24
        Start-Process -FilePath $Godot -WindowStyle Hidden -PassThru -WorkingDirectory $PWD -ArgumentList "--headless --quit-after 4 --script tests/campaign.gd -- 100 $first $last" -RedirectStandardOutput "builds/play$first.log" -RedirectStandardError "builds/play$first.err"
    }
    foreach ($job in $jobs) { $job.WaitForExit() }
    foreach ($first in 1,26,51,76) {
        if ((Select-String "ERROR|Assertion" "builds/play$first.err") -or
            -not (Select-String 'PASS campaign 2500 games' "builds/play$first.log")) {
            throw "Failed: campaign $first"
        }
        Get-Content "builds/play$first.log" -Tail 1
    }
    $scenes = @('--fixed-fps','12','--quit-after','6500','--script','tests/scenes.gd')
    Invoke-RyzhikTest 'scenes' (@('--headless') + $scenes) 'PASS all 100 levels'
    if ($Graphics) {
        Invoke-RyzhikTest 'graphics' (@('--audio-driver','Dummy') + $scenes) 'PASS all 100 levels'
        foreach ($size in @('390x844','405x720')) {
            Invoke-RyzhikTest "screens-$size" @('--resolution',$size,'--audio-driver','Dummy','--quit-after','3200','--script','tests/screens.gd') 'win ('
            $target = "builds/$size"
            New-Item -ItemType Directory -Force $target | Out-Null
            Get-ChildItem builds/*.png -File | Where-Object { $_.Name -notmatch '^(android_|Ryzhik-)' } | Copy-Item -Destination $target
        }
    }
} finally {
    Pop-Location
}
