using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: AssemblyTitle("Neo4j Desktop Language Switcher")]
[assembly: AssemblyFileVersion("1.2.0.0")]

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        try { Application.Run(new LanguageSwitcher()); }
        finally { PackageContent.CleanUp(); }
    }
}

internal static class PackageContent
{
    private static readonly object Sync = new object();
    private static readonly string[] PackageFiles =
    {
        "Switch-Neo4jDesktopLanguage.ps1", "DesktopVersions.json", "LanguagePatches.json"
    };
    private static readonly Regex PatchFile = new Regex(
        @"\Apatches/[0-9]+\.[0-9]+\.[0-9]+/(Chinese|Russian|French|German|Japanese)\.patch\z",
        RegexOptions.CultureInvariant);
    private static string directory;

    public static string GetDirectory()
    {
        lock (Sync)
        {
            if (directory != null) return directory;
            var temp = Path.Combine(Path.GetTempPath(), "Neo4jLanguageSwitcher-" + Guid.NewGuid().ToString("N"));
            using (var stream = typeof(PackageContent).Assembly.GetManifestResourceStream("LanguageAssets.zip"))
            {
                if (stream == null)
                    throw new FileNotFoundException("Embedded language package is missing.");
                Directory.CreateDirectory(temp);
                try
                {
                    using (var zip = new ZipArchive(stream, ZipArchiveMode.Read))
                    {
                        foreach (var entry in zip.Entries)
                        {
                            var file = entry.FullName.Replace('\\', '/');
                            if (Array.IndexOf(PackageFiles, file) < 0 && !PatchFile.IsMatch(file))
                                throw new InvalidDataException("Unexpected embedded file: " + file);
                            var target = Path.Combine(temp, file);
                            Directory.CreateDirectory(Path.GetDirectoryName(target));
                            using (var input = entry.Open())
                            using (var output = new FileStream(target, FileMode.CreateNew))
                                input.CopyTo(output);
                        }
                    }
                    foreach (var file in PackageFiles)
                        if (!File.Exists(Path.Combine(temp, file)))
                            throw new InvalidDataException("Missing embedded file: " + file);
                    directory = temp;
                }
                catch
                {
                    Delete(temp);
                    throw;
                }
            }
            return directory;
        }
    }

    public static void CleanUp()
    {
        lock (Sync)
        {
            if (directory == null) return;
            Delete(directory);
            directory = null;
        }
    }

    private static void Delete(string temp)
    {
        try { Directory.Delete(temp, true); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }
}

[DataContract]
internal sealed class Installation
{
    [DataMember] public string InstallDir { get; set; }
    [DataMember] public string DesktopVersion { get; set; }
    [DataMember] public string PatchVersion { get; set; }
    [DataMember] public bool PackageAvailable { get; set; }
    [DataMember] public string Language { get; set; }
    [DataMember] public bool IsLegacy { get; set; }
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
        var baseDir = PackageContent.GetDirectory();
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
