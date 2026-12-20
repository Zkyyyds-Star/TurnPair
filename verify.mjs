// Run from a clean checkout. Node and MoonBit are the only prerequisites.
import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { strict as assert } from 'node:assert';
import { fileURLToPath } from 'node:url';
const cwd = fileURLToPath(new URL('.', import.meta.url));
const node = process.execPath;
function run(bin, args, capture = false) {
  const p = spawnSync(bin, args, { cwd, encoding: 'utf8', stdio: capture ? 'pipe' : 'inherit' });
  if (p.error) throw p.error;
  if (p.status !== 0) throw Error([bin, ...args, p.stderr, p.stdout].join(' '));
  return p.stdout;
}
const moon = (...a) => run('moon', a);
moon('version', '--all');
moon('fmt', '--check');
for (const target of ['wasm-gc', 'js']) {
  moon('check', '--target', target, '--deny-warn');
  moon('test', '--target', target, '--deny-warn');
  moon('build', 'cmd/demo', '--target', target, '--release', '--deny-warn');
}
moon('build', 'cmd/web', '--target', 'js', '--release', '--deny-warn');
run(node, ['build-demo.mjs']);
run(node, ['test-cli.mjs']);
run(node, ['test-decisions.mjs']);
const { analyze } = await import('./_build/js/release/build/cmd/web/web.js');
const results = [];
for (const target of ['wasm-gc', 'js']) {
  const output = name => run('moon', ['run', 'cmd/' + name, '--target', target, '--release'], true);
  results.push(JSON.parse(output('demo')));
  const fresh = JSON.parse(analyze(output('sample'), 100));
  assert.deepEqual(fresh.scenarios.map(s => s.name), ['front', 'wide']);
  for (const {report} of fresh.scenarios) {
    assert.equal(report.ab.count, 6);
    assert.equal(report.ba.count, 6);
    assert.deepEqual(report.pairs.map(p => p.order), Array(6).fill(['AB','BA']).flat());
  }
}
assert.deepEqual(results[0], results[1]);
assert.equal(results[0].verdict, 'split');
console.log('Cross-target demo agrees. Fresh paired timings validated on JS and Wasm-GC.');
moon('package', '--list');

// An ignored parent directory can cause moon package to emit a valid empty
// zip even when compilation succeeded. Check the actual archive manifest.
const manifest = readFileSync(new URL('moon.mod', import.meta.url), 'utf8');
const moduleField = key => manifest.match(new RegExp('^' + key + '\\s*=\\s*"([^"]+)"', 'm'))[1];
const filename = moduleField('name').replace('/','-') + '-' + moduleField('version') + '.zip';
const zip = readFileSync(new URL('_build/publish/' + filename,import.meta.url));
const end = zip.lastIndexOf(Buffer.from([0x50,0x4b,0x05,0x06]));
assert.ok(end >= 0, 'Missing ZIP end record');
const count = zip.readUInt16LE(end+10);
assert.ok(count > 0, 'Empty module package. Check whether a parent directory is ignored by Git.');
const files = new Set();
let pos = zip.readUInt32LE(end+16);
for (let i=0; i<count; i++) {
  assert.equal(zip.readUInt32LE(pos), 0x02014b50);
  const size = zip.readUInt16LE(pos+28);
  const path = zip.toString('utf8',pos+46,pos+46+size).replaceAll('\\','/');
  assert.ok(!/^(?:_build|\.toolchain|\.git|\.mooncakes)\//.test(path),path);
  if (zip.readUInt32LE(pos+24) > 0) files.add(path);
  pos += 46 + size + zip.readUInt16LE(pos+30) + zip.readUInt16LE(pos+32);
}
for (const path of ['LICENSE','README.md','moon.mod','turnpair.mbt','csv.mbt','sampler/sample.mbt',
  'lookup/record.mbt','cmd/sample/main.mbt','examples/lookup.csv','third_party/moonbit-core-NOTICE']) {
  assert.ok(files.has(path),'Missing from package: ' + path);
}
console.log('Inspected ' + files.size + ' non-empty files in ' + filename);
