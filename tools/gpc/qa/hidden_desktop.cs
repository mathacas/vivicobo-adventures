// Runs a command on a separate, invisible Windows desktop ("gpc_tests"): its windows never show
// on the user's screen and never steal focus, but rendering (GL, screenshots, pixels) keeps working.
// Built and used by tools/gpc/qa/godot.sh (compiled once into the logs folder, never committed).
// Usage: hidden_desktop.exe <exe> [args...]   (exit code = the command's exit code)
using System;
using System.Runtime.InteropServices;
using System.Text;

static class HiddenDesktop {
	[StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
	struct STARTUPINFO {
		public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
		public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
		public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
	}
	[StructLayout(LayoutKind.Sequential)]
	struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }

	[DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
	static extern IntPtr CreateDesktop(string name, IntPtr dev, IntPtr devmode, int flags, uint access, IntPtr sa);
	[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
	static extern bool CreateProcess(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit,
		uint flags, IntPtr env, string dir, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
	[DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
	[DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr h, out uint code);
	[DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
	[DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateJobObject(IntPtr sa, string name);
	[DllImport("kernel32.dll")] static extern bool SetInformationJobObject(IntPtr job, int cls, byte[] info, int len);
	[DllImport("kernel32.dll")] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr proc);
	[DllImport("kernel32.dll")] static extern uint ResumeThread(IntPtr t);

	static string Quote(string a) {
		if (a.Length > 0 && a.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return a;
		return "\"" + a.Replace("\\\"", "\\\\\"").Replace("\"", "\\\"") + "\"";
	}

	static int Main(string[] args) {
		if (args.Length == 0) { Console.Error.WriteLine("usage: hidden_desktop <exe> [args...]"); return 2; }
		const string DESK = "gpc_tests";
		// GENERIC_ALL; opens the desktop if it already exists (several tests can share it).
		IntPtr desk = CreateDesktop(DESK, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
		if (desk == IntPtr.Zero) { Console.Error.WriteLine("CreateDesktop failed: " + Marshal.GetLastWin32Error()); return 3; }
		var cmd = new StringBuilder();
		foreach (var a in args) { if (cmd.Length > 0) cmd.Append(' '); cmd.Append(Quote(a)); }
		var si = new STARTUPINFO();
		si.cb = Marshal.SizeOf(si);
		si.lpDesktop = "WinSta0\\" + DESK;
		si.dwFlags = 0x100; // STARTF_USESTDHANDLES
		si.hStdInput = GetStdHandle(-10); si.hStdOutput = GetStdHandle(-11); si.hStdError = GetStdHandle(-12);
		// Job with KILL_ON_JOB_CLOSE: if this launcher dies (timeout, Ctrl+C), Godot dies with it.
		IntPtr job = CreateJobObject(IntPtr.Zero, null);
		int extSize = IntPtr.Size == 8 ? 144 : 112; // sizeof(JOBOBJECT_EXTENDED_LIMIT_INFORMATION)
		var ext = new byte[extSize];
		BitConverter.GetBytes(0x2000).CopyTo(ext, 16); // BasicLimitInformation.LimitFlags
		SetInformationJobObject(job, 9, ext, extSize);
		PROCESS_INFORMATION pi;
		// CREATE_SUSPENDED: join the job before the command runs any code.
		if (!CreateProcess(null, cmd, IntPtr.Zero, IntPtr.Zero, true, 0x4, IntPtr.Zero, null, ref si, out pi)) {
			Console.Error.WriteLine("CreateProcess failed: " + Marshal.GetLastWin32Error()); return 4;
		}
		AssignProcessToJobObject(job, pi.hProcess);
		ResumeThread(pi.hThread);
		WaitForSingleObject(pi.hProcess, 0xFFFFFFFF);
		uint code; GetExitCodeProcess(pi.hProcess, out code);
		// A crash (NTSTATUS 0xC0000005...) becomes 139, like bash shows a crashed Godot.
		if (code >= 0xC0000000) return 139;
		return (int)code;
	}
}
