# #1050: test/testwait with <stoparguments> fails with UpdatePendingStatus.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$dir = 'C:\t\testwait'
$python = (Get-Command python).Source
Get-WinSW $Flavor "$dir\svc.exe"
"x`r`n" | Set-Content "$dir\key.txt" -NoNewline

function Write-Config([string]$Stop) {
    @"
<service>
  <id>testwait</id>
  <name>testwait</name>
  <description>triage</description>
  <executable>$python</executable>
  <arguments>-c "import time; time.sleep(60)"</arguments>
  $Stop
</service>
"@ | Set-Content "$dir\svc.xml"
}

Show-Section 'testwait with stopexecutable + stoparguments'
Write-Config '<stopexecutable>taskkill.exe</stopexecutable><stoparguments>/f /im python.exe</stoparguments>'
$p = Start-Process "$dir\svc.exe" testwait -RedirectStandardInput "$dir\key.txt" -RedirectStandardOutput "$dir\o.txt" -RedirectStandardError "$dir\e.txt" -NoNewWindow -PassThru
if (-not $p.WaitForExit(90000)) { 'testwait did not exit within 90 s'; $p.Kill() }
Get-Content "$dir\o.txt", "$dir\e.txt"
"exit code: $($p.ExitCode)"
Get-Process python -ErrorAction SilentlyContinue | Stop-Process -Force

Show-Section 'test with stopexecutable + stoparguments'
$p = Start-Process "$dir\svc.exe" test -RedirectStandardOutput "$dir\o.txt" -RedirectStandardError "$dir\e.txt" -NoNewWindow -PassThru
if (-not $p.WaitForExit(90000)) { 'test did not exit within 90 s'; $p.Kill() }
Get-Content "$dir\o.txt", "$dir\e.txt"
"exit code: $($p.ExitCode)"
Get-Process python -ErrorAction SilentlyContinue | Stop-Process -Force

Show-Section 'testwait without stoparguments (control)'
Write-Config ''
$p = Start-Process "$dir\svc.exe" testwait -RedirectStandardInput "$dir\key.txt" -RedirectStandardOutput "$dir\o.txt" -RedirectStandardError "$dir\e.txt" -NoNewWindow -PassThru
if (-not $p.WaitForExit(90000)) { 'testwait did not exit within 90 s'; $p.Kill() }
Get-Content "$dir\o.txt", "$dir\e.txt"
"exit code: $($p.ExitCode)"
Get-Process python -ErrorAction SilentlyContinue | Stop-Process -Force

Show-Section "wrapper log"
Show-File "$dir\svc.wrapper.log" 40
