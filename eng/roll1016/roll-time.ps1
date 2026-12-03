# Service with roll-by-size-time + autoRollAtTime a minute ahead, wrapping a script that prints a line every 2 s.
param([string]$Exe, [string]$Id)
$ErrorActionPreference = 'Continue'
$dir = "C:\t\$Id"
New-Item -ItemType Directory -Force $dir | Out-Null
Copy-Item $Exe "$dir\svc.exe"
@'
$i = 0
while ($true) { $i++; [Console]::Out.WriteLine("line $i $([DateTime]::Now.ToString('HH:mm:ss.fff'))"); [Console]::Out.Flush(); Start-Sleep -Milliseconds 2000 }
'@ | Set-Content "$dir\loop.ps1" -Encoding ascii
$rollAt = (Get-Date).AddSeconds(60).ToString('HH:mm:ss')
@"
<service>
  <id>$Id</id>
  <name>$Id</name>
  <description>roll test</description>
  <executable>powershell.exe</executable>
  <arguments>-NoProfile -ExecutionPolicy Bypass -File "$dir\loop.ps1"</arguments>
  <log mode="roll-by-size-time">
    <sizeThreshold>10240</sizeThreshold>
    <pattern>yyyyMMdd</pattern>
    <autoRollAtTime>$rollAt</autoRollAtTime>
  </log>
</service>
"@ | Set-Content "$dir\svc.xml"
$since = Get-Date
"[$Id] autoRollAtTime=$rollAt (now $($since.ToString('HH:mm:ss')))"
& "$dir\svc.exe" install | Out-Null
& "$dir\svc.exe" start | Out-Null
Start-Sleep 100
$svc = Get-CimInstance Win32_Service -Filter "Name='$Id'"
"[$Id] after the roll: state=$($svc.State) exitCode=$($svc.ExitCode)"
Get-ChildItem $dir -Filter '*.out.log' | ForEach-Object { "[$Id] $($_.Name) $($_.Length) bytes, last line: $(Get-Content $_.FullName -Tail 1)" }
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; StartTime = $since } -ErrorAction SilentlyContinue |
    Where-Object { $_.ProviderName -in '.NET Runtime', 'Application Error' -or ($_.ProviderName -eq $Id -and $_.Message -match 'roll|Failed') } |
    ForEach-Object { "[$Id] event $($_.ProviderName) $($_.Id): $(($_.Message -split "`r?`n" | Select-Object -First 6) -join ' | ')" }
& "$dir\svc.exe" stop | Out-Null
& "$dir\svc.exe" uninstall | Out-Null
