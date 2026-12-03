**由 AI 开发 · Developed by AI**

# Neo4j Desktop Language Switcher

[简体中文](#中文) · [English](#english)

## 中文

这是适用于 **Neo4j Desktop 2.3.2（Windows x64）** 的第三方语言切换器，支持简体中文、English、Русский、Français、Deutsch 和日本語。选择语言时，切换器界面会立即更新。点击应用后，重启 Neo4j Desktop 即可使用所选语言。补丁覆盖常用菜单和页面，部分高级页面及提示仍使用英文。

### 本地构建

1. 下载此仓库的源码并解压。在 Windows x64 上准备 Node.js 22 或更新版本，以及位于系统目录的 .NET Framework C# 编译器。
2. 在 Neo4j Desktop 安装目录找到 `resources\app.asar`。如果已经应用过语言补丁，可使用同目录中的原始英文备份 `app.asar.en-US.bak`。
3. 在源码目录运行以下命令，将示例路径改为本机的原始英文资源路径。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Build-GuiPackage.ps1" -OriginalArchive "C:\Path\To\Neo4j Desktop 2\resources\app.asar"
```

### 使用切换器

完整解压生成的 `Neo4j-Desktop-2.3.2-Windows-x64-Language-Switcher.zip`，打开 `Neo4jDesktopLanguageSwitcher.exe`。检查自动识别的安装目录，也可浏览或粘贴路径。彻底退出 Neo4j Desktop，选择语言并点击应用，然后重新打开。构建产物运行时无需 Node.js。

首次切换时，工具会保留英文备份 `resources\app.asar.en-US.bak`。选择 **English** 可恢复英文。切换只更新界面资源，数据库和项目数据会保留。

## English

This third-party switcher targets **Neo4j Desktop 2.3.2 on 64-bit Windows**. It supports Simplified Chinese, English, Russian, French, German, and Japanese. The switcher UI changes as soon as you select a language. Apply the selection and reopen Neo4j Desktop to use it there. Translations cover common menus and screens. Some advanced screens and messages still appear in English.

### Build locally

1. Download and extract the source. On 64-bit Windows, prepare Node.js 22 or later and the .NET Framework C# compiler in the Windows system directory.
2. Locate `resources\app.asar` in your installed copy of Neo4j Desktop. If you have already applied a language patch, use the original English backup `app.asar.en-US.bak` from the same folder.
3. Run the command below in the source folder. Replace the example path with the path to your original English archive.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\Build-GuiPackage.ps1" -OriginalArchive "C:\Path\To\Neo4j Desktop 2\resources\app.asar"
```

### Use the switcher

Extract the generated `Neo4j-Desktop-2.3.2-Windows-x64-Language-Switcher.zip` and open `Neo4jDesktopLanguageSwitcher.exe`. Check the detected installation folder, or browse to it or paste the path. Quit Neo4j Desktop completely, choose a language in the switcher, apply it, and reopen Neo4j Desktop. The generated switcher runs without Node.js.

The first switch from English keeps a backup at `resources\app.asar.en-US.bak`. Select **English** to restore it. The switcher updates interface files and preserves databases and project data.

## License

The switcher source, translation tables, and documentation are available under the [MIT License](LICENSE). Build locally from your own Neo4j Desktop installation to generate the language patches.
