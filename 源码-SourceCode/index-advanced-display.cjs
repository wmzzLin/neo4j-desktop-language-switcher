const fs = require('node:fs');
const path = require('node:path');
const { createHash } = require('node:crypto');

const [original, typescriptPath = 'typescript'] = process.argv.slice(2);
if (!original) throw new Error('Provide the original Neo4j Desktop 2.3.2 Windows x64 app.asar.');
const ts = require(typescriptPath);
const archive = fs.readFileSync(original);
if (createHash('sha256').update(archive).digest('hex') !== '201a21870b41fcccf5ad6acb14bd1a74adacbad3f0fd743af87231835c800ac7') {
  throw new Error('Unexpected original archive.');
}
const header = JSON.parse(archive.toString('utf8', 16, 16 + archive.readUInt32LE(12)));
const data = archive.subarray(8 + archive.readUInt32LE(4));
const assets = header.files.src.files.assets.files.public.files.assets.files;
const keys = new Set([
  'children', 'label', 'title', 'placeholder', 'description', 'tooltip', 'header', 'alt',
  'aria-label', 'aria-description', 'aria-valuetext', 'ariaLabel', 'helperText',
  'hint', 'message', 'caption', 'emptyMessage', 'buttonText', 'confirmText', 'loadingText',
  'subtitle', 'subTitle', 'emptyStateText', 'headerName', 'tooltipText', 'successMessage',
  'errorMessage', 'dialogTitle', 'text', 'labelText', 'titleText', 'confirmLabel', 'cancelLabel', 'emptyText',
]);
const modules = /^(advanced-grid|aura-.*-page|auth-log-modal|community-punch-out-modal|cypher-reference-tab|dbms-action-message|desktop-main|index-87|migrate-dbmss-banner|neo4j-version-select|nx-view|open-path-button|page-boundary|page-wrappers|plugins|progress-task-list|project-|projects-|security|src\.|stats-and-monitoring|upgrade|use-desktop-toast|use-toggle-dbms-run-status|widget-settings)/;
const table = (name) => fs.readFileSync(path.join(__dirname, name), 'utf8').trimEnd().split(/\r?\n/).map((row) => row.split('\t')[0]);
const translated = new Set([
  ...Object.keys(require('./neo4j-desktop-zh-CN.json')),
  ...table('neo4j-desktop-translations.tsv'),
  ...table('advanced-translations.tsv'),
  ...table('advanced-zh-CN.tsv'),
]);

function candidates(file, text) {
  const source = ts.createSourceFile(file, text, ts.ScriptTarget.Latest, true, ts.ScriptKind.JS);
  const locations = [];
  function add(node, prop) {
    if (ts.isConditionalExpression(node)) {
      add(node.whenTrue, prop);
      add(node.whenFalse, prop);
    } else if (ts.isArrayLiteralExpression(node)) {
      for (const item of node.elements) add(item, prop);
    } else if (ts.isParenthesizedExpression(node)) {
      add(node.expression, prop);
    } else if (ts.isBinaryExpression(node)) {
      const token = node.operatorToken.kind;
      if (token === ts.SyntaxKind.BarBarToken || token === ts.SyntaxKind.QuestionQuestionToken) {
        add(node.left, prop);
        add(node.right, prop);
      } else if (token === ts.SyntaxKind.AmpersandAmpersandToken || token === ts.SyntaxKind.CommaToken) {
        add(node.right, prop);
      }
    } else if (ts.isTemplateExpression(node)) {
      const key = node.head.text + node.templateSpans.map((span, i) => '{' + i + '}' + span.literal.text).join('');
      if (translated.has(key) || translated.has(key.trim())) {
        const expressions = node.templateSpans.map((span) => span.expression.getText(source));
        locations.push([node.getStart(source), node.end, key, expressions]);
      }
    } else if (ts.isStringLiteralLike(node) && (translated.has(node.text) || translated.has(node.text.trim()))) {
      locations.push([node.getStart(source), node.end, node.text]);
    }
  }

  const pending = [source];
  while (pending.length) {
    const node = pending.pop();
    if (ts.isPropertyAssignment(node) && (ts.isIdentifier(node.name) || ts.isStringLiteralLike(node.name))) {
      const prop = node.name.text;
      // This bundle contains API and Cypher reference metadata as well as UI.
      const referenceMetadata = file.startsWith('src.IXtz-') && ['description', 'text', 'title', 'message', 'label'].includes(prop);
      if (keys.has(prop) && !referenceMetadata) add(node.initializer, prop);
    }
    ts.forEachChild(node, (child) => { pending.push(child); });
  }
  locations.sort((a, b) => a[0] - b[0] || b[1] - a[1]);
  let end = 0;
  return locations.filter((location) => {
    if (location[0] < end) return false;
    end = location[1];
    return true;
  });
}

const edits = Object.create(null);
for (const [file, entry] of Object.entries(assets)) {
  if (!modules.test(file) || !file.endsWith('.js') || entry.unpacked) continue;
  const start = Number(entry.offset);
  const locations = candidates(file, data.toString('utf8', start, start + entry.size));
  if (locations.length) edits[file] = locations;
}
const entries = Object.entries(edits).map(([file, rows]) =>
  '  ' + JSON.stringify(file) + ': [\n' + rows.map((row) => '    ' + JSON.stringify(row)).join(',\n') + '\n  ]');
fs.writeFileSync(path.join(__dirname, 'advanced-display-literals.json'), '{\n' + entries.join(',\n') + '\n}\n');
console.log(Object.keys(edits).length + ' renderer modules, ' + Object.values(edits).flat().length + ' indexed display literals.');

