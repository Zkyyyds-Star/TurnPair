///|
/// Header for concatenating the rows returned by sample.
pub let header : String = "scenario,id,order,first,second"

///|
fn[T] timed(work : () -> T) -> (T, Double) {
  let start = @bench.monotonic_clock_start()
  let value = work()
  let elapsed = @bench.monotonic_clock_end(start)
  (value, elapsed)
}

///|
/// Compare deterministic, side-effect free workloads. Each function should
/// process a batch long enough to resolve on a microsecond clock. The caller
/// must keep the input stable and return a value representing the full output.
/// No partial data is returned when any check fails.
pub fn[T : Eq] sample(
  name : String,
  rounds : Int32,
  baseline : () -> T,
  candidate : () -> T,
) -> Result[Array[String], String] {
  collect(name, rounds, baseline, candidate, timed)
}

///|
fn[T : Eq] collect(
  name : String,
  rounds : Int32,
  baseline : () -> T,
  candidate : () -> T,
  measure : (() -> T) -> (T, Double),
) -> Result[Array[String], String] {
  if name.trim().is_empty() ||
    name.trim().to_owned() != name ||
    name.contains(",") ||
    name.contains("\"") ||
    name.contains("\r") ||
    name.contains("\n") {
    return Err("invalid scenario name")
  }
  if rounds < 6 || rounds > 100000 || rounds % 2 != 0 {
    return Err("use an even number of rounds from 6 to 100000")
  }
  // Preflight in both orders, outside all measurement windows.
  let reference = baseline()
  if candidate() != reference ||
    candidate() != reference ||
    baseline() != reference {
    return Err("\{name}: inconsistent output during warm-up")
  }
  let rows = []
  for i in 0..<rounds {
    let round = i + 1
    let (order, first, second) = if i % 2 == 0 {
      ("AB", baseline, candidate)
    } else {
      ("BA", candidate, baseline)
    }
    let (x, us) = measure(first)
    let (y, vs) = measure(second)
    if x != reference || y != reference {
      return Err("\{name}: inconsistent output in round \{round} (\{order})")
    }
    if !(us >= 1.0 && us < 2147483648.0 && vs >= 1.0 && vs < 2147483648.0) {
      return Err(
        "\{name}: change batch size in round \{round} (need 1..2147483647 us)",
      )
    }
    let a = us.to_int()
    let b = vs.to_int()
    rows.push("\{name},\{round},\{order},\{a},\{b}")
  }
  Ok(rows)
}
