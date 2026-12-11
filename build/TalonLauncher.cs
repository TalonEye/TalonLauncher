// TalonLauncher.exe: starts TalonLauncher.ps1 (beside the exe) in a hidden PowerShell, with no console window.
// Built by build\build-exe.ps1.
using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Windows.Forms;

[assembly: System.Reflection.AssemblyTitle("TalonLauncher")]
[assembly: System.Reflection.AssemblyProduct("TalonLauncher")]
[assembly: System.Reflection.AssemblyVersion("1.0.0.0")]

static class Program
{
    [STAThread]
    static int Main(string[] args)
    {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string script = Path.Combine(dir, "TalonLauncher.ps1");
        if (!File.Exists(script))
        {
            MessageBox.Show("TalonLauncher.ps1 was not found next to TalonLauncher.exe:\n" + dir,
                "TalonLauncher", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }

        var cmd = new StringBuilder("-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File ");
        cmd.Append(Quote(script));
        foreach (string a in args) { cmd.Append(' ').Append(Quote(a)); }

        var psi = new ProcessStartInfo("powershell.exe", cmd.ToString())
        {
            UseShellExecute = false,
            CreateNoWindow = true,
            WorkingDirectory = dir,
        };
        try { Process.Start(psi); }
        catch (Exception e)
        {
            MessageBox.Show("TalonLauncher could not start PowerShell:\n" + e.Message,
                "TalonLauncher", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
        return 0;
    }

    static string Quote(string s) { return "\"" + s.Replace("\"", "\\\"") + "\""; }
}
