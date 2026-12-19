import { defineConfig } from '@playwright/test';
import { fileURLToPath } from 'node:url';

export default function appPlaywrightConfig(appURL) {
  const appRoot = fileURLToPath(new URL('.', appURL));

  // Set SMOKE_BASE_URL to test a deployed site instead of the local build.
  const deployedURL = process.env.SMOKE_BASE_URL;
  const localURL = 'http://127.0.0.1:4173';

  return defineConfig({
    testDir: fileURLToPath(new URL('./smoke/', appURL)),
    forbidOnly: !!process.env.CI,
    // A freshly uploaded Worker can take a moment to answer everywhere.
    retries: deployedURL ? 2 : 0,
    use: {
      baseURL: deployedURL ?? localURL,
      browserName: 'chromium',
      trace: 'retain-on-failure',
    },
    webServer: deployedURL
      ? undefined
      : {
          cwd: appRoot,
          command:
            'npm run preview -- --host 127.0.0.1 --port 4173 --strictPort',
          url: localURL,
          reuseExistingServer: false,
        },
  });
}
