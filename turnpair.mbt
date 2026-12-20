///|
/// Raw paired sample normalized to A = baseline, B = candidate.
#derive(Eq, ToJson)
pub struct Pair {
  id : String
  order : String
  a : Int32
  b : Int32
}

///|
/// Compute the exact threshold test with 64-bit integers, before any display rounding.
pub fn Pair::meets(self : Pair, limit : Int32) -> Bool {
  self.b.to_int64() * 100L <= self.a.to_int64() * limit.to_int64()
}

///|
/// The upper median is an observed ratio, so ties at the threshold are unambiguous.
#derive(ToJson)
pub struct Bucket {
  count : Int32
  hits : Int32
  upper_median : Pair?
  miss_ids : Array[String]
  critical_ids : Array[String]
  min_limit : Int32?
}

///|
fn summarize(samples : Array[Pair], limit : Int32) -> Bucket {
  let ordered = samples.copy()
  ordered.sort_by(fn(x, y) {
    let c = (x.b.to_int64() * y.a.to_int64()).compare(
      y.b.to_int64() * x.a.to_int64(),
    )
    if c == 0 {
      x.id.compare(y.id)
    } else {
      c
    }
  })
  let count = ordered.length()
  let mut hits = 0
  let miss_ids = []
  for p in samples {
    if p.meets(limit) {
      hits += 1
    } else {
      miss_ids.push(p.id)
    }
  }
  let upper_median = if count == 0 { None } else { Some(ordered[count / 2]) }
  // A strict majority is equivalent to the upper median being within
  // budget. Round UP to the smallest accepted integer percentage.
  let min_limit = match upper_median {
    Some(p) if count >= 3 && p.b <= p.a => {
      let denom = p.a.to_int64()
      Some(((p.b.to_int64() * 100L + denom - 1L) / denom).to_int())
    }
    _ => None
  }
  // Deleting one observation only changes the numerator by 0 or 1.
  // Avoid sorting or running the analysis again for each possible deletion.
  let critical_ids = []
  if count > 3 {
    for p in samples {
      let left = if p.meets(limit) { hits - 1 } else { hits }
      if (hits > count / 2) != (left > (count - 1) / 2) {
        critical_ids.push(p.id)
      }
    }
  }
  { count, hits, upper_median, miss_ids, critical_ids, min_limit, }
}

///|
/// Verdict and audit trail. The pooled summary is diagnostic, never a deciding vote.
#derive(ToJson)
pub struct Report {
  verdict : String
  limit : Int32
  ab : Bucket
  ba : Bucket
  pooled : Bucket
  pairs : Array[Pair]
  pooled_masks_failure : Bool
  min_limit : Int32?
}

///|
/// Only accept positive decimal Int values. Reject overflow instead of wrapping.
fn duration(text : String) -> Int32? {
  let mut value = 0
  for ch in text {
    let digit = ch.to_int() - 48
    if digit < 0 || digit > 9 || value > (2147483647 - digit) / 10 {
      return None
    }
    value = value * 10 + digit
  }
  if value > 0 {
    Some(value)
  } else {
    None
  }
}

///|
fn classify(pairs : Array[Pair], limit : Int32) -> Report {
  let ab = summarize(pairs.filter(p => p.order == "AB"), limit)
  let ba = summarize(pairs.filter(p => p.order == "BA"), limit)
  let pooled = summarize(pairs, limit)
  let verdict = if ab.count < 3 || ba.count < 3 {
    "insufficient"
  } else {
    match (ab.hits > ab.count / 2, ba.hits > ba.count / 2) {
      (true, true) => "pass"
      (false, false) => "miss"
      _ => "split"
    }
  }
  let pooled_masks_failure = verdict != "pass" &&
    verdict != "insufficient" &&
    pooled.hits > pooled.count / 2
  let min_limit = match (ab.min_limit, ba.min_limit) {
    (Some(x), Some(y)) => Some(if x > y { x } else { y })
    _ => None
  }
  { verdict, limit, ab, ba, pooled, pairs, pooled_masks_failure, min_limit, }
}

///|
/// One independent workload, in order of first appearance.
#derive(ToJson)
pub struct Scenario {
  name : String
  report : Report
}

///|
/// Never pool different workloads. A suite needs at least one scenario to pass.
#derive(ToJson)
pub struct Suite {
  all_passed : Bool
  scenarios : Array[Scenario]
}

///|
priv struct Group {
  name : String
  ids : Map[String, Bool]
  pairs : Array[Pair]
}

///|
fn fresh_group(name : String) -> Group {
  { name, ids: Map([]), pairs: [], }
}

///|
/// Four columns retain the original API. A five-column file must declare
/// its header so that stray delimiters cannot silently create a new scenario.
fn parse_csv(input : String, limit : Int32) -> Result[(Bool, Suite), String] {
  if limit < 1 || limit > 100 {
    return Err("limit must be an integer from 1 to 100")
  }
  let groups : Array[Group] = []
  let index : Map[String, Int32] = Map([])
  let mut line = 0
  let mut first_row = true
  let mut multi = false
  let normalized = match input.strip_prefix("\uFEFF") {
    Some(text) => text.to_owned()
    None => input
  }
  for raw in normalized.split("\n") {
    line += 1
    let row = raw.trim()
    if row.is_empty() {
      continue
    }
    let fields = match cells(row) {
      Ok(found) => found
      Err(problem) => return Err("line \{line}: \{problem}")
    }
    if first_row {
      first_row = false
      if fields == ["scenario", "id", "order", "first", "second"] {
        multi = true
        continue
      }
      if fields == ["id", "order", "first", "second"] {
        continue
      }
    }
    let (name, id, order, first, second) = match (multi, fields) {
      (true, [name, id, order, x, y]) => (name, id, order, x, y)
      (false, [id, order, x, y]) => ("default", id, order, x, y)
      (true, _) =>
        return Err("line \{line}: expected scenario,id,order,first,second")
      _ => return Err("line \{line}: expected id,order,first,second")
    }
    if name.is_empty() || name.contains("\r") {
      return Err("line \{line}: invalid scenario")
    }
    if id.is_empty() || id.contains("\r") {
      return Err("line \{line}: invalid id")
    }
    let group = match index.get(name) {
      Some(i) => groups[i]
      None => {
        let g = fresh_group(name)
        index[name] = groups.length()
        groups.push(g)
        g
      }
    }
    let key = id
    if group.ids.contains(key) {
      return Err("line \{line}: duplicate id in scenario \{name}")
    }
    group.ids[key] = true
    guard duration(first) is Some(x) && duration(second) is Some(y) else {
      return Err("line \{line}: times must be integers in 1..2147483647")
    }
    let (a, b) = match order {
      "AB" => (x, y)
      "BA" => (y, x)
      _ => return Err("line \{line}: order must be AB or BA")
    }
    group.pairs.push({ id: key, order, a, b, })
  }
  if !multi && groups.is_empty() {
    groups.push(fresh_group("default"))
  }
  let scenarios : Array[Scenario] = []
  let mut all_passed = !groups.is_empty()
  for g in groups {
    let report = classify(g.pairs, limit)
    if report.verdict != "pass" {
      all_passed = false
    }
    scenarios.push({ name: g.name, report, })
  }
  Ok((multi, { all_passed, scenarios, }))
}

///|
/// Assess a single workload. Use assess_suite for a named workload file.
pub fn assess(input : String, limit : Int32) -> Result[Report, String] {
  match parse_csv(input, limit) {
    Err(reason) => Err(reason)
    Ok((true, _)) => Err("use assess_suite for a scenario file")
    Ok((false, suite)) => Ok(suite.scenarios[0].report)
  }
}

///|
/// Assess either CSV dialect. Four columns produce a single default scenario.
pub fn assess_suite(input : String, limit : Int32) -> Result[Suite, String] {
  match parse_csv(input, limit) {
    Err(reason) => Err(reason)
    Ok((_, suite)) => Ok(suite)
  }
}

///|
/// A four-column file returns a Report, a named file returns a Suite.
pub fn analyze(input : String, limit : Int32) -> String {
  match parse_csv(input, limit) {
    Ok((true, suite)) => @json.to_json(suite).stringify()
    Ok((false, suite)) => @json.to_json(suite.scenarios[0].report).stringify()
    Err(reason) => {
      let error : Json = { "error": reason }
      error.stringify()
    }
  }
}
