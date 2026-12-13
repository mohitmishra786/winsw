# Runs one log failure case against a WinSW executable and prints what happened.
param([Parameter(Mandatory)][string]$Case, [Parameter(Mandatory)][string]$Exe)
$ErrorActionPreference = 'Stop'

$id = "lc-$Case"
$dir = "C:\lc\$Case"
$logDir = $dir
$since = Get-Date

$modes = @{
    'append'            = '<log mode="append"/>'
    'reset'             = '<log mode="reset"/>'
    'roll'              = '<log mode="roll"/>'
    'roll-by-time'      = '<log mode="roll-by-time"><pattern>yyyyMMdd</pattern></log>'
    'roll-by-size'      = '<log mode="roll-by-size"><sizeThreshold>10240</sizeThreshold><keepFiles>3</keepFiles></log>'
    'roll-by-size-time' = '<log mode="roll-by-size-time"><sizeThreshold>10240</sizeThreshold><pattern>yyyyMMdd</pattern></log>'
}

function OutLogName([string]$mode) {
    if ($mode -eq 'roll-by-time') { "svc_$(Get-Date -Format yyyyMMdd).out.log" } else { 'svc.out.log' }
}

function Install([string]$logXml) {
    New-Item -ItemType Directory -Force $dir, $logDir | Out-Null
    Copy-Item $Exe "$dir\svc.exe"
    Copy-Item "$PSScriptRoot\app.ps1" $dir
    @"
<service>
  <id>$id</id>
  <name>$id</name>
  <description>log case $Case</description>
  <executable>powershell.exe</executable>
  <arguments>-NoProfile -ExecutionPolicy Bypass -File "%BASE%\app.ps1"</arguments>
  <logpath>$logDir</logpath>
  $logXml
</service>
"@ | Set-Content "$dir\svc.xml"
    & "$dir\svc.exe" install | Out-Host
}

function Start-Svc {
    $out = sc.exe start $id 2>&1 | Out-String
    Write-Host "sc start: $(($out -split "`n" | Where-Object { $_ -match 'STATE|FAILED|error' }) -join ' / ')"
}

function Hold([string[]]$paths, [int]$seconds) {
    Start-Process powershell.exe -WindowStyle Hidden -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$PSScriptRoot\hold.ps1", '-Seconds', $seconds, '-Path', ($paths -join ','))
    $deadline = (Get-Date).AddSeconds(20)
    while (-not (Test-Path "$($paths[0]).held")) {
        if ((Get-Date) -gt $deadline) { throw "lock not taken on $($paths[0])" }
        Start-Sleep -Milliseconds 200
    }
    Write-Host "locked for $seconds s: $($paths -join ', ')"
}

# Sizes from an open handle: the directory entry is not updated while WinSW keeps the file open.
function Size([string]$path) {
    try { $s = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite,Delete'); try { $s.Length } finally { $s.Dispose() } } catch { -1 }
}
function LogBytes {
    $sum = 0
    Get-ChildItem $logDir -Filter *.log -ErrorAction SilentlyContinue | Where-Object Name -notlike '*.wrapper.log' | ForEach-Object { $n = Size $_.FullName; if ($n -gt 0) { $sum += $n } }
    $sum
}
function OutErr {
    $o = Get-ChildItem $logDir -Filter *.out.log -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
    $e = Get-ChildItem $logDir -Filter *.err.log -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
    "out=$(if ($o) { Size $o.FullName }) err=$(if ($e) { Size $e.FullName })"
}

function Snapshot([string]$label) {
    $svc = Get-CimInstance Win32_Service -Filter "Name='$id'"
    $wrapper = @(Get-CimInstance Win32_Process -Filter "Name='svc.exe'" | Where-Object { $_.ExecutablePath -like "$dir\*" })
    $children = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like "*$dir\app.ps1*" })
    $b1 = LogBytes; Start-Sleep 3; $b2 = LogBytes
    $crash = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $since } -ErrorAction SilentlyContinue |
        Where-Object { $_.ProviderName -in '.NET Runtime', 'Application Error' -and $_.Message -like '*svc.exe*' })
    $logging = if ($b2 -gt $b1) { 'growing' } else { 'stalled' }
    Write-Host "RESULT $Case [$label] service=$($svc.State) wrapper=$($wrapper.Count) children=$($children.Count) logs=$logging ($b1 -> $b2 bytes; $(OutErr)) crashes=$($crash.Count)"
}

function Report {
    Write-Host '--- files'
    Get-ChildItem $logDir -ErrorAction SilentlyContinue | ForEach-Object { '{0,-45} {1,10} {2:HH:mm:ss}' -f $_.Name, (Size $_.FullName), $_.LastWriteTime } | Out-Host
    Write-Host '--- events'
    $all = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $since } -ErrorAction SilentlyContinue | Sort-Object TimeCreated)
    $all | Where-Object { $_.ProviderName -in '.NET Runtime', 'Application Error' -and $_.Message -like '*svc.exe*' } |
        ForEach-Object { "$($_.TimeCreated.ToString('HH:mm:ss')) $($_.ProviderName) $($_.Id):`n  $((($_.Message -split "`r?`n") | Where-Object { $_ } | Select-Object -First 8) -join "`n  ")" } | Out-Host
    $mine = @($all | Where-Object { $_.ProviderName -eq $id })
    Write-Host "WinSW events from ${id}: $($mine.Count)"
    $mine | Group-Object { ($_.Message -split "`r?`n")[0] -replace '\d{2}:\d{2}:\d{2}', '' } |
        ForEach-Object { '{0,5} x {1}' -f $_.Count, $_.Name.Substring(0, [Math]::Min(200, $_.Name.Length)) } | Out-Host
    if (Test-Path "$dir\events.log") { Write-Host '--- app events'; Get-Content "$dir\events.log" | Out-Host }
}

function New-SmallDisk {
    @"
create vdisk file=C:\lc\small.vhdx maximum=20 type=expandable
attach vdisk
create partition primary
format fs=ntfs quick label=small
assign letter=X
"@ | Set-Content C:\lc\diskpart.txt -Encoding ascii
    diskpart /s C:\lc\diskpart.txt | Out-Null
    if (-not (Test-Path X:\)) { throw 'small disk not created' }
}

New-Item -ItemType Directory -Force C:\lc | Out-Null
try {
    switch -Regex ($Case) {
        '^lock-start-(.+)$' {
            $mode = $Matches[1]
            Install $modes[$mode]
            $file = Join-Path $logDir (OutLogName $mode)
            Set-Content $file 'previous content'
            Hold @($file) 25
            Start-Svc
            Start-Sleep 8
            Snapshot 'while the log file is locked'
            Start-Sleep 30
            Snapshot 'after the lock is released'
        }
        '^lock-roll-by-time$' {
            # Roll every minute; lock the file of the next minute before the roll.
            while ((Get-Date).Second -gt 30) { Start-Sleep 1 }
            Install '<log mode="roll-by-time"><pattern>yyyyMMddHHmm</pattern></log>'
            $next = (Get-Date).AddMinutes(1)
            $file = Join-Path $logDir "svc_$($next.ToString('yyyyMMddHHmm')).out.log"
            Hold @($file) 150
            Start-Svc
            Start-Sleep 5
            Snapshot 'before the roll'
            $wait = ($next.Date.AddHours($next.Hour).AddMinutes($next.Minute) - (Get-Date)).TotalSeconds + 10
            Start-Sleep ([Math]::Max(1, [int]$wait))
            Snapshot 'after the roll into the locked file'
        }
        '^diskfull-(.+)$' {
            $mode = $Matches[1]
            New-SmallDisk
            $logDir = 'X:\logs'
            Install $modes[$mode]
            $free = (Get-PSDrive X).Free
            fsutil file createnew X:\fill.bin ($free - 16KB) | Out-Null
            Write-Host "free space left: $((Get-PSDrive X).Free) bytes"
            Start-Svc
            Start-Sleep 20
            Snapshot 'disk full'
            Remove-Item X:\fill.bin
            Write-Host "free space after removing the filler: $((Get-PSDrive X).Free) bytes"
            Start-Sleep 15
            Snapshot 'after space is freed'
        }
        '^sizetime-894$' {
            Install '<log mode="roll-by-size-time"><sizeThreshold>1</sizeThreshold><pattern>yyyyMMdd</pattern></log>'
            Start-Svc
            Start-Sleep 20
            Snapshot 'threshold 1 KB, 20 s'
            Write-Host "rolled files: $(@(Get-ChildItem $logDir -Filter 'svc.*.#*.out.log').Count)"
        }
        '^restart-(.+)$' {
            $mode = $Matches[1]
            Install $modes[$mode]
            Set-Content "$dir\restarts.txt" 5
            Start-Svc
            $deadline = (Get-Date).AddSeconds(120)
            while ((Get-Date) -lt $deadline) {
                $starts = if (Test-Path "$dir\events.log") { @(Select-String -Path "$dir\events.log" -Pattern ' START ').Count } else { 0 }
                if ($starts -ge 6) { break }
                Start-Sleep 2
            }
            Start-Sleep 5
            Write-Host "app starts: $starts of 6"
            Snapshot 'after 5 self restarts'
        }
        '^badpattern-roll-by-time$' {
            Install '<log mode="roll-by-time"><pattern>abc</pattern></log>'
            Start-Svc
            Start-Sleep 10
            Snapshot 'pattern without a date'
        }
        '^roll-old-readonly$' {
            Install $modes['roll']
            Set-Content "$logDir\svc.out.log" 'previous run'
            Set-Content "$logDir\svc.out.log.old" 'older run'
            Set-ItemProperty "$logDir\svc.out.log.old" -Name IsReadOnly -Value $true
            Start-Svc
            Start-Sleep 10
            Snapshot 'svc.out.log.old is read-only'
        }
        '^zip-other-files$' {
            # Another service logs into the same directory; its old log must not be touched.
            $rollAt = (Get-Date).AddSeconds(70)
            Install "<log mode=`"roll-by-size-time`"><sizeThreshold>10240</sizeThreshold><pattern>yyyyMMdd</pattern><autoRollAtTime>$($rollAt.ToString('HH:mm:ss'))</autoRollAtTime><zipOlderThanNumDays>1</zipOlderThanNumDays><zipDateFormat>yyyyMM</zipDateFormat></log>"
            Set-Content "$logDir\other.out.log" 'log of another service'
            (Get-Item "$logDir\other.out.log").LastWriteTime = (Get-Date).AddDays(-10)
            Start-Svc
            Start-Sleep ([int](($rollAt - (Get-Date)).TotalSeconds) + 15)
            Snapshot 'after autoRollAtTime'
            Write-Host "other.out.log exists: $(Test-Path "$logDir\other.out.log")"
            Get-ChildItem $logDir -Filter *.zip | ForEach-Object {
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $z = [IO.Compression.ZipFile]::OpenRead($_.FullName)
                Write-Host "$($_.Name) contains: $(($z.Entries | ForEach-Object FullName) -join ', ')"
                $z.Dispose()
            }
        }
        default { throw "unknown case $Case" }
    }
    Report
}
finally {
    sc.exe stop $id | Out-Null
    Start-Sleep 3
    Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like "*$dir*" -or $_.ExecutablePath -like "$dir\*" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    sc.exe delete $id | Out-Null
}
