**由 AI 开发 · Developed by AI**

# Neo4j Desktop Language Switcher

[简体中文](#中文) · [English](#english)

## 中文

这是适用于 **Neo4j Desktop 2.3.2 和 2.3.3（Windows x64）** 的第三方语言切换器，支持简体中文、English、Русский、Français、Deutsch 和日本語。v1.2.0 自动识别已安装版本并选择相应语言包。高级界面翻译和升级步骤见 [更新说明](CHANGELOG.zh-CN.txt)。

### 本地构建

1. 下载此仓库的源码并解压。在 Windows x64 上准备 Node.js 22 或更新版本，以及位于系统目录的 .NET Framework C# 编译器。
2. 准备各版本原版英文的 `resources\app.asar`。若已应用语言补丁，可使用与该版本匹配的英文备份。
3. 在源码目录运行以下命令，将路径换为你本机的路径。构建单版本时只传该版本的原版资源。

```powershell
$originals = @("C:\Desktop-2.3.2\resources\app.asar", "C:\Desktop-2.3.3\resources\app.asar")
.\Build-GuiPackage.ps1 -OriginalArchive $originals
```

### 使用切换器

构建后可直接打开 `Neo4jDesktopLanguageSwitcher-v1.2.0.exe`。ZIP 中的 `Neo4jDesktopLanguageSwitcher.exe` 也可独立使用。启动、浏览目录或粘贴有效路径后，界面会显示检测的客户端版本及匹配的语言包。彻底退出 Neo4j Desktop，选择语言并应用，然后重新打开。运行切换器无需 Node.js 或 Python。

首次切换时，工具会保留按版本区分的英文备份，例如 `resources\app.asar.en-US.2.3.3.bak`。与当前版本吻合的旧备份 `app.asar.en-US.bak` 也可使用。选择 **English** 可恢复英文。切换只更新界面资源，数据库和项目数据会保留。

### 维护高级界面词条

通用多语言词条见 `advanced-translations.tsv`，简体中文补充见 `advanced-zh-CN.tsv`。添加词条后，分别为各版本运行 `node index-advanced-display.cjs <原版 app.asar> <typescript.js 路径>`，再重新构建。索引绑定到各版本已校验的原版资源。修改已有译文时可直接重建。

## English

This third-party switcher targets **Neo4j Desktop 2.3.2 and 2.3.3 on 64-bit Windows**. It supports Simplified Chinese, English, Russian, French, German, and Japanese. Version 1.2.0 automatically selects the language package that matches the installed Desktop version. Some messages remain in English.

### Build locally

1. Download and extract the source. On 64-bit Windows, prepare Node.js 22 or later and the .NET Framework C# compiler in the Windows system directory.
2. Locate the original English `resources\app.asar` for each Desktop version you want to build, or use a verified English backup.
3. Run the command below in the source folder. Replace the example paths with your archive paths. Pass only one path to build for one version.

```powershell
$originals = @("C:\Desktop-2.3.2\resources\app.asar", "C:\Desktop-2.3.3\resources\app.asar")
.\Build-GuiPackage.ps1 -OriginalArchive $originals
```

### Use the switcher

Open the standalone `Neo4jDesktopLanguageSwitcher-v1.2.0.exe` or the executable inside the generated ZIP. The switcher displays the detected version and matching package. Quit Neo4j Desktop completely, choose a language, apply it, and reopen Neo4j Desktop. The switcher runs without Node.js or Python.

The first switch keeps a versioned English backup, such as `resources\app.asar.en-US.2.3.3.bak`. Matching older `app.asar.en-US.bak` files still work. Select **English** to restore it. The switcher updates interface files and preserves databases and project data.

## License

The switcher source, translation tables, and documentation are available under the [MIT License](../LICENSE). Build locally from your own Neo4j Desktop installation to generate the language patches.
