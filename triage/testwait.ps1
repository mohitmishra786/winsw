# #1050: test/testwait with <stoparguments> fails with UpdatePendingStatus.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$dir = 'C:\t\testwait'
$python = (Get-Command python).Source
Get-WinSW $Flavor "$dir\svc.exe"

function Write-Config([string]$Stop) {
    @"
<service>
  <id>testwait</id>
  <name>testwait</name>
  <description>triage</description>
  <executable>$python</executable>
  <arguments>-c "import time; time.sleep(600)"</arguments>
  $Stop
</service>
"@ | Set-Content "$dir\svc.xml"
}

Show-Section 'testwait with stopexecutable + stoparguments'
Write-Config '<stopexecutable>cmd.exe</stopexecutable><stoparguments>/c echo stop</stoparguments>'
'x' | & "$dir\svc.exe" testwait 2>&1
"exit code: $LASTEXITCODE"
Get-Process python -ErrorAction SilentlyContinue | Stop-Process -Force

Show-Section 'test with stopexecutable + stoparguments'
& "$dir\svc.exe" test 2>&1
"exit code: $LASTEXITCODE"
Get-Process python -ErrorAction SilentlyContinue | Stop-Process -Force

Show-Section 'testwait without stoparguments (control)'
Write-Config ''
'x' | & "$dir\svc.exe" testwait 2>&1
"exit code: $LASTEXITCODE"
Get-Process python -ErrorAction SilentlyContinue | Stop-Process -Force
