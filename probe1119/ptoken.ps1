# Prints the integrity level and elevation of another process's token.
param([int]$ProcessId)
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class PTok {
    [DllImport("kernel32.dll", SetLastError = true)] static extern IntPtr OpenProcess(int access, bool inherit, int pid);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr p, int access, out IntPtr t);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool GetTokenInformation(IntPtr h, int cls, IntPtr info, int len, out int ret);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool ConvertSidToStringSid(IntPtr sid, out IntPtr s);
    public static string Describe(int pid) {
        IntPtr p = OpenProcess(0x1000, false, pid); // PROCESS_QUERY_LIMITED_INFORMATION
        IntPtr t;
        if (!OpenProcessToken(p, 0x8, out t)) return "OpenProcessToken failed " + Marshal.GetLastWin32Error();
        IntPtr buf = Marshal.AllocHGlobal(256); int r;
        GetTokenInformation(t, 20, buf, 4, out r); int elevated = Marshal.ReadInt32(buf);
        GetTokenInformation(t, 18, buf, 4, out r); int type = Marshal.ReadInt32(buf);
        GetTokenInformation(t, 25, buf, 256, out r); IntPtr s; ConvertSidToStringSid(Marshal.ReadIntPtr(buf), out s);
        return "integritySid=" + Marshal.PtrToStringUni(s) + " elevated=" + elevated + " elevationType=" + type;
    }
}
'@
[PTok]::Describe($ProcessId)
