import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const workspace = fileURLToPath(new URL('../', import.meta.url));
const output = path.join(workspace, 'output');
const spago = path.join(workspace, 'node_modules/spago/bin/bundle.js');

// Vite owns both the watcher and compiler lifetime. Builds never overlap;
// edits made during compilation schedule one more build.
export default function purescriptPlugin() {
  return {
    name: 'purescript-watch',
    apply: 'serve',
    config() {
      return {
        server: {
          watch: {
            // Imported generated modules must not trigger HMR mid-build.
            ignored: (filename) => {
              const relative = path.relative(output, filename);
              return (
                relative === '' ||
                (relative !== '..' &&
                  !relative.startsWith(`..${path.sep}`) &&
                  !path.isAbsolute(relative))
              );
            },
          },
        },
      };
    },
    configureServer(server) {
      const sources = [
        path.join(server.config.root, 'src'),
        path.join(workspace, 'packages'),
      ];
      let child;
      let timer;
      let pending = false;
      let closed = false;

      function compile() {
        if (closed || child || !pending) return;
        pending = false;
        server.config.logger.info('PureScript: building…');
        child = spawn(process.execPath, [spago, 'build', '--strict'], {
          cwd: server.config.root,
          stdio: 'inherit',
          windowsHide: true,
        });
        child.on('error', (error) => {
          server.config.logger.error(`PureScript: ${error.message}`);
        });
        child.on('close', (code) => {
          child = undefined;
          if (closed) return;
          if (code === 0) {
            // Ignored output changes do not invalidate Vite's transform cache.
            server.environments.client.moduleGraph.invalidateAll();
            server.ws.send({ type: 'full-reload' });
          } else
            server.config.logger.error(
              'PureScript: build failed; waiting for edits.',
            );
          compile();
        });
      }

      function onChange(_event, filename) {
        if (
          !sources.some((source) => {
            const relative = path.relative(source, filename);
            return !relative.startsWith('..') && !path.isAbsolute(relative);
          })
        )
          return;
        if (!/\.(purs|js)$/.test(filename)) return;
        pending = true;
        clearTimeout(timer);
        timer = setTimeout(compile, 150);
      }

      server.watcher.add(sources);
      server.watcher.on('all', onChange);
      server.httpServer?.once('close', () => {
        closed = true;
        clearTimeout(timer);
        server.watcher.off('all', onChange);
        child?.kill();
      });
    },
  };
}
