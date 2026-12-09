const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const { identifyArchive, sha256 } = require('./archive-profile.cjs');

const [firstArchive, stage, ...remaining] = process.argv.slice(2);
if (!firstArchive || !stage) throw new Error('Provide an original archive, a staging directory, and any additional original archives.');
const languages = ['Chinese', 'Russian', 'French', 'German', 'Japanese'];
const versions = Object.create(null);
for (const originalPath of [firstArchive, ...remaining]) {
  const original = fs.readFileSync(originalPath);
  const profile = identifyArchive(original);
  if (Object.hasOwn(versions, profile.version)) throw new Error('Duplicate release: ' + profile.version);
  const patchFolder = path.join(stage, 'patches', profile.version);
  fs.mkdirSync(patchFolder, { recursive: true });
  const originalPayload = original.subarray(8 + original.readUInt32LE(4));
  const patches = {};
  for (const language of languages) {
    const temporary = path.join(patchFolder, language + '.asar');
    try {
      const build = spawnSync(process.execPath, [
        path.join(__dirname, 'build-neo4j-desktop-zh-CN.cjs'), originalPath, temporary, language,
      ], { stdio: 'inherit' });
      if (build.error) throw build.error;
      if (build.status !== 0) throw new Error('Failed to build ' + profile.version + ' ' + language + '.');
      const translated = fs.readFileSync(temporary);
      const headerLength = 8 + translated.readUInt32LE(4);
      const suffixStart = headerLength + originalPayload.length;
      if (!translated.subarray(headerLength, suffixStart).equals(originalPayload)) {
        throw new Error('The localized archive changed the original payload.');
      }
      const size = Buffer.alloc(4);
      size.writeUInt32LE(headerLength);
      const patch = Buffer.concat([size, translated.subarray(0, headerLength), translated.subarray(suffixStart)]);
      fs.writeFileSync(path.join(patchFolder, language + '.patch'), patch, { flag: 'wx' });
      patches[language] = { ArchiveHash: sha256(translated), PatchHash: sha256(patch) };
    } finally {
      if (fs.existsSync(temporary)) fs.unlinkSync(temporary);
    }
  }
  versions[profile.version] = { EnglishHash: profile.EnglishHash, Patches: patches };
}
fs.writeFileSync(path.join(stage, 'LanguagePatches.json'), JSON.stringify(versions, null, 2) + '\n', { flag: 'wx' });
