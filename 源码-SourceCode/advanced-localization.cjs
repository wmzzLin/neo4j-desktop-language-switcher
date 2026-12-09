const fs = require('node:fs');
const path = require('node:path');

const columns = ['Chinese', 'Russian', 'French', 'German', 'Japanese'];
const locations = require('./advanced-display-literals.json');

function readTable(name, fields, column, translations) {
  const lines = fs.readFileSync(path.join(__dirname, name), 'utf8').trimEnd().split(/\r?\n/);
  const seen = new Set();
  for (const line of lines) {
    const parts = line.split('\t');
    const english = parts[0];
    if (parts.length !== fields || parts.some((text) => !text) || seen.has(english)) {
      throw new Error(`Invalid translation row in ${name}: ${english}`);
    }
    seen.add(english);
    const translated = parts[column];
    const tokens = (text) => [...text.matchAll(/\{(\d+)\}/g)].map((m) => m[1]).join(',');
    if (tokens(english) !== tokens(translated)) {
      throw new Error(`Interpolation differs in ${name}: ${english}`);
    }
    translations[english] = translated;
  }
}

function loadAdvancedTranslations(language, base) {
  const column = columns.indexOf(language) + 1;
  if (!column) throw new Error(`Unsupported locale: ${language}`);
  const translations = Object.assign(Object.create(null), base);
  readTable('advanced-translations.tsv', 6, column, translations);
  if (language === 'Chinese') readTable('advanced-zh-CN.tsv', 2, 1, translations);
  return translations;
}

function translateFile(name, source, translations) {
  let endOfPrevious = 0;
  let count = 0;
  const output = [];
  for (const [start, end, key, expressions] of locations[name] ?? []) {
    const normalized = key.trim();
    const spacing = normalized !== key;
    const translated = translations[key] ?? (spacing ? translations[normalized] : undefined);
    if (!translated || translated === key) continue;

    if (start < endOfPrevious || end > source.length || !['"', "'", '`'].includes(source[start])) {
      throw new Error(`Invalid localization location in ${name}: ${key}`);
    }
    const replacement = spacing && !Object.hasOwn(translations, key)
      ? key.slice(0, key.indexOf(normalized)) + translated + key.slice(key.indexOf(normalized) + normalized.length)
      : translated;
    output.push(source.slice(endOfPrevious, start));
    if (expressions) {
      const escaped = replacement.replace(/[\\`]/g, '\\$&').replace(/\$\{/g, '\\${');
      const template = escaped.replace(/\{(\d+)\}/g, (match, index) => {
        if (index >= expressions.length) throw new Error(`Invalid interpolation in ${key}`);
        return '${' + expressions[index] + '}';
      });
      output.push('`' + template + '`');
    } else {
      output.push(JSON.stringify(replacement));
    }
    endOfPrevious = end;
    count++;
  }
  output.push(source.slice(endOfPrevious));
  return { text: output.join(''), count };
}

module.exports = { loadAdvancedTranslations, translateFile, files: Object.keys(locations) };
