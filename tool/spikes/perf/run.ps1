# Windows: run every editor performance scenario, one process each.
#   flutter build windows --release -t tool/spikes/perf/perf_main.dart
#   pwsh tool/spikes/perf/run.ps1
# The probe window opens and closes by itself; keep it unobstructed while it runs.
# Afterwards rebuild the app itself: flutter build windows --release
param(
    [string] $Exe = "build/windows/x64/runner/Release/daylight_notebook.exe",
    [string] $OutDir = "build/perf",
    [string[]] $Scenarios = @(
        "1:code:full", "5:code:full", "10:code:full", "50:code:full",
        "1:code:plain", "5:code:plain", "10:code:plain", "50:code:plain", "100:code:plain",
        "2:code:full", "10:code:plain:wrap=1",
        "1:longline:plain", "5:longline:plain",
        "1:longline:plain:maxline=10000", "5:longline:plain:maxline=10000"
    ),
    [int] $TimeoutSeconds = 240
)

$path = (Resolve-Path $Exe).Path
New-Item -ItemType Directory -Force $OutDir | Out-Null
$outRoot = (Resolve-Path $OutDir).Path

foreach ($scenario in $Scenarios) {
    $size, $shape, $mode, $extra = $scenario.Split(":")
    $suffix = if ($extra) { "-" + ($extra -replace "[=,]", "") } else { "" }
    $arguments = @("--size=$size", "--shape=$shape", "--mode=$mode")
    if ($extra) { $arguments += $extra.Split(",") | ForEach-Object { "--$_" } }
    $out = Join-Path $outRoot "$shape-$mode-${size}mb$suffix.json"
    Remove-Item $out, "$out.error" -ErrorAction SilentlyContinue
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath $path -PassThru -ArgumentList (@("--out=$out") + $arguments)
    $finished = $process.WaitForExit($TimeoutSeconds * 1000)
    if (-not $finished) { $process.Kill() }
    $seconds = [int]$watch.Elapsed.TotalSeconds
    $note = if (-not $finished) { "TIMEOUT" } elseif ($process.ExitCode -ne 0) { "exit $($process.ExitCode)" } else { "ok" }
    "== $scenario  $note  ${seconds}s"
    if (Test-Path $out) { Get-Content $out -Raw }
    if (Test-Path "$out.error") { Get-Content "$out.error" -TotalCount 15 }
}
