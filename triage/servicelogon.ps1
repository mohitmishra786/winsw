# #840 (and #839): allowservicelogon in a v2 YAML config.
param([string]$Flavor)
. $PSScriptRoot\common.ps1

function Test-HasRight([string]$User) {
    $sid = ([Security.Principal.NTAccount]$User).Translate([Security.Principal.SecurityIdentifier]).Value
    secedit /export /cfg C:\t\sec.inf /areas USER_RIGHTS | Out-Null
    $line = Select-String -Path C:\t\sec.inf -Pattern '^SeServiceLogonRight' | ForEach-Object Line
    return [bool]($line -match [regex]::Escape("*$sid"))
}

$keys = @('allowservicelogon', 'allowServiceLogon')
$n = 0
foreach ($key in $keys) {
    $n++
    $user = "logon$n"
    $id = "logon$n"
    $dir = "C:\t\$id"
    $pw = 'Lg!' + [guid]::NewGuid().ToString('N').Substring(0, 11)  # 14 chars, so net user does not prompt
    "::add-mask::$pw"
    net user $user $pw /add
    if ($LASTEXITCODE -ne 0) { throw "could not create $user" }
    Get-WinSW $Flavor "$dir\svc.exe" | Out-Null
    icacls C:\t /grant "${user}:(OI)(CI)RX" | Out-Null
    @"
id: $id
name: $id
description: triage
executable: cmd.exe
arguments: /c ping -n 600 127.0.0.1
serviceAccount:
  domain: .
  user: $user
  password: $pw
  ${key}: true
"@ | Set-Content "$dir\svc.yml"
    Show-Section "YAML key '$key'"
    "SeServiceLogonRight before install: $(Test-HasRight $user)"
    & "$dir\svc.exe" install 2>&1
    "SeServiceLogonRight after install: $(Test-HasRight $user)"
    & "$dir\svc.exe" start 2>&1
    Start-Sleep 5
    Show-ServiceState $id
}
