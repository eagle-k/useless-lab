const { readFileSync, writeFileSync } = require('node:fs');
const path = require('node:path');

// Spago 1.0.6 bundles tar and glob: npm overrides alone do not replace the
// executable's embedded copies. Redirect its two call sites to patched packages.
const bundlePath = require.resolve('spago');
const packagePath = path.join(path.dirname(bundlePath), '..', 'package.json');
const { version } = JSON.parse(readFileSync(packagePath, 'utf8'));
if (version !== '1.0.6') {
  throw new Error(
    'Review and remove the Spago 1.0.6 security workaround before upgrading Spago.',
  );
}

const imports = [
  'import { extractSync as securityPatchedExtract } from "tar";',
  'import { globSync as securityPatchedGlobSync } from "glob";',
].join('\n');
const replacements = [
  [
    'var extractImpl = (onError, onSuccess, cwd6, filename) => () => {\n  try {\n    So({',
    'var extractImpl = (onError, onSuccess, cwd6, filename) => () => {\n  try {\n    securityPatchedExtract({',
  ],
  ['return globSync(pattern);', 'return securityPatchedGlobSync(pattern);'],
];

const original = readFileSync(bundlePath, 'utf8');
let patched = original;
const installed = original.includes(imports);
for (const [before, after] of replacements) {
  const expected = installed ? after : before;
  if (patched.split(expected).length !== 2) {
    throw new Error(
      'Unexpected Spago bundle; refusing to apply an incomplete security workaround.',
    );
  }
  if (!installed) patched = patched.replace(before, after);
}
if (!installed) {
  const headerEnd = patched.indexOf('\n');
  patched = `${patched.slice(0, headerEnd + 1)}${imports}\n${patched.slice(headerEnd + 1)}`;
  writeFileSync(bundlePath, patched);
}
