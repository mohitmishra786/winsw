# #913: two services whose wrapper executables have the same file name.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$since = Get-Date
function New-Svc([string]$Dir, [string]$Id, [string]$Name) {
    Get-WinSW $Flavor "$Dir\demo_service.exe" | Out-Null
    New-LoopScript "$Dir\loop.ps1" -DelayMs 2000
    @"
<service>
  <id>$Id</id>
  <name>$Name</name>
  <description>triage</description>
  <executable>powershell.exe</executable>
  <arguments>-NoProfile -ExecutionPolicy Bypass -File "$Dir\loop.ps1"</arguments>
</service>
"@ | Set-Content "$Dir\demo_service.xml"
    & "$Dir\demo_service.exe" install
}

Show-Section 'different id and name, same exe file name'
New-Svc 'C:\t\service_a' 'service_a' 'service_a'
New-Svc 'C:\t\service_b' 'service_b' 'service_b'
& 'C:\t\service_a\demo_service.exe' start
Start-Sleep 5
& 'C:\t\service_b\demo_service.exe' start
Start-Sleep 15
Show-ServiceState 'service_a'
Show-ServiceState 'service_b'
Show-File 'C:\t\service_b\demo_service.wrapper.log' 10

Show-Section 'different id, same name, same exe file name'
New-Svc 'C:\t\service_c' 'service_c' 'Same Name'
New-Svc 'C:\t\service_d' 'service_d' 'Same Name'
& 'C:\t\service_c\demo_service.exe' start
Start-Sleep 5
& 'C:\t\service_d\demo_service.exe' start
Start-Sleep 15
Show-ServiceState 'service_c'
Show-ServiceState 'service_d'
Show-File 'C:\t\service_d\demo_service.wrapper.log' 10

Show-Section 'event log'
Show-Events $since @('service_a', 'service_b', 'service_c', 'service_d')
