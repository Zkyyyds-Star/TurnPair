///|
/// Locate the first value at least as large as the query in sorted data.
fn linear(data : Array[Int32], key : Int32) -> Int32 {
  for i in 0..<data.length() {
    if data[i] >= key {
      return i
    }
  }
  data.length()
}

///|
fn binary(data : Array[Int32], key : Int32) -> Int32 {
  let mut lo = 0
  let mut hi = data.length()
  while lo < hi {
    let mid = lo + (hi - lo) / 2
    if data[mid] < key {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  lo
}

///|
/// Run a full experiment. The web preset uses larger batches for coarse clocks.
pub fn record(browser~ : Bool = false) -> Result[String, String] {
  let batch = if browser { 131072 } else { 8192 }
  let lines = [@sampler.header]
  let data = Array::makei(1024, i => 2 * i)
  for (name, span) in [("front", 8), ("wide", 2051)] {
    let queries = Array::makei(batch, i => (i * 149 + 7) % span)
    let run = fn(search : (Array[Int32], Int32) -> Int32) {
      queries.map(key => search(data, key))
    }
    match @sampler.sample(name, 12, () => run(linear), () => run(binary)) {
      Ok(rows) =>
        for row in rows {
          lines.push(row)
        }
      Err(reason) => return Err(reason)
    }
  }
  Ok(lines.join("\n"))
}
