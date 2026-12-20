# TurnPair quick start

TurnPair asks whether a candidate meets a time budget both when it runs first and when it runs second. Open [TurnPair.html](../TurnPair.html) locally for the Chinese-language demo. No service receives your measurements. The library, CLI and exported JSON use English identifiers.

## Try a known counterexample

Install the [MoonBit toolchain](https://www.moonbitlang.com/download/) and Node.js 24. Run from the root of a clean checkout.

```sh
node verify.mjs
node cli.mjs 20 examples/stable.csv --summary
node cli.mjs 20 examples/orders.csv --require clean --require incremental --summary
```

The first analysis passes. The second intentionally exits with code 1. In both workloads four of six pairs meet the target, but the clean workload passes only once when B runs first. The two workloads differ only in the order used in rounds 2 and 3. A pooled test cannot see that difference.

## Use your own measurements

```csv
scenario,id,order,first,second
compile,1,AB,180,30
compile,2,BA,42,180
```

Use positive integer durations in one unit, up to 2147483647. BA means the first value belongs to B. The five-column header is required for named workloads. Single workloads can omit the scenario column and their header. IDs must be unique within each workload. Use UTF-8, one physical line per observation. Double quotes inside quoted cells must be doubled.

The limit is the maximum allowed B/A ratio in integer percent. A limit of 20 requires B to finish in at most one fifth of A's time. Each order needs at least three pairs and a strict majority of hits. The verdict is `pass`, `miss`, `split` or `insufficient`. The last three block CI. No observations are discarded. This decision rule is descriptive and does not establish statistical significance or causality.

Pass `-` for stdin, omit `--summary` for JSON and repeat `--require NAME` to guard against missing workloads. Exit codes are 0 for success, 1 for a blocked check and 2 for invalid input. If required workloads were specified, read `gate_passed` for the final decision.

## Collect real observations

```sh
moon run cmd/sample --target js --release | node cli.mjs 100 - --summary --require front --require wide
```

This experiment compares a linear and a binary lower-bound search. It checks every output, alternates AB and BA and keeps twelve pairs per workload. A failed check can be a valid benchmark result. Use [the example](../lookup/record.mbt) to adapt the [sampler](../sampler/sample.mbt) to deterministic functions returning immutable values. Never reuse a mutable result buffer for the reference and candidate.

The library exposes [typed reports](../pkg.generated.mbti), plus `analyze` for JSON. Both browser and CLI call the same compiled MoonBit code. See [the experiment log](experiment.md) for fixture provenance, reproduction and limitations.
