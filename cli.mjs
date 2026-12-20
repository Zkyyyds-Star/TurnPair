import {readFileSync} from 'node:fs';
import {analyze} from './_build/js/release/build/cmd/web/web.js';

const [limit, path, ...extras] = process.argv.slice(2);
if (!/^(?:[1-9]\d?|100)$/.test(limit) || !path || extras.length) {
  console.error('Usage: node cli.mjs <1..100> <input.csv or ->');
  process.exitCode = 2;
} else {
  try {
    const raw = readFileSync(path === '-' ? 0 : path, 'utf8').replace(/^\uFEFF/, '');
    const json = analyze(raw, Number(limit));
    console.log(json);
    const result = JSON.parse(json);
    process.exitCode = result.error ? 2 : (result.all_passed ?? (result.verdict === 'pass')) ? 0 : 1;
  } catch (e) {
    console.error(e.message);
    process.exitCode = 2;
  }
}
