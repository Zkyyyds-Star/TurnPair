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
  for p in ordered {
    if p.meets(limit) {
      hits += 1
    }
  }
  let upper_median = if count == 0 { None } else { Some(ordered[count / 2]) }
  { count, hits, upper_median, }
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
}

///|
/// Only accept positive decimal Int values. Reject overflow instead of wrapping.
fn duration(text : StringView) -> Int32? {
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
/// Parse a deliberately restricted four-column CSV format, without quoted fields.
pub fn assess(input : String, limit : Int32) -> Result[Report, String] {
  if limit < 1 || limit > 100 {
    return Err("limit must be an integer from 1 to 100")
  }
  let pairs : Array[Pair] = []
  let ids : Map[String, Bool] = Map([])
  let mut line = 0
  let mut header = false
  for raw in input.split("\n") {
    line += 1
    let row = raw.trim()
    if row.is_empty() {
      continue
    }
    if row == "id,order,first,second" && pairs.is_empty() && !header {
      header = true
      continue
    }
    let cells = row.split(",").map(fn(cell) { cell.trim() }).collect()
    guard cells is [id, order, first, second] else {
      return Err("line \{line}: expected id,order,first,second")
    }
    if id.is_empty() || id.contains("\"") {
      return Err("line \{line}: empty or quoted id")
    }
    let key = id.to_owned()
    if ids.contains(key) {
      return Err("line \{line}: duplicate id")
    }
    ids[key] = true
    guard duration(first) is Some(x) && duration(second) is Some(y) else {
      return Err("line \{line}: times must be integers in 1..2147483647")
    }
    let (a, b) = match order {
      "AB" => (x, y)
      "BA" => (y, x)
      _ => return Err("line \{line}: order must be AB or BA")
    }
    pairs.push({ id: key, order: order.to_owned(), a, b, })
  }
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
  Ok({ verdict, limit, ab, ba, pooled, pairs, })
}

///|
/// A single JSON interface for the CLI and the offline demo.
pub fn analyze(input : String, limit : Int32) -> String {
  match assess(input, limit) {
    Ok(report) => @json.to_json(report).stringify()
    Err(reason) => {
      let error : Json = { "error": reason }
      error.stringify()
    }
  }
}
