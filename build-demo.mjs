// Produce one offline page from the MoonBit JS library. No runtime network requests.
import { readFileSync, writeFileSync } from 'node:fs';
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8').replaceAll('\r\n', '\n');
const source = read('./_build/js/release/build/cmd/web/web.js');
const binding = source.match(/export\s*\{([^}]+)\}\s*;?\s*$/);
if (!binding || source.toLowerCase().includes('</script')) throw Error('Unexpected compiler output');
const symbols = new Map();
for(const token of binding[1].split(',')){
  const m=token.trim().match(/^([\w$]+)(?:\s+as\s+([\w$]+))?$/);
  if(!m) throw Error('Unsupported JS export');
  symbols.set(m[2] || m[1], m[1]);
}
if (!symbols.has('analyze') || !symbols.has('sampleLookup')) throw Error('Missing MoonBit exports');
const core = source.slice(0,binding.index) + '\nreturn {analyze: ' + symbols.get('analyze') +
  ', sampleLookup: '+symbols.get('sampleLookup')+'};';
const notices = ['LICENSE','third_party/moonbit-core-LICENSE','third_party/moonbit-core-NOTICE'].map(read).join('\n');
const samples = Object.fromEntries(['orders','lookup','stable','invalid']
  .map(name => [name, read('./examples/' + name + '.csv').trim()]));
const html = read('./ui/template.html')
  .replace('<!-- LICENSES -->', () => '<!--\n' + notices.replaceAll('-->', '-- >') + '\n-->')
  .replace('/* CORE */', () => core)
  .replace('/* SAMPLES */', () => JSON.stringify(samples).replaceAll('<', '\\u003c'));
writeFileSync(new URL('./TurnPair.html', import.meta.url), html);
