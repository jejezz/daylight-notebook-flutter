# Windows: time from process start until the main window is visible, and memory a few seconds later.
# The window is shown only after the first Flutter frame (conventions/window-placement.md §5).
#   pwsh tool/spikes/perf/startup.ps1 -Exe build/windows/x64/runner/Release/daylight_notebook.exe
param(
    [Parameter(Mandatory)] [string] $Exe,
    [int] $Runs = 5,
    [int] $SettleSeconds = 4
)

$path = (Resolve-Path $Exe).Path
$results = foreach ($run in 1..$Runs) {
    $watch = [System.Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath $path -PassThru
    while ($true) {
        $process.Refresh()
        if ($process.MainWindowHandle -ne 0) { break }
        if ($process.HasExited -or $watch.Elapsed.TotalSeconds -gt 30) { throw "window did not appear" }
        Start-Sleep -Milliseconds 5
    }
    $visibleMs = [int]$watch.Elapsed.TotalMilliseconds
    Start-Sleep -Seconds $SettleSeconds
    $process.Refresh()
    [pscustomobject]@{
        Run          = $run
        WindowMs     = $visibleMs
        WorkingSetMB = [math]::Round($process.WorkingSet64 / 1MB, 1)
        PrivateMB    = [math]::Round($process.PrivateMemorySize64 / 1MB, 1)
    }
    $process.CloseMainWindow() | Out-Null
    if (-not $process.WaitForExit(10000)) { $process.Kill() }
    Start-Sleep -Seconds 1
}
$results | Format-Table -AutoSize
