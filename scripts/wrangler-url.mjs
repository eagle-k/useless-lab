// Print the public URL from Wrangler's machine-readable output file.
// Usage: node scripts/wrangler-url.mjs <output.ndjson> <deploy|version-upload>
import { readFileSync } from 'node:fs';

const [file, type] = process.argv.slice(2);
if (!file || !['deploy', 'version-upload'].includes(type)) {
  console.error(
    'Usage: node scripts/wrangler-url.mjs <output.ndjson> <deploy|version-upload>',
  );
  process.exit(2);
}

const entry = readFileSync(file, 'utf8')
  .split('\n')
  .filter((line) => line.trim() !== '')
  .map((line) => JSON.parse(line))
  .findLast((candidate) => candidate.type === type);

const url =
  type === 'deploy'
    ? entry?.targets?.find((target) => target.startsWith('https://'))
    : (entry?.preview_alias_url ?? entry?.preview_url);

if (!url) {
  console.error(
    type === 'deploy'
      ? 'Wrangler reported no workers.dev URL. Check workers_dev in wrangler.jsonc.'
      : 'Wrangler reported no preview URL. Deploy to production once so preview_urls takes effect, then rerun.',
  );
  process.exit(1);
}

console.log(url);
