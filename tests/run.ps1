param([string]$Godot = "C:\Godot\Godot_v4.8-stable_win64_console.exe", [switch]$Graphics, [switch]$Compare, [switch]$LegacyTargets, [int]$SimulationCount=3, [switch]$Paired)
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
    Invoke-RyzhikTest 'openings' @('--headless','--quit-after','4','--script','tests/openings.gd') 'PASS openings 4000'
    Invoke-RyzhikTest 'verify_v2' @('--headless','--quit-after','4','--script','tests/verify_v2.gd') 'PASS 100 pure solutions'
    Invoke-RyzhikTest 'core_v2' @('--headless','--quit-after','4','--script','tests/core_v2.gd') 'PASS core v2 checks'
    Invoke-RyzhikTest 'player_turn' @('--headless','--quit-after','4','--script','tests/player_turn.gd') 'PASS player turn'
    Invoke-RyzhikTest 'core_v3' @('--headless','--quit-after','4','--script','tests/core_v3.gd') 'PASS v3 100 levels'
    Invoke-RyzhikTest 'preview_v3' @('--headless','--fixed-fps','30','--quit-after','300','--script','tests/preview_v3.gd') 'PASS drag A B A'
    Invoke-RyzhikTest 'controls_v4' @('--headless','--quit-after','4','--script','tests/controls_v4.gd') 'PASS controls V3 V4'
    Invoke-RyzhikTest 'core_v4' @('--headless','--quit-after','4','--script','tests/core_v4.gd') 'PASS v4 ratings'
    Invoke-RyzhikTest 'core_v6' @('--headless','--quit-after','4','--script','tests/core_v6.gd') 'PASS V6 core'
    Invoke-RyzhikTest 'authored_v5' @('--headless','--quit-after','4','--script','tests/authored_v5.gd') 'PASS V5 authored saves and modes'
    Invoke-RyzhikTest 'editor_v5' @('--headless','--resolution','1280x820','--quit-after','80','--script','tests/editor_v5.gd') 'PASS editor V5'
    Invoke-RyzhikTest 'legacy_v5' @('--headless','--quit-after','4','--script','tests/legacy_v5.gd') 'PASS V4 comparison'
    Invoke-RyzhikTest 'preview_v4' @('--headless','--fixed-fps','30','--quit-after','500','--script','tests/preview_v4.gd') 'PASS V4 preview'
    Invoke-RyzhikTest 'replay' @('--headless','--quit-after','4','--script','tests/replay.gd','--','res://builds/check-move.json') 'PASS replay'
    Invoke-RyzhikTest 'debug_v2' @('--headless','--fixed-fps','30','--quit-after','1500','--script','tests/debug_v2.gd') 'PASS sandbox playback'
    if ($LegacyTargets) {
        Invoke-RyzhikTest 'verify_stars' @('--headless','--quit-after','4','--script','tests/verify_stars.gd') 'PASS 100 three-star replays'
    }
    $simulation = @('--headless','--quit-after','4','--script','tests/simulate.gd')
    if ($Compare) {$simulation += @('--','--trace')}
    Invoke-RyzhikTest 'simulation' $simulation 'PASS 2000 games'
    if ($Compare) {
        node tests/compare.cjs
        if ($LASTEXITCODE) {throw 'Failed: compare.cjs'}
    }
    # V2 tests each strategy on the same starts. Old difficulty bands are a separate historical check.
    & "$PSScriptRoot/strategies.ps1" -Godot $Godot -Count $SimulationCount -Paired:$Paired
    if ($LegacyTargets) {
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
        # Results per difficulty, 100 independent first attempts per level.
        $counts = @(0,0,0)
        $wins = @(0,0,0)
        $low = @(85,48,15)
        $high = @(95,55,20)
        $expected = @(70,20,10)
        $seen = @{}
        foreach ($first in 1,26,51,76) {
            foreach ($row in Get-Content "builds/play$first.log") {
                if ($row -notmatch '^L ') {continue}
                $fields = $row -split '\s+'
                $id = [int]$fields[1]
                $tier = [int]$fields[10]
                if ($fields.Count -ne 11 -or $id -lt 1 -or $id -gt 100 -or $seen.ContainsKey($id) -or $tier -notin 0,1,2) {throw "Invalid balance log: $row"}
                $seen[$id] = $true
                $counts[$tier]++
                $wins[$tier] += [int]$fields[2]
            }
        }
        foreach ($tier in 0..2) {
            if ($counts[$tier] -ne $expected[$tier] -or $wins[$tier] -lt ($low[$tier]*$counts[$tier]) -or $wins[$tier] -gt ($high[$tier]*$counts[$tier])) {
                throw "Check difficulty $tier - $($wins[$tier]) wins in $($counts[$tier]) levels"
            }
        }
        $total = ($wins | Measure-Object -Sum).Sum
        if ($total -lt 7000 -or $total -gt 8500) {throw "Check total wins: $total"}
        Write-Output "PASS balance $total/10000, tiers $wins"
        if ($Compare) {
            # Replay real profiles in order, preserving streak bonuses and retry help.
            $journeys = foreach ($first in 101,131,161,191) {
                Start-Process -FilePath $Godot -WindowStyle Hidden -PassThru -WorkingDirectory $PWD -ArgumentList "--headless --quit-after 4 --script tests/journey.gd -- $first 26 2500" -RedirectStandardOutput "builds/curve$first.log" -RedirectStandardError "builds/curve$first.err"
            }
            foreach ($job in $journeys) {
                $job.WaitForExit()
                if ($job.ExitCode) {throw 'Failed: tests/journey.gd'}
            }
            node tests/curve.cjs
            if ($LASTEXITCODE) {throw 'Failed: tests/curve.cjs'}
        }
    }
    $scenes = @('--fixed-fps','12','--quit-after','6500','--script','tests/scenes.gd')
    Invoke-RyzhikTest 'scenes' (@('--headless') + $scenes) 'PASS all 100 levels'
    if ($Graphics) {
        Invoke-RyzhikTest 'workshop_v5' @('--resolution','1280x820','--audio-driver','Dummy','--fixed-fps','30','--quit-after','120','--script','tests/editor_v5.gd') 'PASS editor V5'
        Invoke-RyzhikTest 'screens_v6' @('--resolution','540x960','--audio-driver','Dummy','--fixed-fps','30','--quit-after','2000','--script','tests/screens_v6.gd') 'PASS V6 switch, skip and scenes'
        Invoke-RyzhikTest 'screens_v5' @('--resolution','540x960','--audio-driver','Dummy','--fixed-fps','30','--quit-after','2200','--script','tests/screens_v5.gd') 'PASS V5 windows'
        Invoke-RyzhikTest 'forecast' @('--resolution','405x720','--audio-driver','Dummy','--fixed-fps','30','--quit-after','300','--script','tests/preview_v3.gd') 'PASS drag A B A'
        Invoke-RyzhikTest 'rating_v4' @('--resolution','405x720','--audio-driver','Dummy','--fixed-fps','30','--quit-after','500','--script','tests/preview_v4.gd') 'PASS V4 preview'
        Invoke-RyzhikTest 'graphics' (@('--audio-driver','Dummy') + $scenes) 'PASS all 100 levels'
        foreach ($size in @('390x844','405x720')) {
            Invoke-RyzhikTest "screens-$size" @('--resolution',$size,'--audio-driver','Dummy','--fixed-fps','30','--quit-after','3200','--script','tests/screens.gd') 'end ('
            $target = "builds/$size"
            New-Item -ItemType Directory -Force $target | Out-Null
            Get-ChildItem builds/*.png -File | Where-Object { $_.Name -notmatch '^(android_|Ryzhik-)' } | Copy-Item -Destination $target
        }
    }
} finally {
    Pop-Location
}
