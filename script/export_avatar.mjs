// Copy the built Avatar Lab page and its Vite asset graph to the koroo site.
// The dashboard's server and project data are never published.
import { copyFile, mkdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const [output, buildDir] = process.argv.slice(2);
if (!output) throw new Error('Usage: node script/export_avatar.mjs /path/to/koroo-blog [vite-output-dir]');

const publicDir = buildDir ? pathToFileURL(path.resolve(buildDir) + path.sep) : new URL('../public/', import.meta.url);
await readFile(path.join(output, 'app/fizzdeck/avatar/route.ts'));

const manifest = JSON.parse(await readFile(new URL('.vite/manifest.json', publicDir), 'utf8'));
const files = new Set();
const visited = new Set();

function collect(key) {
  if (visited.has(key)) return;
  visited.add(key);
  const item = manifest[key];
  if (!item) throw new Error(`Missing avatar manifest entry: ${key}`);
  for (const file of [item.file, ...(item.css || []), ...(item.assets || [])]) files.add(file);
  for (const dependency of [...(item.imports || []), ...(item.dynamicImports || [])]) collect(dependency);
}

collect('avatar.html');

const html = await readFile(new URL('avatar.html', publicDir), 'utf8');
for (const match of html.matchAll(/(?:src|href)="\/(assets\/[^"?#]+)"/g)) files.add(match[1]);

for (const file of files) {
  if (!/^assets\/[\w.-]+$/.test(file)) throw new Error(`Unexpected avatar asset: ${file}`);
  const destination = path.join(output, 'public', file);
  await mkdir(path.dirname(destination), { recursive: true });
  await copyFile(new URL(file, publicDir), destination);
}

await copyFile(new URL('avatar.html', publicDir), path.join(output, 'app/fizzdeck/avatar.html'));
console.log(`Exported avatar.html and ${files.size} assets.`);
