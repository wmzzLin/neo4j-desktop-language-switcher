using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Threading.Tasks;
using System.Windows.Forms;

internal sealed class LanguageSwitcher : Form
{
    private static readonly string[] Ids = { "Chinese", "English", "Russian", "French", "German", "Japanese" };
    private static readonly string[] Names = { "简体中文", "English", "Русский", "Français", "Deutsch", "日本語" };
    private static readonly string[] Cultures = { "zh", "en", "ru", "fr", "de", "ja" };
    private static readonly Color Ink = Color.FromArgb(24, 35, 48);
    private static readonly Color Muted = Color.FromArgb(76, 94, 113);
    private static readonly Color Accent = Color.FromArgb(14, 94, 146);
    private static readonly Color ErrorInk = Color.FromArgb(155, 44, 37);

    private readonly Label title = MakeLabel(Ink);
    private readonly Label version = MakeLabel(Muted);
    private readonly Label pathLabel = MakeLabel(Ink);
    private readonly TextBox path = new TextBox();
    private readonly Timer pathDetection = new Timer { Interval = 600 };
    private readonly Button browse = new Button();
    private readonly Button detect = new Button();
    private readonly ComboBox language = new ComboBox();
    private readonly GroupBox group = new GroupBox();
    private readonly Button apply = new Button();
    private readonly Label current = MakeLabel(Muted);
    private readonly Label message = MakeLabel(Muted);
    private readonly LinkLabel details = new LinkLabel();
    private readonly Dictionary<string, string[]> words = LoadTranslations();
    private Installation installation;
    private string undetected = "Unknown";
    private string messageKey = "Instructions";
    private string messageArgument;
    private string lastError;
    private bool busy;

    public LanguageSwitcher()
    {
        Icon = SystemIcons.Application;
        StartPosition = FormStartPosition.CenterScreen;
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        AutoScaleDimensions = new SizeF(96, 96);
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(600, 386);
        Font = new Font("Microsoft YaHei UI", 9F);
        BackColor = Color.White;
        ForeColor = Ink;

        var layout = new TableLayoutPanel
        {
            Dock = DockStyle.Fill, Padding = new Padding(24, 19, 24, 16), ColumnCount = 1, RowCount = 8
        };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        foreach (int height in new[] { 38, 29, 23, 36, 31, 61, 52, 45 })
            layout.RowStyles.Add(new RowStyle(SizeType.Absolute, height));
        Controls.Add(layout);
        title.Font = new Font(Font.FontFamily, 16F, FontStyle.Bold);
        layout.Controls.Add(title, 0, 0);
        layout.Controls.Add(version, 0, 1);
        layout.Controls.Add(pathLabel, 0, 2);

        var location = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 3, RowCount = 1, Margin = Padding.Empty };
        location.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        location.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 102));
        location.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 88));
        path.Dock = DockStyle.Fill;
        path.Margin = new Padding(0, 5, 10, 0);
        browse.Dock = detect.Dock = DockStyle.Fill;
        browse.Margin = new Padding(0, 1, 6, 4);
        detect.Margin = new Padding(0, 1, 0, 4);
        location.Controls.Add(path, 0, 0);
        location.Controls.Add(browse, 1, 0);
        location.Controls.Add(detect, 2, 0);
        layout.Controls.Add(location, 0, 3);
        layout.Controls.Add(current, 0, 4);

        group.Dock = DockStyle.Fill;
        group.Margin = new Padding(0, 0, 0, 4);
        group.Padding = new Padding(10, 6, 10, 6);
        language.Dock = DockStyle.Top;
        language.DropDownStyle = ComboBoxStyle.DropDownList;
        language.Items.AddRange(Names);
        group.Controls.Add(language);
        layout.Controls.Add(group, 0, 5);
        layout.Controls.Add(message, 0, 6);

        var footer = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 1, Margin = Padding.Empty };
        footer.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        footer.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 185));
        apply.Anchor = AnchorStyles.Top | AnchorStyles.Right;
        apply.Size = new Size(185, 34);
        apply.Margin = new Padding(0, 3, 0, 0);
        apply.FlatStyle = FlatStyle.Flat;
        apply.FlatAppearance.BorderSize = 0;
        apply.BackColor = Accent;
        apply.ForeColor = Color.White;
        details.Anchor = AnchorStyles.Left;
        details.AutoSize = true;
        details.Visible = false;
        footer.Controls.Add(details, 0, 0);
        footer.Controls.Add(apply, 1, 0);
        layout.Controls.Add(footer, 0, 7);

        int preferred = Array.IndexOf(Cultures, CultureInfo.CurrentUICulture.TwoLetterISOLanguageName);
        language.SelectedIndex = preferred < 0 ? 1 : preferred;
        RefreshText();
        SetBusy(true);
        Shown += async (sender, e) => await Detect(null, true);
        detect.Click += async (sender, e) => await Detect(path.Text.Trim());
        browse.Click += async (sender, e) => await ChooseFolder();
        apply.Click += async (sender, e) => await Apply();
        path.TextChanged += (sender, e) =>
        {
            pathDetection.Stop();
            if (busy) return;
            installation = null;
            undetected = "Pending";
            bool canDetect = Directory.Exists(path.Text.Trim());
            SetMessage(canDetect ? "DetectingPath" : "PathChanged");
            RefreshText();
            UpdateButtons();
            if (canDetect) pathDetection.Start();
        };
        pathDetection.Tick += async (sender, e) =>
        {
            pathDetection.Stop();
            if (!busy) await Detect(path.Text.Trim());
        };
        path.KeyDown += (sender, e) =>
        {
            if (e.KeyCode != Keys.Enter || !detect.Enabled) return;
            e.SuppressKeyPress = true;
            detect.PerformClick();
        };
        language.SelectedIndexChanged += (sender, e) =>
        {
            if (!busy && IsSupported())
                SetMessage(CanSwitch() ? "Instructions" : "Backup", !CanSwitch());
            RefreshText();
            UpdateButtons();
        };
        details.LinkClicked += (sender, e) =>
            MessageBox.Show(this, lastError, T("Details"), MessageBoxButtons.OK, MessageBoxIcon.Information);
        FormClosing += (sender, e) => { if (busy) e.Cancel = true; };
    }

    private static Label MakeLabel(Color color)
    {
        return new Label { ForeColor = color, Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleLeft, Margin = Padding.Empty };
    }

    private static Dictionary<string, string[]> LoadTranslations()
    {
        var result = new Dictionary<string, string[]>();
        using (var stream = typeof(LanguageSwitcher).Assembly.GetManifestResourceStream("GuiStrings.tsv"))
        using (var reader = new StreamReader(stream))
        {
            string line;
            while ((line = reader.ReadLine()) != null)
            {
                var cells = line.Split('\t');
                if (cells.Length != Ids.Length + 1)
                    throw new InvalidDataException("Incomplete translation: " + cells[0]);
                var translations = new string[Ids.Length];
                Array.Copy(cells, 1, translations, 0, translations.Length);
                result.Add(cells[0], translations);
            }
        }
        return result;
    }

    private string T(string key) { return words[key][language.SelectedIndex]; }

    private string CurrentLanguage()
    {
        if (installation == null) return T(undetected);
        if (installation.Language == "ChineseLegacy") return T("Legacy");
        int index = Array.IndexOf(Ids, installation.Language);
        return index >= 0 ? Names[index] : T("Unknown");
    }

    private void RefreshText()
    {
        Text = title.Text = T("Title");
        version.Text = VersionStatus();
        path.AccessibleName = pathLabel.Text = T("Path");
        browse.Text = T("Browse");
        detect.Text = T("Detect");
        language.AccessibleName = group.Text = T("Target");
        apply.Text = T("Apply");
        details.Text = T("Details");
        current.Text = string.Format(T("Current"), CurrentLanguage());
        UpdateMessage();
    }

    private async Task ChooseFolder()
    {
        pathDetection.Stop();
        using (var picker = new FolderBrowserDialog())
        {
            picker.Description = T("PickFolder");
            picker.ShowNewFolderButton = false;
            if (Directory.Exists(path.Text))
                picker.SelectedPath = path.Text;
            if (picker.ShowDialog(this) == DialogResult.OK)
                await Detect(picker.SelectedPath);
            else if (installation == null && Directory.Exists(path.Text.Trim()))
                pathDetection.Start();
        }
    }

    private async Task Detect(string selectedPath, bool chooseInstalled = false)
    {
        pathDetection.Stop();
        SetBusy(true);
        installation = null;
        path.Text = selectedPath ?? "";
        undetected = "Unknown";
        RefreshText();
        SetMessage("Checking");
        try
        {
            installation = await Task.Run(() => PatchScript.Detect(selectedPath));
            path.Text = installation.InstallDir;
            if (chooseInstalled && IsSupported())
                language.SelectedIndex = installation.Language == "ChineseLegacy" ? 0 : Array.IndexOf(Ids, installation.Language);
            RefreshText();
            if (!installation.PackageAvailable) SetMessage("NoPackage", true);
            else if (!IsSupported()) SetMessage("WrongVersion", true);
            else if (!CanSwitch()) SetMessage("Backup", true);
            else SetMessage("Instructions");
        }
        catch (Exception error) { ShowError(error); }
        finally { SetBusy(false); }
    }

    private async Task Apply()
    {
        string installDir = installation.InstallDir;
        int target = language.SelectedIndex;
        SetBusy(true);
        SetMessage("Working");
        try
        {
            string result = await Task.Run(() => PatchScript.Switch(Ids[target], installDir));
            installation = await Task.Run(() => PatchScript.Detect(installDir));
            RefreshText();
            SetMessage(result.Contains("already uses") ? "Already" : "Done", false, Names[target]);
        }
        catch (Exception error) { ShowError(error); }
        finally { SetBusy(false); }
    }

    private bool IsSupported()
    {
        return installation != null && !String.IsNullOrEmpty(installation.PatchVersion);
    }

    private string VersionStatus()
    {
        if (installation == null) return T("Version");
        if (String.IsNullOrEmpty(installation.DesktopVersion)) return T("VersionUnreadable");
        if (IsSupported()) return string.Format(T("VersionSelected"), installation.DesktopVersion, installation.PatchVersion);
        return string.Format(T("VersionUnmatched"), installation.DesktopVersion);
    }

    private bool CanSwitch()
    {
        return IsSupported() && (installation.Language == "English" || installation.EnglishBackupExists ||
            (!installation.IsLegacy && installation.Language == Ids[language.SelectedIndex]));
    }

    private void SetBusy(bool value)
    {
        busy = value;
        UseWaitCursor = value;
        path.ReadOnly = value;
        detect.Enabled = browse.Enabled = language.Enabled = !value;
        UpdateButtons();
    }

    private void UpdateButtons() { apply.Enabled = !busy && CanSwitch(); }

    private void SetMessage(string key, bool error = false, string argument = null)
    {
        messageKey = key;
        messageArgument = argument;
        message.ForeColor = error ? ErrorInk : Muted;
        lastError = null;
        details.Visible = false;
        UpdateMessage();
    }

    private void UpdateMessage()
    {
        message.Text = messageArgument == null ? T(messageKey) : string.Format(T(messageKey), messageArgument);
    }

    private void ShowError(Exception error)
    {
        string raw = error.Message;
        string key = "Error";
        if (raw.Contains("Could not identify one")) key = "SelectFolder";
        else if (raw.Contains("The selected")) key = "WrongFolder";
        else if (raw.Contains("Close Neo4j Desktop 2")) key = "CloseFirst";
        else if (raw.Contains("Another language switch")) key = "Concurrent";
        else if (raw.Contains("English backup")) key = "Backup";
        else if (raw.Contains("Unexpected installed archive")) key = "WrongVersion";
        else if (raw.Contains("No language package for the installed")) key = "NoPackage";
        else if (raw.Contains("Access is denied") || raw.Contains("Access to the path") || raw.Contains("拒绝访问")) key = "Permissions";
        else if (error is FileNotFoundException || raw.IndexOf("language package", StringComparison.OrdinalIgnoreCase) >= 0) key = "Incomplete";
        SetMessage(key, true);
        lastError = raw;
        details.Visible = true;
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) pathDetection.Dispose();
        base.Dispose(disposing);
    }
}
