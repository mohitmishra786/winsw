# Holds files open with no sharing for a number of seconds, so nobody else can open them.
param([string[]]$Path, [int]$Seconds)
$streams = foreach ($p in $Path) { [IO.File]::Open($p, 'OpenOrCreate', 'ReadWrite', 'None') }
Set-Content -Path "$($Path[0]).held" -Value 'held'
Start-Sleep -Seconds $Seconds
$streams | ForEach-Object { $_.Dispose() }
Remove-Item "$($Path[0]).held"
