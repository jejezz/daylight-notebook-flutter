# Windows: single-instance hand-off checks. See setup.py for how to build the exe.
param([Parameter(Mandatory)] [string] $Exe)

$path = (Resolve-Path $Exe).Path
$name = [System.IO.Path]::GetFileNameWithoutExtension($path)
$log = Join-Path ([System.IO.Path]::GetTempPath()) "si_spike_$PID.log"
$env:SPIKE_LOG = $log
Remove-Item $log -ErrorAction SilentlyContinue

function Read-Log { if (Test-Path $log) { Get-Content $log -Encoding utf8 | ForEach-Object { $_ | ConvertFrom-Json } } }
function Wait-ForPath([string] $wanted, [int] $timeoutMs = 10000) {
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    while ($watch.ElapsedMilliseconds -lt $timeoutMs) {
        if (@(Read-Log | Where-Object { $_.paths -contains $wanted }).Count) { return $true }
        Start-Sleep -Milliseconds 5
    }
    $false
}
function Now-Ms { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
function Stop-All { Get-Process $name -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Milliseconds 700 }

Stop-All
"== 1. first instance receives its own arguments"
$first = Start-Process $path -ArgumentList '"C:\temp\first file.txt"' -PassThru
"received: $(Wait-ForPath 'C:\temp\first file.txt')"
Start-Sleep -Seconds 2

"== 2. hand-off to a running instance (non-ASCII path with spaces), 10 times"
$latency = @(); $exit = @()
foreach ($i in 1..10) {
    $wanted = "C:\temp\한글 폴더\문서 $i.txt"
    $start = Now-Ms
    $second = Start-Process $path -ArgumentList "`"$wanted`"" -PassThru
    $second.WaitForExit(10000) | Out-Null
    $exit += (Now-Ms) - $start
    if (-not (Wait-ForPath $wanted)) { "LOST: $wanted"; continue }
    $entry = Read-Log | Where-Object { $_.paths -contains $wanted } | Select-Object -First 1
    $latency += $entry.at - $start
    if ($entry.pid -ne $first.Id) { "delivered to the wrong process $($entry.pid)" }
    Start-Sleep -Milliseconds 200
}
$sorted = $latency | Sort-Object
"launch → Dart receives the path (ms): min $($sorted[0]) median $($sorted[[int]($sorted.Count/2)]) max $($sorted[-1])  (n=$($sorted.Count))"
"second process lifetime (ms): max $(($exit | Measure-Object -Maximum).Maximum)"
"running processes: $(@(Get-Process $name).Count)"

"== 3. 20 launches at once while running (Explorer multi-select)"
$burst = 1..20 | ForEach-Object { "C:\temp\burst $_.txt" }
foreach ($p in $burst) { Start-Process $path -ArgumentList "`"$p`"" }
Start-Sleep -Seconds 4
$got = @(Read-Log | ForEach-Object { $_.paths })
"delivered $(@($burst | Where-Object { $got -contains $_ }).Count)/20, processes $(@(Get-Process $name).Count)"

"== 4. 20 launches at once with nothing running"
Stop-All; Remove-Item $log -ErrorAction SilentlyContinue
foreach ($p in $burst) { Start-Process $path -ArgumentList "`"$p`"" }
Start-Sleep -Seconds 6
$got = @(Read-Log | ForEach-Object { $_.paths })
"delivered $(@($burst | Where-Object { $got -contains $_ }).Count)/20, processes $(@(Get-Process $name).Count)"

Stop-All
Remove-Item $log -ErrorAction SilentlyContinue
