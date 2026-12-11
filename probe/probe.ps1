# Runs as the process wrapped by WinSW. Reports its own token, optionally changes it,
# then starts a child process and reports the child's token.
$base = $PSScriptRoot
$log = Join-Path $base 'result.txt'
$mode = (Get-Content (Join-Path $base 'mode.txt') -Raw).Trim()
function L([string]$m) { Add-Content -Path $log -Value $m }
function Privs { (whoami /priv /fo csv | ConvertFrom-Csv | ForEach-Object { $_.'Privilege Name' }) -join ',' }

try {
    Add-Type -Path (Join-Path $base 'Tok.cs')
    L "mode: $mode"
    L "self before: $([Tok]::Describe()) privs=$(Privs)"

    if ($mode -eq 'lower') {
        [Tok]::LowerIntegrity('S-1-16-8192')
    }
    elseif ($mode -eq 'removeprivs') {
        foreach ($p in (whoami /priv /fo csv | ConvertFrom-Csv | ForEach-Object { $_.'Privilege Name' })) {
            if ($p -ne 'SeChangeNotifyPrivilege') {
                try { [Tok]::RemovePrivilege($p) } catch { L "remove $p failed: $($_.Exception.Message)" }
            }
        }
    }

    L "self after: $([Tok]::Describe()) privs=$(Privs)"
    $tok = Join-Path $base 'Tok.cs'
    $child = powershell.exe -NoProfile -Command "Add-Type -Path '$tok'; [Tok]::Describe(); (whoami /priv /fo csv | ConvertFrom-Csv | ForEach-Object { `$_.'Privilege Name' }) -join ','"
    L "child: $($child -join ' privs=')"

    # Can the process still write a file in its own directory and query its service?
    Set-Content -Path (Join-Path $base 'write-test.txt') -Value 'ok'
    L "write in own directory: ok"
    L "sc query: $((sc.exe query $env:SERVICE_ID | Select-String STATE).Line.Trim())"
}
catch {
    L "error: $($_.Exception.Message)"
}
L 'done'
while ($true) { Start-Sleep -Seconds 1 }
