import {readFileSync} from 'node:fs';
import {analyze} from './_build/js/release/build/cmd/web/web.js';

function parseOptions(args) {
  const [limit, path, ...rest] = args;
  if (!/^(?:[1-9]\d?|100)$/.test(limit) || !path) return;
  const required = new Set();
  let summary = false;
  for (let i = 0; i < rest.length; i++) {
    if (rest[i] === '--summary') summary = true;
    else if (rest[i] === '--require' && rest[i+1]?.trim() && !rest[i+1].startsWith('--')) {
      required.add(rest[++i].trim());
    } else return;
  }
  return {limit: Number(limit), path, required, summary};
}

function printSummary(scenarios, missing, limit, passed) {
  console.log('TurnPair ' + (passed ? 'PASS' : 'BLOCKED') + '   B/A <= ' + limit + '%');
  if (!scenarios.length) console.log('No measurements');
  for (const {name, report:r} of scenarios) {
    const group = g => g.hits + '/' + g.count;
    const boundary = r.min_limit != null ? r.min_limit + '%' :
      r.verdict === 'insufficient' ? 'need samples' : 'above 100%';
    console.log(JSON.stringify(name), r.verdict.toUpperCase(), ' AB', group(r.ab), ' BA', group(r.ba),
      ' pooled', group(r.pooled), ' minimum', boundary);
    if (r.pooled_masks_failure) console.log('  Warning: pooling hides an order-specific failure.');
    for (const [order, g] of [['AB',r.ab],['BA',r.ba]]) {
      if (g.count < 3) console.log(' ', order, 'additional pairs needed:', 3-g.count);
      if (g.miss_ids.length) console.log(' ', order, 'over budget:', JSON.stringify(g.miss_ids));
      if (g.critical_ids.length) console.log(' ', order, 'sensitive to removal:', JSON.stringify(g.critical_ids));
    }
  }
  if (missing.length) console.log('Missing required scenarios:', JSON.stringify(missing));
}

const options = parseOptions(process.argv.slice(2));
if (!options) {
  console.error('Usage: node cli.mjs <1..100> <input.csv or -> [--summary] [--require NAME]...');
  process.exitCode = 2;
} else {
  try {
    const {limit, path, required, summary} = options;
    const raw = new TextDecoder('utf-8',{fatal:true}).decode(readFileSync(path === '-' ? 0 : path));
    const result = JSON.parse(analyze(raw, limit));
    if (result.error) {
      console.log(summary ? 'Invalid input: '+JSON.stringify(result.error) : JSON.stringify(result));
      process.exitCode = 2;
    } else {
      const scenarios = result.scenarios ?? [{name:'default',report:result}];
      const present = new Set(scenarios.map(s=>s.name));
      const missing = Array.from(required).filter(name=>!present.has(name));
      const passed = (result.all_passed ?? (result.verdict === 'pass')) && !missing.length;
      if (required.size) {
        result.missing_scenarios = missing;
        result.gate_passed = passed;
      }
      if (summary) printSummary(scenarios,missing,limit,passed);
      else console.log(JSON.stringify(result));
      process.exitCode = passed ? 0 : 1;
    }
  } catch (e) {
    console.error(e.message);
    process.exitCode = 2;
  }
}
