# #894: roll-by-size-time does not roll by size.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$dir = 'C:\t\rollsize'
$id = 'rollsize'
Get-WinSW $Flavor "$dir\svc.exe"
# about 100 bytes every 200 ms, so a 1 KB threshold is crossed every 2 s
New-LoopScript "$dir\loop.ps1" -DelayMs 200 -Width 70

@"
<service>
  <id>$id</id>
  <name>$id</name>
  <description>triage</description>
  <executable>powershell.exe</executable>
  <arguments>-NoProfile -ExecutionPolicy Bypass -File "$dir\loop.ps1"</arguments>
  <log mode="roll-by-size-time">
    <sizeThreshold>1</sizeThreshold>
    <pattern>yyyyMMdd</pattern>
  </log>
</service>
"@ | Set-Content "$dir\svc.xml"

$since = Get-Date
& "$dir\svc.exe" install
& "$dir\svc.exe" start
Start-Sleep 30
Show-Section 'after 30 s (sizeThreshold 1 KB)'
Show-ServiceState $id
Get-ChildItem $dir -Filter '*.log' | ForEach-Object { "$($_.Name) $($_.Length)" }
Get-ChildItem $dir -Filter '*wrapper*.log' | ForEach-Object { Show-File $_.FullName 10 }
Show-Section 'event log (first 5 and count)'
$ev = @(Show-Events $since @($id))
$ev | Select-Object -First 5
"total matching events: $($ev.Count)"
