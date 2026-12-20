// Produce one offline page from the MoonBit JS library. No runtime network requests.
import { readFileSync, writeFileSync } from 'node:fs';
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8').replaceAll('\r\n', '\n');
const source = read('./_build/js/release/build/cmd/web/web.js');
const binding = source.match(/export\s*\{\s*([\w$]+)(?:\s+as\s+analyze)?\s*\}/);
if (!binding || source.toLowerCase().includes('</script')) throw Error('Unexpected compiler output');
const core = source.replace(binding[0], '') + '\nreturn ' + binding[1];
const notices = ['LICENSE','third_party/moonbit-core-LICENSE','third_party/moonbit-core-NOTICE'].map(read).join('\n');
const samples = Object.fromEntries(['orders','lookup','stable','invalid']
  .map(name => [name, read('./examples/' + name + '.csv').trim()]));
const html = read('./ui/template.html')
  .replace('<!-- LICENSES -->', () => '<!--\n' + notices.replaceAll('-->', '-- >') + '\n-->')
  .replace('/* CORE */', () => core)
  .replace('/* SAMPLES */', () => JSON.stringify(samples).replaceAll('<', '\\u003c'));
writeFileSync(new URL('./TurnPair.html', import.meta.url), html);
