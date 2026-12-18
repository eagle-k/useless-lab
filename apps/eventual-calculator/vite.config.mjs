import { defineConfig } from 'vite';
import { fileURLToPath } from 'node:url';
import purescriptPlugin from '../../scripts/purescript-plugin.mjs';

export default defineConfig({
  root: fileURLToPath(new URL('.', import.meta.url)),
  base: './',
  plugins: [purescriptPlugin()],
  build: { assetsInlineLimit: 0 },
});
