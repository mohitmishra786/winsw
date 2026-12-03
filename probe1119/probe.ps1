# Writes the integrity level and elevation of the current process token.
param([string]$Out)
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class Tok {
    [DllImport("advapi32.dll", SetLastError = true)]
    static extern bool GetTokenInformation(IntPtr h, int cls, out int info, int len, out int ret);
    public static int Get(int cls) {
        IntPtr h = System.Security.Principal.WindowsIdentity.GetCurrent().Token;
        int v; int r;
        if (!GetTokenInformation(h, cls, out v, 4, out r)) return -1;
        return v;
    }
}
'@
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$label = (whoami /groups /fo csv | ConvertFrom-Csv | Where-Object { $_.'Group Name' -like 'Mandatory Label*' }).'Group Name'
$admin = ([Security.Principal.WindowsPrincipal]$id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$logon = (whoami /groups /fo csv | ConvertFrom-Csv | Where-Object { $_.'Group Name' -in 'NT AUTHORITY\SERVICE','NT AUTHORITY\BATCH','NT AUTHORITY\INTERACTIVE' }).'Group Name' -join ','
# TokenElevation = 20 (1 = elevated), TokenElevationType = 18 (1 default, 2 full, 3 limited)
"user=$($id.Name) admin=$admin logon=$logon label=$label elevated=$([Tok]::Get(20)) elevationType=$([Tok]::Get(18)) parent=$((Get-CimInstance Win32_Process -Filter "ProcessId=$PID").ParentProcessId)" | Set-Content $Out
