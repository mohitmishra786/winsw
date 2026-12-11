using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

public static class Tok
{
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool GetTokenInformation(IntPtr token, int cls, IntPtr info, int length, out int returnLength);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool SetTokenInformation(IntPtr token, int cls, IntPtr info, int length);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool ConvertStringSidToSid(string sid, out IntPtr result);
    [DllImport("advapi32.dll")] static extern int GetLengthSid(IntPtr sid);
    [DllImport("advapi32.dll")] static extern IntPtr GetSidSubAuthority(IntPtr sid, uint index);
    [DllImport("advapi32.dll")] static extern IntPtr GetSidSubAuthorityCount(IntPtr sid);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool LookupPrivilegeValue(string system, string name, out long luid);
    [DllImport("advapi32.dll", SetLastError = true)] static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAll, ref TokenPrivilege newState, int length, IntPtr previous, IntPtr returnLength);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();

    [StructLayout(LayoutKind.Sequential, Pack = 4)]
    struct TokenPrivilege { public int Count; public long Luid; public int Attributes; }

    const uint TOKEN_QUERY = 0x8, TOKEN_ADJUST_PRIVILEGES = 0x20, TOKEN_ADJUST_DEFAULT = 0x80;
    const int TokenElevationType = 18, TokenElevation = 20, TokenIntegrityLevel = 25;

    static IntPtr Open(uint access)
    {
        IntPtr token;
        if (!OpenProcessToken(GetCurrentProcess(), access, out token)) throw new Win32Exception();
        return token;
    }

    static int GetInt(IntPtr token, int cls)
    {
        IntPtr buffer = Marshal.AllocHGlobal(4);
        int length;
        if (!GetTokenInformation(token, cls, buffer, 4, out length)) throw new Win32Exception();
        int value = Marshal.ReadInt32(buffer);
        Marshal.FreeHGlobal(buffer);
        return value;
    }

    public static string Describe()
    {
        IntPtr token = Open(TOKEN_QUERY);
        int length;
        GetTokenInformation(token, TokenIntegrityLevel, IntPtr.Zero, 0, out length);
        IntPtr buffer = Marshal.AllocHGlobal(length);
        if (!GetTokenInformation(token, TokenIntegrityLevel, buffer, length, out length)) throw new Win32Exception();
        IntPtr sid = Marshal.ReadIntPtr(buffer);
        int count = Marshal.ReadByte(GetSidSubAuthorityCount(sid));
        int rid = Marshal.ReadInt32(GetSidSubAuthority(sid, (uint)(count - 1)));
        return string.Format("elevated={0} elevationType={1} integrity=0x{2:X4}", GetInt(token, TokenElevation), GetInt(token, TokenElevationType), rid);
    }

    // Lowers the integrity level of the current process token, e.g. to S-1-16-8192 (Medium).
    public static void LowerIntegrity(string sidString)
    {
        IntPtr token = Open(TOKEN_QUERY | TOKEN_ADJUST_DEFAULT);
        IntPtr sid;
        if (!ConvertStringSidToSid(sidString, out sid)) throw new Win32Exception();
        int size = IntPtr.Size * 2;
        IntPtr label = Marshal.AllocHGlobal(size);
        Marshal.WriteIntPtr(label, sid);
        Marshal.WriteInt32(label, IntPtr.Size, 0x20); // SE_GROUP_INTEGRITY
        if (!SetTokenInformation(token, TokenIntegrityLevel, label, size + GetLengthSid(sid))) throw new Win32Exception();
    }

    // Removes a privilege from the current process token.
    public static void RemovePrivilege(string name)
    {
        IntPtr token = Open(TOKEN_QUERY | TOKEN_ADJUST_PRIVILEGES);
        long luid;
        if (!LookupPrivilegeValue(null, name, out luid)) throw new Win32Exception();
        TokenPrivilege state = new TokenPrivilege { Count = 1, Luid = luid, Attributes = 4 }; // SE_PRIVILEGE_REMOVED
        if (!AdjustTokenPrivileges(token, false, ref state, 0, IntPtr.Zero, IntPtr.Zero)) throw new Win32Exception();
        int error = Marshal.GetLastWin32Error();
        if (error != 0) throw new Win32Exception(error);
    }
}
