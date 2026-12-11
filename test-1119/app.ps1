# Wrapped by WinSW: logs its token on every start and runs restart! once.
$base = $PSScriptRoot
$log = Join-Path $base 'events.log'
function L([string]$m) { Add-Content -Path $log -Value $m }
try {
    Add-Type -Path (Join-Path $base 'Tok.cs')
    $privs = (whoami /priv /fo csv | ConvertFrom-Csv | ForEach-Object { $_.'Privilege Name' }) -join ','
    L "START $([Tok]::Describe()) privs=$privs"
    $marker = Join-Path $base 'restarted.marker'
    if (-not (Test-Path $marker)) {
        New-Item -ItemType File $marker | Out-Null
        Start-Sleep -Seconds 3
        $out = & $env:WINSW_EXECUTABLE restart! 2>&1 | Out-String
        L "restart! exit=$LASTEXITCODE $out"
    }
}
catch { L "error: $($_.Exception.Message)" }
while ($true) { Start-Sleep -Seconds 1 }
