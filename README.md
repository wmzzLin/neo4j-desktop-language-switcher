# Neo4j Desktop 语言切换器 / Language Switcher

**由 AI 开发 · Developed by AI**

[下载最新版 EXE / Download the latest EXE](https://github.com/wmzzLin/neo4j-desktop-language-switcher/releases/latest) · [更新说明](%E6%BA%90%E7%A0%81-SourceCode/CHANGELOG.zh-CN.txt) · [源码和构建说明 / Source and build instructions](%E6%BA%90%E7%A0%81-SourceCode/README.md)

Neo4j Desktop 语言切换器 v1.2.0
English instructions follow below.

适用 Windows x64 上的 Neo4j Desktop 2.3.2 和 2.3.3。支持简体中文、English、Русский、Français、Deutsch 和日本語。使用切换器无需安装 Node.js。

1. 双击独立 EXE。如果下载的是 ZIP，请先解压，再打开其中的 Neo4jDesktopLanguageSwitcher.exe。
2. 切换器会识别安装目录和已安装版本，自动选中与当前界面资源匹配的语言包。也可以点击“浏览…”，或粘贴包含 Neo4j Desktop 2.exe 的文件夹路径，等候自动检测。
3. 在下拉菜单选语言，切换器界面会立即更新。
4. 从 Neo4j Desktop 菜单彻底退出程序，点击“应用语言”后重新打开 Neo4j Desktop。

首次切换时，将备份原版英文界面到 resources\app.asar.en-US.版本号.bak。请保留它。旧的 app.asar.en-US.bak 通过当前版本的校验后仍可使用。
切换仅更新桌面界面资源。Neo4j 数据库和项目数据会保留。新版增加了插件、安全、日志、实例升级及 Query、Import、Bloom、Dashboards 的界面翻译，详细范围见 CHANGELOG.zh-CN.txt。
安装目录写入权限不足时，可右键点击切换器，选择“以管理员身份运行”。

------------------------------------------------------------

Neo4j Desktop Language Switcher v1.2.0

For Neo4j Desktop 2.3.2 and 2.3.3 on 64-bit Windows. The switcher supports Simplified Chinese, English, Russian, French, German, and Japanese. It runs without Node.js.

1. Open the standalone EXE. If you downloaded the ZIP, extract it and open Neo4jDesktopLanguageSwitcher.exe.
2. The switcher detects your installation and selects a matching package automatically. You can also browse to or paste a folder containing Neo4j Desktop 2.exe.
3. Choose a language from the dropdown. The switcher interface updates immediately.
4. Quit Neo4j Desktop completely. Click Apply language in the switcher, then reopen Neo4j Desktop.

On the first switch, the switcher saves the original English archive in resources\app.asar.en-US.<version>.bak. Keep it for future language changes or English restoration. Older app.asar.en-US.bak files remain usable if they match the installed version.
Switching updates the desktop interface files. Your Neo4j databases and projects stay intact. This release expands translation coverage for plugins, security, logs, upgrades, Query, Import, Bloom, and Dashboards. Some messages remain in English.
If you get an access denied error for the installation folder, right-click the switcher and choose Run as administrator.
