param([ValidateSet("refill","campaign","record")][string]$Task,
    [ValidateRange(1,1000)][int]$Count=100, [ValidateRange(1,12)][int]$Workers=6,
    [string]$Godot="C:\Godot\Godot_v4.8-stable_win64_console.exe")
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $jobs = foreach ($i in 1..$Workers) {
        $base = "$Task-v4-$i"
        Start-Process -FilePath $Godot -WindowStyle Hidden -PassThru -WorkingDirectory $PWD -ArgumentList "--headless --quit-after 4 --script tests/$($Task)_v4.gd -- $Count $i $Workers $base" -RedirectStandardOutput "builds/$base.log" -RedirectStandardError "builds/$base.err"
    }
    foreach ($job in $jobs) { $job.WaitForExit() }
    foreach ($i in 1..$Workers) {
        $base = "$Task-v4-$i"
        if ((Select-String 'ERROR|Assertion' "builds/$base.err") -or
            -not (Select-String "PASS $Task" "builds/$base.log")) {throw "Failed $base"}
    }
    Write-Output "PASS $Task $Count $Workers"
} finally { Pop-Location }
