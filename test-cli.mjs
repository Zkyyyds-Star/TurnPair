import { spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { strict as assert } from 'node:assert';
import { fileURLToPath } from 'node:url';
import { analyze } from './_build/js/release/build/cmd/web/web.js';

const root = fileURLToPath(new URL('.', import.meta.url));
const check = (limit, path, input) => {
  const result = spawnSync(process.execPath, ['cli.mjs', String(limit), path], {
    cwd: root, encoding: 'utf8', input
  });
  assert.equal(result.stderr, '');
  return [result.status, JSON.parse(result.stdout)];
};

for (const [example, goal, verdict, expected] of [
  ['crossover',20,'split',1],
  ['stable',20,'pass',0],
]) {
  const [code, r] = check(goal, 'examples/' + example + '.csv');
  assert.equal(r.verdict,verdict);
  assert.equal(code,expected);
}
assert.equal(check(20,'-','x,BA,1,5')[1].verdict,'insufficient');
assert.equal(check(20,'-','x,BA,1,0')[0],2);
assert.equal(check(20,'-','\uFEFFid,order,first,second\r\n1,AB,5,1')[1].ab.hits,1);

// Cross-check the generated JS with an independent BigInt oracle.
let seed = 17;
function next() {
  seed = (Math.imul(seed,1664525) + 1013904223) >>> 0;
  return seed % 2147483647 + 1;
}
for (let k=0;k<200;k++) {
  const goal=next()%100+1, entries=[], lines=[];
  for(let i=0;i<(k%21)+1;i++) {
    const a=next(), b=next(), order=next()%2 ? 'AB' : 'BA';
    entries.push({a:BigInt(a),b:BigInt(b),order});
    lines.push([i,order,...(order==='AB' ? [a,b] : [b,a])].join(','));
  }
  const r=JSON.parse(analyze(lines.join('\n'),goal));
  for(const key of ['ab','ba','pooled']){
    const list=entries.filter(e=>key==='pooled'||e.order===key.toUpperCase());
    const group=r[key];
    assert.equal(group.count,list.length);
    assert.equal(group.hits,list.filter(x=>x.b*100n<=x.a*BigInt(goal)).length);
    const mid=group.upper_median;
    if(!list.length) {assert.equal(mid,undefined);continue}
    const below=list.filter(x=>x.b*BigInt(mid.a)<x.a*BigInt(mid.b)).length;
    const above=list.filter(x=>x.b*BigInt(mid.a)>x.a*BigInt(mid.b)).length;
    assert.ok(below<=Math.floor(list.length/2) && above<Math.ceil(list.length/2));
  }
}
const page=readFileSync(new URL('./TurnPair.html',import.meta.url),'utf8');
assert.ok(page.includes('相同耗时，换顺序') && !page.includes('/* CORE */'));
console.log('CLI examples and input validation OK. Checked 200 paired datasets against BigInt.');


const [suiteExit, suite] = check(20, 'examples/orders.csv');
assert.equal(suiteExit, 1);
assert.equal(suite.all_passed, false);
assert.deepEqual(suite.scenarios.map(s => s.report.verdict), ['split', 'pass']);
assert.deepEqual(suite.scenarios.map(s => s.report.pooled_masks_failure), [true, false]);
assert.deepEqual(suite.scenarios[0].report.ba.miss_ids, ['2', '4']);
const header = 'scenario,id,order,first,second\n';
assert.equal(check(20, '-', header)[0], 1);
const pass = readFileSync(new URL('examples/stable.csv', import.meta.url), 'utf8')
  .trim().split(/\r?\n/).slice(1).map(line => 'test,' + line).join('\n');
assert.equal(check(20, '-', header+pass)[0], 0);
assert.equal(check(20, '-', header+pass+'\nx,x,AB,1,1')[0], 1);
const [badCode, bad] = check(20, 'examples/invalid.csv');
assert.equal(badCode, 2);
assert.match(bad.error, /^line 3: duplicate/);
assert.deepEqual(check(100, 'examples/lookup.csv')[1].scenarios.map(s=>s.report.verdict), ['miss', 'pass']);
console.log('Mixed scenarios, failed IDs, partial input, exit codes and recorded lookup data OK.');

// Exercise the actual embedded build without a DOM or extra npm libraries.
const {runInNewContext} = await import('node:vm');
const embedded = page.split('function createEngine() {')[1].split('}\nconst {analyze} = createEngine();')[0];
const {analyze:fromPage,sampleLookup} = runInNewContext('(() => {' + embedded + '})()', { TextDecoder, TextEncoder, performance });
const live = JSON.parse(fromPage(sampleLookup(),100));
assert.deepEqual(live.scenarios.map(s=>s.report.pairs.length),[12,12]);
for (const [name, goal] of [['orders',20],['lookup',100],['stable',20],['invalid',20]]) {
  const csv = readFileSync(new URL('examples/' + name + '.csv', import.meta.url),'utf8');
  assert.deepEqual(JSON.parse(fromPage(csv,goal)), JSON.parse(analyze(csv,goal)));
}
assert.ok(!/<(?:script|link|img)[^>]+(?:src|href)=["']https?:/i.test(page));
console.log('Embedded offline module matches the CLI on all four fixtures.');

const gate = (...flags) => spawnSync(process.execPath, ['cli.mjs','20','-',...flags],
  {cwd:root,encoding:'utf8',input:header+pass});
const absent = gate('--require','test','--require','nightly');
assert.equal(absent.status,1);
assert.deepEqual(JSON.parse(absent.stdout).missing_scenarios,['nightly']);
assert.equal(JSON.parse(absent.stdout).gate_passed,false);
assert.equal(gate('--require','test').status,0);
assert.equal(gate('--require').status,2);
assert.match(gate('--summary','--require','nightly').stdout,/BLOCKED[\s\S]*Missing required scenarios: .*nightly/);
assert.match(gate('--summary').stdout,/PASS[\s\S]*AB 3\/3  BA 3\/3/);
const nonUtf = spawnSync(process.execPath, ['cli.mjs','20','-'],{cwd:root,input:Buffer.from([0xff,0xfe])});
assert.equal(nonUtf.status,2);
console.log('Missing workload gates, summaries and strict UTF-8 validation OK.');
