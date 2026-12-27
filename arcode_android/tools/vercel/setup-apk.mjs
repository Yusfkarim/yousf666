import { mkdir, readFile, writeFile } from 'node:fs/promises';

// Runs on Vercel at build time: fetches the signed APK published in docs/ and
// copies it, next to the landing page, into the deployment output. Mirrors are
// tried in order so one blocked host cannot break the build.
const FILE = process.env.APK_FILE || 'arcode-mobile-1.0.5.apk';
const SOURCES = [
  `https://github.com/Yusfkarim/yousf666/raw/main/docs/${FILE}`,
  `https://cdn.jsdelivr.net/gh/Yusfkarim/yousf666@main/docs/${FILE}`,
  `https://raw.githack.com/Yusfkarim/yousf666/main/docs/${FILE}`
];

await mkdir('apk-out', { recursive: true });
await writeFile('apk-out/index.html', await readFile('index.html'));

let saved = false;
for (const url of SOURCES) {
  try {
    const response = await fetch(url, { redirect: 'follow' });
    if (!response.ok) {
      console.log('skip', response.status, url);
      continue;
    }
    const bytes = Buffer.from(await response.arrayBuffer());
    if (bytes.length < 150000) {
      console.log('too small', bytes.length, url);
      continue;
    }
    await writeFile(`apk-out/${FILE}`, bytes);
    console.log('saved', bytes.length, 'bytes from', url);
    saved = true;
    break;
  } catch (error) {
    console.log('failed', url, error.message);
  }
}

if (!saved) {
  console.error('no source reachable');
  process.exit(1);
}
