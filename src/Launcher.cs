using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

internal static class Launcher
{
    [STAThread]
    private static int Main(string[] args)
    {
        bool test = args.Length == 1 && args[0] == "--self-test";
        try
        {
            byte[] script;
            using (Stream resource = Assembly.GetExecutingAssembly().GetManifestResourceStream("ZS2-Cheat-GUI.ps1"))
            {
                if (resource == null) throw new InvalidOperationException("The embedded GUI script is missing.");
                using (var buffer = new MemoryStream())
                {
                    resource.CopyTo(buffer);
                    script = buffer.ToArray();
                }
            }

            string start = "$ErrorActionPreference='Stop'; " +
                "$source=[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([Console]::In.ReadToEnd())).TrimStart([char]0xFEFF); ";
            if (test)
            {
                start += "$null=[scriptblock]::Create($source); " +
                         "$end=$source.IndexOf('if ($ReadMoney)'); if($end -lt 0){throw 'GUI entry point missing'}; " +
                         "& ([scriptblock]::Create($source.Substring(0,$end))); " +
                         "if(-not ('Zs2Health' -as [type])){throw 'GUI native support did not load'}";
            }
            else
            {
                start += "& ([scriptblock]::Create($source))";
            }
            string encodedCommand = Convert.ToBase64String(Encoding.Unicode.GetBytes(start));
            var settings = new ProcessStartInfo
            {
                FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
                Arguments = "-NoLogo -NoProfile -NonInteractive -STA -EncodedCommand " + encodedCommand,
                UseShellExecute = false,
                CreateNoWindow = true,
                RedirectStandardInput = true,
                RedirectStandardError = true
            };
            using (Process child = Process.Start(settings))
            {
                child.StandardInput.Write(Convert.ToBase64String(script));
                child.StandardInput.Close();
                string error = child.StandardError.ReadToEnd();
                child.WaitForExit();
                if (!test && child.ExitCode != 0)
                    MessageBox.Show(string.IsNullOrWhiteSpace(error) ? "The GUI did not start." : error,
                        "ZS2 Cheat GUI", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return child.ExitCode;
            }
        }
        catch (Exception error)
        {
            if (!test) MessageBox.Show(error.Message, "ZS2 Cheat GUI", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
