# Neo4j Desktop 语言切换器 / Language Switcher

**由 AI 开发 · Developed by AI**

[下载最新版 EXE / Download the latest EXE](https://github.com/wmzzLin/neo4j-desktop-language-switcher/releases/latest) · [更新说明](%E6%BA%90%E7%A0%81-SourceCode/CHANGELOG.zh-CN.txt) · [源码和构建说明 / Source and build instructions](%E6%BA%90%E7%A0%81-SourceCode/README.md)

Neo4j Desktop 2.3.2 语言切换器 v1.1.0
English instructions follow below.

适用 Windows x64 上的 Neo4j Desktop 2.3.2。支持简体中文、English、Русский、Français、Deutsch 和日本語。使用切换器无需安装 Node.js。

1. 双击独立 EXE。如果下载的是 ZIP，请先解压，再打开其中的 Neo4jDesktopLanguageSwitcher.exe。
2. 切换器会尝试自动识别安装目录。也可以点击“浏览…”，或粘贴安装路径后点击“检测”。请选择包含 Neo4j Desktop 2.exe 的文件夹。
3. 在下拉菜单选语言，切换器界面会立即更新。
4. 从 Neo4j Desktop 菜单彻底退出程序，点击“应用语言”后重新打开 Neo4j Desktop。

首次切换时，安装目录中的 resources\app.asar.en-US.bak 保存原始英文界面。更换语言或恢复 English 时会使用此备份。请保留它。
切换仅更新桌面界面资源。Neo4j 数据库和项目数据会保留。新版增加了插件、安全、日志、实例升级及 Query、Import、Bloom、Dashboards 的界面翻译，详细范围见 CHANGELOG.zh-CN.txt。
安装目录写入权限不足时，可右键点击切换器，选择“以管理员身份运行”。

------------------------------------------------------------

Neo4j Desktop 2.3.2 Language Switcher v1.1.0

For Neo4j Desktop 2.3.2 on 64-bit Windows. The switcher supports Simplified Chinese, English, Russian, French, German, and Japanese. It runs without Node.js.

1. Open the standalone EXE. If you downloaded the ZIP, extract it and open Neo4jDesktopLanguageSwitcher.exe.
2. The switcher tries to find your installation automatically. You can also click Browse or paste the path and click Detect. Select the folder that contains Neo4j Desktop 2.exe.
3. Choose a language from the dropdown. The switcher interface updates immediately.
4. Quit Neo4j Desktop completely. Click Apply language in the switcher, then reopen Neo4j Desktop.

On the first switch from the original English interface, the switcher saves a backup at resources\app.asar.en-US.bak inside the installation folder. Keep this file. It is used when applying another language or restoring English.
Switching updates the desktop interface files. Your Neo4j databases and projects stay intact. This release expands translation coverage for plugins, security, logs, upgrades, Query, Import, Bloom, and Dashboards. Some messages remain in English.
If you get an access denied error for the installation folder, right-click the switcher and choose Run as administrator.
