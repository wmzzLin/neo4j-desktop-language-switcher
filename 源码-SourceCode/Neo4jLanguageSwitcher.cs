using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;
using System.Threading.Tasks;
using System.Windows.Forms;

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new LanguageSwitcher());
    }
}

[DataContract]
internal sealed class Installation
{
    [DataMember] public string InstallDir { get; set; }
    [DataMember] public string Language { get; set; }
    [DataMember] public bool EnglishBackupExists { get; set; }

}

internal static class PatchScript
{
    public static Installation Detect(string installDir)
    {
        var json = Run("-Status", installDir);
        var serializer = new DataContractJsonSerializer(typeof(Installation));
        using (var input = new MemoryStream(Encoding.UTF8.GetBytes(json)))
            return (Installation)serializer.ReadObject(input);
    }

    public static string Switch(string language, string installDir)
    {
        return Run("-Language " + language, installDir);
    }

    private static string Run(string mode, string installDir)
    {
        var baseDir = AppDomain.CurrentDomain.BaseDirectory;
        var script = Path.Combine(baseDir, "Switch-Neo4jDesktopLanguage.ps1");
        if (!File.Exists(script))
            throw new FileNotFoundException("Language switch script is missing.", script);
        if (!File.Exists(Path.Combine(baseDir, "LanguagePatches.json")))
            throw new FileNotFoundException("Language package manifest is missing.");

        var arguments = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File " + Quote(script) + " " + mode;
        if (!String.IsNullOrEmpty(installDir))
            arguments += " -InstallDir " + Quote(installDir);

        var start = new ProcessStartInfo
        {
            FileName = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"),
            Arguments = arguments,
            WorkingDirectory = baseDir,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            StandardOutputEncoding = Encoding.UTF8,
            StandardErrorEncoding = Encoding.UTF8
        };
        using (var process = Process.Start(start))
        {
            if (process == null)
                throw new InvalidOperationException("Windows PowerShell could not be started.");
            var output = process.StandardOutput.ReadToEndAsync();
            var error = process.StandardError.ReadToEndAsync();
            process.WaitForExit();
            Task.WaitAll(output, error);
            if (process.ExitCode != 0)
                throw new InvalidOperationException((error.Result + "\n" + output.Result).Trim());
            return output.Result.Trim();
        }
    }

    private static string Quote(string value)
    {
        // Windows paths cannot contain double quotes. Double trailing slashes before the closing quote.
        if (value.IndexOf('"') >= 0)
            throw new ArgumentException("A filesystem path cannot contain a double quote.");
        return "\"" + value + new string('\\', value.Length - value.TrimEnd('\\').Length) + "\"";
    }
}
