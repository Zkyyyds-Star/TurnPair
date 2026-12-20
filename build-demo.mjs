// Bundle the MoonBit JS artifact into a stand-alone local HTML file. No runtimes or CDN calls.
import { readFileSync, writeFileSync } from 'node:fs';
const read = p => readFileSync(new URL(p, import.meta.url), 'utf8');
const source = read('./_build/js/release/build/cmd/web/web.js');
const binding = source.match(/export\s*\{\s*([\w$]+)(?:\s+as\s+analyze)?\s*\}/);
if (!binding || source.toLowerCase().includes('</script')) throw new Error('Unexpected compiler output');
const core = source.replace(binding[0], '') + '\nreturn ' + binding[1];
const notices = ['LICENSE','third_party/moonbit-core-LICENSE','third_party/moonbit-core-NOTICE'].map(read).join('\n');
const html = read('./ui/template.html')
  .replace('<!-- LICENSES -->', () => '<!--\n' + notices.replaceAll('-->', '-- >') + '\n-->')
  .replace('/* CORE */', () => core)
  .replace('/* SAMPLES */', () => JSON.stringify(['crossover', 'stable'].map(n=>read('./examples/'+n+'.csv').trim())));
writeFileSync(new URL('./TurnPair.html', import.meta.url), html);

