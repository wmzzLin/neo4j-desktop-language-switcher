const { createHash } = require('node:crypto');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const advanced = require('./advanced-localization.cjs');

const originalHash = '201a21870b41fcccf5ad6acb14bd1a74adacbad3f0fd743af87231835c800ac7';
const language = process.argv[4] ?? 'Chinese';
const languages = ['Russian', 'French', 'German', 'Japanese'];
const translations = language === 'Chinese'
  ? require('./neo4j-desktop-zh-CN.json')
  : loadTranslations(language);
const advancedTranslations = advanced.loadAdvancedTranslations(language, translations);
const input = process.argv[2];
if (!input) throw new Error('Provide an original English Neo4j Desktop 2.3.2 archive.');
const output = process.argv[3] ?? path.join(__dirname, 'app.zh-CN.asar');
const archive = fs.readFileSync(input);
const sha256 = (data) => createHash('sha256').update(data).digest('hex');
if (sha256(archive) !== originalHash) {
  throw new Error('Expected the original Windows Neo4j Desktop 2.3.2 archive.');
}

const headerSize = archive.readUInt32LE(4);
const jsonSize = archive.readUInt32LE(12);
const header = JSON.parse(archive.toString('utf8', 16, 16 + jsonSize));
const payload = archive.subarray(8 + headerSize);
const updated = [];
let offset = payload.length;

function loadTranslations(language) {
  const column = languages.indexOf(language) + 1;
  if (!column) throw new Error('Unsupported language: ' + language);
  const rows = fs.readFileSync(path.join(__dirname, 'neo4j-desktop-translations.tsv'), 'utf8')
    .trimEnd().split(/\r?\n/);
  const entries = rows.map((row) => {
    const cells = row.split('\t');
    if (cells.length !== 5 || cells.some((cell) => !cell)) {
      throw new Error('Incomplete translations for ' + cells[0]);
    }
    return [cells[0], cells[column]];
  });
  if (new Set(entries.map(([key]) => key)).size !== entries.length) {
    throw new Error('Duplicate translation key.');
  }
  return Object.fromEntries(entries);
}

function edit(entry, name, translate) {
  const start = Number(entry.offset);
  const original = payload.toString('utf8', start, start + entry.size);
  const localized = translate(original);
  if (localized === original) return false;
  const data = Buffer.from(localized);
  const check = spawnSync(process.execPath, ['--check', '--input-type=module'], { input: data });
  if (check.error) throw check.error;
  if (check.status !== 0) throw new Error(`${name}: ${check.stderr}`);
  const { blockSize } = entry.integrity;
  const blocks = [];
  for (let index = 0; index < data.length; index += blockSize) {
    blocks.push(sha256(data.subarray(index, index + blockSize)));
  }
  Object.assign(entry, {
    offset: String(offset),
    size: data.length,
    integrity: { algorithm: 'SHA256', hash: sha256(data), blockSize, blocks },
  });
  updated.push(data);
  offset += data.length;
  return true;
}

const rendererFiles = header.files.src.files.assets.files.public.files.assets.files;
const desktopFiles = [
  'index-87r3GNfp.js',
  'migrate-dbmss-banner.Bez6q81V.js',
  'page-wrappers.q2JFxUbe.js',
  'project-page.BoXv8j0y.js',
  'projects-page.DCjHsUVW.js',
  'src.C-a_P9we.js',
];
let substitutions = 0;
let modifiedFiles = 0;
for (const name of new Set([...desktopFiles, ...advanced.files])) {
  let count = 0;
  const translateLiteral = (match, english) => {
    if (!Object.hasOwn(translations, english)) return match;
    count++;
    return JSON.stringify(translations[english]);
  };
  const displayText = {
    'index-87r3GNfp.js': ['Connected to Aura', 'Connect to Aura', 'Restore terminal', 'Minimize terminal', 'Terminal', 'All instances'],
    'page-wrappers.q2JFxUbe.js': ['Personal', 'All projects', 'All instances', 'Unassigned'],
    'project-page.BoXv8j0y.js': ['All instances'],
    'projects-page.DCjHsUVW.js': [
      'Create your first project', 'Create your first instance', 'Create project', 'Get started',
      'Create a local Neo4j instance and assign it to a project along the way. Projects keep related instances and resources together, so your work is easier to navigate.',
      'Instance', 'Instances', 'Connection', 'Connections',
    ],
  };
  const changed = edit(rendererFiles[name], name, (source) => {
    const indexed = advanced.translateFile(name, source, advancedTranslations);
    count += indexed.count;
    if (!desktopFiles.includes(name)) return indexed.text;
    let localized = indexed.text.replace(
    /((?<![\w$.])(?:children|label|title|placeholder|description|tooltip|header|"aria-label"):\s*)([`"'])([^\r\n\\`"']*)\2/g,
    (match, prefix, quote, english) => prefix + translateLiteral(match.slice(prefix.length), english),
    ).replace(/(?<=displayName:)`(Query|Import|Dashboards)`(?=,route:`\/local\/)/g, translateLiteral);
    for (const english of displayText[name] ?? []) {
      const literal = `\`${english}\``;
      localized = localized.replaceAll(literal, (match) => translateLiteral(match, english));
    }
    return localized;
  });
  if (changed) {
    modifiedFiles++;
    substitutions += count;
  }
}
if (modifiedFiles < desktopFiles.length) throw new Error('Expected localized renderer modules were not updated.');
console.log(`${language}: ${substitutions} display literals in ${modifiedFiles} renderer modules.`);

const nativeMenu = {
  File: '文件', Edit: '编辑', View: '视图', Terminal: '终端', Help: '帮助',
  Window: '窗口',
  'About Neo4j Desktop': '关于 Neo4j Desktop', 'Check for updates...': '检查更新…',
  'New window': '新建窗口', 'Warn before quitting': '退出前提醒', 'Quit Neo4j Desktop': '退出 Neo4j Desktop',
  'Full Screen': '全屏', 'Close Terminal': '关闭终端', 'Open Terminal': '打开终端',
  'Clear Terminal': '清空终端', 'Reset Terminal': '重置终端',
  'Scroll to Previous Command': '滚动到上一条命令', 'Scroll to Next Command': '滚动到下一条命令',
  'Open Path in External Terminal': '在外部终端中打开路径',
  Documentation: '文档', 'Change log': '更新日志', 'Database Release Notes': '数据库发行说明',
  'Developer center': '开发者中心', Community: '社区', Support: '支持',
  Developer: '开发者', Reload: '重新加载', 'Developer Tools': '开发者工具',
  'View main log': '查看主进程日志', 'Open logs directory': '打开日志目录',
  'Toggle debug recording': '开启或停止调试记录', 'Downloading update...': '正在下载更新…',
  'Restart and install update': '重启并安装更新', 'Download update': '下载更新',
};
const nativeRoles = {
  cut: '剪切', copy: '复制', paste: '粘贴', delete: '删除', selectAll: '全选',
  resetZoom: '重置缩放', zoomIn: '放大', zoomOut: '缩小',
  minimize: '最小化', close: '关闭',
};
const roleLabels = {
  cut: 'Cut', copy: 'Copy', paste: 'Paste', selectAll: 'Select All',
  delete: 'Delete', resetZoom: 'Reset Zoom', zoomIn: 'Zoom In',
  zoomOut: 'Zoom Out', minimize: 'Minimize', close: 'Close',
};
const nativeUpdated = edit(header.files.dist.files['index.js'], 'dist/index.js', (source) => {
  const start = source.indexOf('const menuFileFull = ');
  const end = source.indexOf('// src/electron/menus/tray-menu-dev.ts', start);
  if (start < 0 || end < 0) throw new Error('Desktop menu definitions not found.');
  const menu = source.slice(start, end)
    .replace('const menuWindow = () => ({', 'const menuWindow = () => ({ label: "Window",')
    .replace(/"([^"\r\n]+)"/g, (match, label) => {
      if (!Object.hasOwn(nativeMenu, label)) return match;
      const localized = language === 'Chinese' ? nativeMenu[label] : advancedTranslations[label];
      return localized ? JSON.stringify(localized) : match;
    })
    .replace(/role\("([A-Za-z]+)"\)/g, (match, role) => {
      const label = language === 'Chinese' ? nativeRoles[role] : translations[roleLabels[role]];
      return label ? `role("${role}", ${JSON.stringify(label)})` : match;
    });
  return source.slice(0, start) + menu + source.slice(end);
});
if (!nativeUpdated) throw new Error('Desktop menu translations were not applied.');

const json = Buffer.from(JSON.stringify(header));
const alignment = (4 - (json.length % 4)) % 4;
const prefix = Buffer.alloc(16);
prefix.writeUInt32LE(4, 0);
prefix.writeUInt32LE(8 + json.length + alignment, 4);
prefix.writeUInt32LE(4 + json.length + alignment, 8);
prefix.writeUInt32LE(json.length, 12);
const patched = Buffer.concat([prefix, json, Buffer.alloc(alignment), payload, ...updated]);
fs.writeFileSync(output, patched, { flag: 'wx' });
console.log(`SHA256: ${sha256(patched)}`);
console.log(output);
