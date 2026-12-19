import { defineConfig } from 'vite';
import { fileURLToPath } from 'node:url';
import purescriptPlugin from './purescript-plugin.mjs';

export default function appViteConfig(appURL) {
  return defineConfig({
    root: fileURLToPath(new URL('.', appURL)),
    base: './',
    plugins: [purescriptPlugin()],
    build: { assetsInlineLimit: 0 },
  });
}
