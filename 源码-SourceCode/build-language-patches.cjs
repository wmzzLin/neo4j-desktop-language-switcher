const { createHash } = require('node:crypto');
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');

const [originalPath, stage] = process.argv.slice(2);
const sha256 = (data) => createHash('sha256').update(data).digest('hex');
const original = fs.readFileSync(originalPath);
const englishHash = '201a21870b41fcccf5ad6acb14bd1a74adacbad3f0fd743af87231835c800ac7';
if (sha256(original) !== englishHash) {
  throw new Error('Expected the English Neo4j Desktop 2.3.2 Windows x64 archive.');
}
const originalHeaderLength = 8 + original.readUInt32LE(4);
const originalPayload = original.subarray(originalHeaderLength);
const patchFolder = path.join(stage, 'patches');
fs.mkdirSync(patchFolder);
const manifest = {};
for (const language of ['Chinese', 'Russian', 'French', 'German', 'Japanese']) {
  const temporary = path.join(stage, language + '.asar');
  try {
    const build = spawnSync(process.execPath, [
      path.join(__dirname, 'build-neo4j-desktop-zh-CN.cjs'), originalPath, temporary, language,
    ], { stdio: 'inherit' });
    if (build.error) throw build.error;
    if (build.status !== 0) throw new Error('Failed to build ' + language + '.');
    const translated = fs.readFileSync(temporary);
    const headerLength = 8 + translated.readUInt32LE(4);
    const suffixStart = headerLength + originalPayload.length;
    if (!translated.subarray(headerLength, suffixStart).equals(originalPayload)) {
      throw new Error('The localized archive changed the original payload.');
    }
    const size = Buffer.alloc(4);
    size.writeUInt32LE(headerLength);
    const prefix = translated.subarray(0, headerLength);
    const suffix = translated.subarray(suffixStart);
    const patch = Buffer.concat([size, prefix, suffix]);
    const hash = sha256(translated);
    if (language === 'Chinese' && hash !== '6252f9afef8471f5dedbc29939ab7162d6b2881be2e6b038b9c3db5799a692f2') {
      throw new Error('The Chinese archive no longer matches the existing language pack.');
    }
    fs.writeFileSync(path.join(patchFolder, language + '.patch'), patch, { flag: 'wx' });
    manifest[language] = { ArchiveHash: hash, PatchHash: sha256(patch) };
  } finally {
    if (fs.existsSync(temporary)) fs.unlinkSync(temporary);
  }
}
fs.writeFileSync(path.join(stage, 'LanguagePatches.json'), JSON.stringify(manifest, null, 2) + '\n', { flag: 'wx' });
