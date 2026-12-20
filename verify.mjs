// Run from a clean checkout. Node and MoonBit are the only prerequisites.
import { spawnSync } from 'node:child_process';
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
