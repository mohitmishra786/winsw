# #815: environment variable in <executable>.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$pyDir = Split-Path (Get-Command python).Source
$since = Get-Date

function Test-Case([string]$Id, [string]$EnvElement) {
    $dir = "C:\t\$Id"
    Get-WinSW $Flavor "$dir\svc.exe" | Out-Null
    @"
<service>
  <id>$Id</id>
  <name>$Id</name>
  <description>triage</description>
  $EnvElement
  <executable>%TRIAGE_PY%\python.exe</executable>
  <arguments>-c "import time; print('python started', flush=True); time.sleep(600)"</arguments>
</service>
"@ | Set-Content "$dir\svc.xml"
    & "$dir\svc.exe" install
    & "$dir\svc.exe" start
    Start-Sleep 8
    Show-ServiceState $Id
    Get-ChildItem $dir -Filter '*.out.log' | ForEach-Object { Show-File $_.FullName 3 }
    Get-ChildItem $dir -Filter '*wrapper*.log' | ForEach-Object { Show-File $_.FullName 6 }
}

# Like the report: the variable exists only in the shell that runs install.
$env:TRIAGE_PY = $pyDir
Show-Section 'variable set only in the installing shell'
Test-Case 'envshell' ''
Remove-Item Env:\TRIAGE_PY

Show-Section 'variable set with <env> in the config'
Test-Case 'envconfig' "<env name=`"TRIAGE_PY`" value=`"$pyDir`"/>"

Show-Section 'event log'
Show-Events $since @('envshell', 'envconfig')
