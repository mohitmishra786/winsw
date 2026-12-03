# #1092: directory with a Chinese name fails with error 1064.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$since = Get-Date
function Test-Dir([string]$Dir, [string]$Id, [string]$Encoding) {
    Get-WinSW $Flavor "$Dir\svc.exe" | Out-Null
    New-LoopScript "$Dir\loop.ps1" -DelayMs 2000
    $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<service>
  <id>$Id</id>
  <name>$Id</name>
  <description>测试服务</description>
  <executable>powershell.exe</executable>
  <arguments>-NoProfile -ExecutionPolicy Bypass -File "$Dir\loop.ps1"</arguments>
  <logpath>%BASE%\日志</logpath>
</service>
"@
    Set-Content "$Dir\svc.xml" $xml -Encoding $Encoding
    Show-Section "dir=$Dir xml encoding=$Encoding"
    & "$Dir\svc.exe" install 2>&1
    & "$Dir\svc.exe" start 2>&1
    Start-Sleep 8
    Show-ServiceState $Id
    Get-ChildItem "$Dir\日志" -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Name) $($_.Length)" }
}

Test-Dir 'C:\t\测试目录\a' 'cjk-utf8' 'utf8NoBOM'
Test-Dir 'C:\t\测试目录\b' 'cjk-utf8bom' 'utf8BOM'
# GBK/ANSI-encoded file that still claims utf-8, a common mistake with Notepad on a Chinese system
$gbkDir = 'C:\t\测试目录\c'
Get-WinSW $Flavor "$gbkDir\svc.exe" | Out-Null
New-LoopScript "$gbkDir\loop.ps1" -DelayMs 2000
$xml = "<?xml version=`"1.0`" encoding=`"utf-8`"?>`r`n<service><id>cjk-gbk</id><name>cjk-gbk</name><description>测试服务</description><executable>powershell.exe</executable><arguments>-NoProfile -ExecutionPolicy Bypass -File `"$gbkDir\loop.ps1`"</arguments></service>"
[System.Text.Encoding]::RegisterProvider([System.Text.CodePagesEncodingProvider]::Instance)
[IO.File]::WriteAllBytes("$gbkDir\svc.xml", [System.Text.Encoding]::GetEncoding(936).GetBytes($xml))
Show-Section "dir=$gbkDir xml written as GBK"
& "$gbkDir\svc.exe" install 2>&1
& "$gbkDir\svc.exe" start 2>&1
Start-Sleep 8
Show-ServiceState 'cjk-gbk'

Show-Section 'event log'
Show-Events $since @('cjk-utf8', 'cjk-utf8bom', 'cjk-gbk')
