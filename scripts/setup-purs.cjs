const { copyFileSync, readFileSync, rmSync } = require('node:fs');
const path = require('node:path');

// Spago must spawn a native executable on Windows, where .cmd shims fail.
if (process.platform === 'win32') {
  const source = require.resolve('purescript/purs.bin');
  const destination = path.join(
    __dirname,
    '..',
    'node_modules',
    '.bin',
    'purs.exe',
  );
  let matches = false;
  try {
    matches = readFileSync(source).equals(readFileSync(destination));
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
  }
  // Windows locks running executables. Leave an identical compiler in place.
  if (!matches) {
    try {
      copyFileSync(source, destination);
    } catch (error) {
      if (error.code === 'EBUSY' || error.code === 'EPERM') {
        throw new Error(
          'Cannot update purs.exe while it is locked. Stop the running PureScript compiler or language server, then rerun node scripts/setup-purs.cjs.',
          { cause: error },
        );
      }
      throw error;
    }
  }
  // Spago prefers purs.cmd when present, even though compilation cannot spawn it.
  rmSync(path.join(__dirname, '..', 'node_modules', '.bin', 'purs.cmd'), {
    force: true,
  });
  // Executable lookup can select npm's Unix shell shim before purs.exe.
  rmSync(path.join(__dirname, '..', 'node_modules', '.bin', 'purs'), {
    force: true,
  });
}
