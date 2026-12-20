///|
test "balanced schedule with order-preserving timing and two warm-ups" {
  let calls = []
  let a = fn() {
    calls.push("A")
    17
  }
  let b = fn() {
    calls.push("B")
    17
  }
  let clock = fn(work : () -> Int32) {
    let answer = work()
    (answer, if calls[calls.length() - 1] == "A" { 42.7 } else { 5.4 })
  }
  guard collect("test", 6, a, b, clock) is Ok(rows) else {
    fail("collection failed")
  }
  assert_true(calls.join("") == "ABBAABBAABBAABBA")
  assert_true(rows.length() == 6)
  assert_true(rows[0] == "test,1,AB,42,5" && rows[5] == "test,6,BA,5,42")
}

///|
test "reject mismatches at warm-up and again during timed execution" {
  assert_true(sample("x", 6, () => 0, () => 1) is Err(_))
  let mut calls = 0
  let later = fn() {
    calls += 1
    if calls == 4 {
      0
    } else {
      1
    }
  }
  guard collect("x", 6, () => 1, later, work => (work(), 10.0)) is Err(reason) else {
    fail("accepted inconsistent result")
  }
  assert_true(reason.contains("round 2 (BA)"))
}

///|
test "reject bad schedules, labels and clocks" {
  for n in [0, 4, 7, 100002] {
    assert_true(sample("x", n, () => 1, () => 1) is Err(_))
  }
  for name in ["", "x,2", "x\nz", "\"", " x"] {
    assert_true(sample(name, 6, () => 1, () => 1) is Err(_))
  }
  for us in [0.0, 0.95, 2147483648.0, 0.0 / 0.0] {
    assert_true(
      collect("x", 6, () => 1, () => 1, work => (work(), us)) is Err(_),
    )
  }
}
