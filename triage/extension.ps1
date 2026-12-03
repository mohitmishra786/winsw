# #1043: RunawayProcessKiller className cannot be loaded.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

$classNames = @(
    'winsw.Plugins.RunawayProcessKiller.RunawayProcessKillerExtension', # documented
    'WinSW.Plugins.RunawayProcessKillerExtension',
    'WinSW.Plugins.RunawayProcessKillerExtension, WinSW.Plugins'
)
$n = 0
foreach ($className in $classNames) {
    $n++
    $id = "ext$n"
    $dir = "C:\t\$id"
    Get-WinSW $Flavor "$dir\svc.exe" | Out-Null
    @"
<service>
  <id>$id</id>
  <name>$id</name>
  <description>triage</description>
  <executable>cmd.exe</executable>
  <arguments>/c ping -n 600 127.0.0.1</arguments>
  <extensions>
    <extension enabled="true" className="$className" id="killOnStartup">
      <pidfile>$dir\app.pid</pidfile>
      <stopTimeout>5000</stopTimeout>
      <stopParentFirst>true</stopParentFirst>
    </extension>
  </extensions>
</service>
"@ | Set-Content "$dir\svc.xml"
    Show-Section "className=$className"
    & "$dir\svc.exe" install | Out-Null
    & "$dir\svc.exe" start 2>&1
    Start-Sleep 5
    Show-ServiceState $id
    Get-ChildItem $dir -Filter '*wrapper*.log' | ForEach-Object { Get-Content $_.FullName | Select-String 'Extension|ERROR|FATAL' | Select-Object -First 4 }
}
