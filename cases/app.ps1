# Wrapped test application. Writes a line to stdout and stderr every 50 ms.
# If restarts.txt exists, it holds the number of self-restarts still to do:
# the app then runs "restart!" through WinSW 4 seconds after it starts.
$base = $PSScriptRoot
$events = Join-Path $base 'events.log'
function L([string]$m) { Add-Content -Path $events -Value ('{0:HH:mm:ss.fff} {1}' -f (Get-Date), $m) }
L "START pid=$PID"

$restarts = Join-Path $base 'restarts.txt'
$restartAt = $null
if (Test-Path $restarts) {
    $left = [int](Get-Content $restarts -Raw)
    if ($left -gt 0) {
        Set-Content $restarts ($left - 1)
        $restartAt = (Get-Date).AddSeconds(4)
    }
}

$i = 0
while ($true) {
    $i++
    [Console]::Out.WriteLine(('out {0} {1:HH:mm:ss.fff} ' -f $i, (Get-Date)) + ('x' * 100))
    [Console]::Error.WriteLine(('err {0} {1:HH:mm:ss.fff} ' -f $i, (Get-Date)) + ('y' * 100))
    if ($restartAt -and (Get-Date) -gt $restartAt) {
        $restartAt = $null
        L "RESTART"
        $out = & $env:WINSW_EXECUTABLE 'restart!' 2>&1 | Out-String
        L "RESTART EXIT $LASTEXITCODE $out"
    }
    Start-Sleep -Milliseconds 50
}
