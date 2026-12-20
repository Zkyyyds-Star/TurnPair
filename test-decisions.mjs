// Differential check. The reference uses direct enumeration (no sort, median
// or precomputed deletion formula) and the public JS export of the MoonBit code.
import assert from 'node:assert/strict';
import {analyze} from './_build/js/release/build/cmd/web/web.js';

function group(order, size, hits) {
  return Array.from({length:size}, (_, i) => {
    const a = [100, 199, 2147483646][i % 3];
    const b = i < hits ? Math.floor(a/5) : i === hits ? Math.floor(a/5)+1 : a+1;
    return {id:order + i,order,a,b};
  });
}
function votes(rows, limit) {
  let yes = 0;
  for (const r of rows) if (100n*BigInt(r.b) <= BigInt(r.a)*BigInt(limit)) yes++;
  return yes > rows.length-yes;
}
function minCap(ok) {
  for (let limit=1;limit<=100;limit++) if(ok(limit)) return limit;
  return undefined;
}
function expectedCritical(rows) {
  if (rows.length <= 3) return [];
  return rows.filter(row => votes(rows.filter(r=>r!==row),20) !== votes(rows,20)).map(row=>row.id);
}
const cases=[];
for (let n=0;n<=9;n++) for (let hit=0;hit<=n;hit++) cases.push([n,hit]);
const totals={pass:0,miss:0,split:0,insufficient:0};
for (const [na,ha] of cases) for (const [nb,hb] of cases) {
  const ab = group('AB',na,ha), ba = group('BA',nb,hb);
  const rows = [...ab,...ba];
  const csv = rows.map(r => [r.id,r.order,...(r.order==='AB'?[r.a,r.b]:[r.b,r.a])].join(',')).join('\n');
  const report=JSON.parse(analyze(csv,20));
  const enough = na>=3 && nb>=3;
  const count = Number(votes(ab,20)) + Number(votes(ba,20));
  const expected = enough ? ['miss','split','pass'][count] : 'insufficient';
  const context = 'AB '+ha+'/'+na+' BA '+hb+'/'+nb;
  assert.equal(report.error,undefined,context);
  assert.equal(report.verdict,expected,context);
  assert.equal(report.pooled_masks_failure,enough && count<2 && votes(rows,20),context);
  for (const [g,items] of [[report.ab,ab],[report.ba,ba],[report.pooled,rows]]) {
    assert.deepEqual(g.critical_ids,expectedCritical(items),context);
    assert.equal(g.min_limit,items.length<3 ? undefined : minCap(k=>votes(items,k)),context);
  }
  assert.equal(report.min_limit,enough ? minCap(k=>votes(ab,k) && votes(ba,k)) : undefined,context);
  totals[expected]++;
}
console.log('Reference decisions, thresholds, deletion sensitivity and pooling flags:',cases.length**2,totals);
