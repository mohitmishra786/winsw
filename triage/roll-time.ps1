# #1016 #1111 #1088 #1034: roll-by-size-time crashes or stops logging at autoRollAtTime.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$dir = 'C:\t\rolltime'
$id = 'rolltime'
Get-WinSW $Flavor "$dir\svc.exe"
New-LoopScript "$dir\loop.ps1" -DelayMs 2000

# Roll about 60 seconds after the service starts. The wrapped program writes a line every 2 s,
# so the copy thread is almost always blocked in Read when the timer fires.
$rollAt = (Get-Date).AddSeconds(75).ToString('HH:mm:ss')
@"
<service>
  <id>$id</id>
  <name>$id</name>
  <description>triage</description>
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
"autoRollAtTime=$rollAt (now $($since.ToString('HH:mm:ss')))"
& "$dir\svc.exe" install
& "$dir\svc.exe" start
Start-Sleep 10
Show-Section 'before the roll'
Show-ServiceState $id
Get-ChildItem $dir -Filter '*.log' | ForEach-Object { "$($_.Name) $($_.Length)" }

Start-Sleep 105
Show-Section 'after the roll (about 40 s later)'
Show-ServiceState $id
"powershell loop processes still running: $((Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object CommandLine -like '*loop.ps1*' | Measure-Object).Count)"
Get-ChildItem $dir -Filter '*.log' | ForEach-Object { "$($_.Name) $($_.Length) lastWrite=$($_.LastWriteTime.ToString('HH:mm:ss'))" }
Get-ChildItem $dir -Filter '*.out.log' | ForEach-Object { Show-File $_.FullName 2 }
Get-ChildItem $dir -Filter '*.err.log' | ForEach-Object { Show-File $_.FullName 5 }
Get-ChildItem $dir -Filter '*wrapper*.log' | ForEach-Object { Show-File $_.FullName 15 }
Show-Section 'event log'
Show-Events $since @($id)
