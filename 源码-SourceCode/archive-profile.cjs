const { createHash } = require('node:crypto');
const profiles = require('./DesktopVersions.json');

const sha256 = (data) => createHash('sha256').update(data).digest('hex');

function identifyArchive(data) {
  const hash = sha256(data);
  const identified = Object.entries(profiles).find(([, profile]) => profile.EnglishHash === hash);
  if (!identified) {
    throw new Error('Expected a supported original Neo4j Desktop Windows x64 archive.');
  }
  return { version: identified[0], ...identified[1] };
}

module.exports = { identifyArchive, sha256 };
