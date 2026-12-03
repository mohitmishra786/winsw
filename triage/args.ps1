# #865: multi-line <arguments>.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$dir = 'C:\t\args'
$id = 'argstest'
$python = (Get-Command python).Source
Get-WinSW $Flavor "$dir\svc.exe"
@"
import sys, time
print(repr(sys.argv[1:]), flush=True)
time.sleep(600)
"@ | Set-Content "$dir\args.py" -Encoding ascii

@"
<service>
  <id>$id</id>
  <name>$id</name>
  <description>triage</description>
  <executable>$python</executable>
  <arguments>
    $dir\args.py
    -DTEST1="any"
    -DTEST2="test"
  </arguments>
</service>
"@ | Set-Content "$dir\svc.xml"

& "$dir\svc.exe" install
& "$dir\svc.exe" start
Start-Sleep 10
Show-ServiceState $id
Get-ChildItem $dir -Filter '*.out.log' | ForEach-Object { Show-File $_.FullName 5 }
Get-ChildItem $dir -Filter '*.err.log' | ForEach-Object { Show-File $_.FullName 5 }
Get-ChildItem $dir -Filter '*wrapper*.log' | ForEach-Object { Show-File $_.FullName 8 }
