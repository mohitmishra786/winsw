# #895: <name> ignored when it differs from <id> only by case.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$dir = 'C:\t\namecase'
Get-WinSW $Flavor "$dir\svc.exe"
@"
<service>
  <id>ombi</id>
  <name>Ombi</name>
  <description>triage</description>
  <executable>cmd.exe</executable>
</service>
"@ | Set-Content "$dir\svc.xml"
& "$dir\svc.exe" install
Show-Section 'installed by WinSW (id=ombi, name=Ombi)'
sc.exe qc ombi | Select-String 'SERVICE_NAME|DISPLAY_NAME'
"registry DisplayName: $((Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\ombi).DisplayName)"
"Get-Service DisplayName: $((Get-Service ombi).DisplayName)"
& "$dir\svc.exe" uninstall | Out-Null

Show-Section 'same names with sc.exe create, no WinSW'
sc.exe create ombi2 binPath= "C:\Windows\System32\cmd.exe" DisplayName= "Ombi2" | Out-Null
sc.exe qc ombi2 | Select-String 'SERVICE_NAME|DISPLAY_NAME'
"registry DisplayName: $((Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\ombi2).DisplayName)"
"Get-Service DisplayName: $((Get-Service ombi2).DisplayName)"
sc.exe delete ombi2 | Out-Null

Show-Section 'same names with New-Service, no WinSW'
New-Service -Name ombi3 -BinaryPathName 'C:\Windows\System32\cmd.exe' -DisplayName 'Ombi3' | Out-Null
"registry DisplayName: $((Get-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\ombi3).DisplayName)"
"Get-Service DisplayName: $((Get-Service ombi3).DisplayName)"
sc.exe delete ombi3 | Out-Null
