$ErrorActionPreference = 'Continue'

# Downloads a released WinSW executable to $Dest.
# $Flavor: v2-x64, v2-net462, v3-x64
function Get-WinSW([string]$Flavor, [string]$Dest) {
    New-Item -ItemType Directory -Force (Split-Path $Dest) | Out-Null
    switch ($Flavor) {
        'v2-x64' { $tag = 'v2.14.2'; $asset = 'WinSW-x64.exe' }
        'v2-net462' { $tag = 'v2.14.2'; $asset = 'WinSW.NET462.exe' }
        'v3-x64' { $tag = 'v3.0.0-alpha.11'; $asset = 'WinSW-x64.exe' }
    }
    $tmp = Join-Path $env:RUNNER_TEMP ("dl-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $tmp | Out-Null
    gh release download $tag -R winsw/winsw -p $asset -D $tmp | Out-Null
    Copy-Item (Join-Path $tmp $asset) $Dest -Force
    Remove-Item -Recurse -Force $tmp
    "downloaded $tag/$asset -> $Dest"
}

function Show-Section([string]$Title) {
    ""
    "==== $Title"
}

# Prints the state of a service, its wrapper process and its child processes.
function Show-ServiceState([string]$Id) {
    $svc = Get-CimInstance Win32_Service -Filter "Name='$Id'"
    if (-not $svc) { "service ${Id}: not installed"; return }
    "service ${Id}: state=$($svc.State) exitCode=$($svc.ExitCode) serviceSpecificExitCode=$($svc.ServiceSpecificExitCode) pid=$($svc.ProcessId) displayName='$($svc.DisplayName)'"
    if ($svc.ProcessId) {
        Get-CimInstance Win32_Process -Filter "ParentProcessId=$($svc.ProcessId)" |
            ForEach-Object { "  child pid=$($_.ProcessId) $($_.Name)" }
    }
}

# Prints Application event log entries that mention a crash or the given source.
function Show-Events([datetime]$Since, [string[]]$Sources) {
    Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $Since } -ErrorAction SilentlyContinue |
        Where-Object { $Sources -contains $_.ProviderName -or $_.ProviderName -in '.NET Runtime', 'Application Error' } |
        Sort-Object TimeCreated |
        ForEach-Object { "[$($_.TimeCreated.ToString('HH:mm:ss'))] $($_.ProviderName) $($_.Id) $($_.LevelDisplayName): $(($_.Message -split "`r?`n" | Select-Object -First 12) -join ' | ')" }
}

function Show-File([string]$Path, [int]$Tail = 20) {
    if (Test-Path $Path) {
        "--- $Path ($((Get-Item $Path).Length) bytes)"
        Get-Content $Path -Tail $Tail
    }
    else {
        "--- $Path (missing)"
    }
}

# A wrapped program that writes one line every $DelayMs milliseconds, forever.
function New-LoopScript([string]$Path, [int]$DelayMs, [int]$Width = 60) {
    @"
`$i = 0
while (`$true) {
    `$i++
    [Console]::Out.WriteLine("line `$i `$([DateTime]::Now.ToString('HH:mm:ss.fff')) " + ('x' * $Width))
    [Console]::Out.Flush()
    Start-Sleep -Milliseconds $DelayMs
}
"@ | Set-Content -Path $Path -Encoding ascii
}
