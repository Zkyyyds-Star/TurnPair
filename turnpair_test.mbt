///|
fn read(text : String, limit~ : Int32 = 20) -> @turnpair.Report raise {
  match @turnpair.assess(text, limit) {
    Ok(report) => report
    Err(error) => fail(error)
  }
}

///|
fn rejects(text : String, limit~ : Int32 = 20) -> Unit raise {
  guard @turnpair.assess(text, limit) is Err(_) else {
    fail("unexpected acceptance of \{text}")
  }
}

///|
test "reversed order maps to candidate first" {
  let report = read("one,BA,36,180")
  assert_true(report.pairs[0].a == 180)
  assert_true(report.pairs[0].b == 36)
  assert_true(report.ba.hits == 1)
}

///|
test "pooled time can hide the effect of order" {
  let source =
    #|id,order,first,second
    #|1,AB,180,30
    #|2,BA,42,180
    #|3,AB,180,31
    #|4,BA,39,180
    #|5,AB,180,33
    #|6,BA,34,180
  let r = read(source)
  assert_true(r.verdict == "split")
  assert_true(r.pooled.hits == 4)
  assert_true(r.ab.hits == 3 && r.ba.hits == 1)
  guard r.pooled.upper_median is Some(mid) else { fail("missing median") }
  assert_true(mid.id == "6" && mid.meets(20))
}

///|
test "all successes in one order are insufficient" {
  let r = read("a,AB,5,1\nb,AB,5,1\nc,AB,5,1")
  assert_true(r.verdict == "insufficient" && r.ba.upper_median == None)
}

///|
test "empty sample is never a pass" {
  let r = read("id,order,first,second\r\n")
  assert_true(r.verdict == "insufficient" && r.pooled.count == 0)
}

///|
test "handles whitespace and CRLF without header" {
  let r = read("  中文 , AB, 5,1\r\n\r\ntwo ,BA,2,10\r\n")
  assert_true(r.pairs[0].id == "中文" && r.pooled.hits == 2)
}

///|
test "each order needs a strict majority and ties fail" {
  let r = read(
    "a,AB,10,2\nb,AB,10,2\nc,AB,10,5\nd,AB,10,5\ne,BA,3,10\nf,BA,3,10\ng,BA,1,10",
  )
  assert_true(r.verdict == "miss" && r.ab.hits == 2)
  guard r.ab.upper_median is Some(mid) else { fail("missing median") }
  assert_false(mid.meets(20))
}

///|
test "majority passes in both orders even with one slow observation" {
  let r = read(
    "a,AB,10,2\nb,AB,10,2\nc,AB,10,5\nd,BA,2,10\ne,BA,2,10\nf,BA,1,10",
  )
  assert_true(r.verdict == "pass")
}

///|
test "performance equality at limit is inclusive, no floating point tolerance" {
  let r = read(
    "a,AB,2147483645,429496729\nb,AB,2147483645,429496730\nc,AB,2147483647,2147483647",
  )
  assert_true(r.ab.hits == 1)
  guard r.ab.upper_median is Some(mid) else { fail("missing median") }
  assert_true(mid.id == "b")
}

///|
test "ambiguous input is rejected" {
  rejects("1,AB,3,4\n 1 ,BA,2,5")
  rejects("1,BA,3")
  rejects("1,BA,3,4,5")
  rejects("\"id\",AB,3,4")
  rejects("1,AA,2,3")
  rejects(",AB,1,2")
}

///|
test "bounded integer inputs" {
  for
    value in ["", "-4", "0", "1.5", "2147483648", "99999999999999999999", "NaN"] {
    rejects("one,AB,\{value},1")
  }
  rejects("one,AB,1,1", limit=0)
  rejects("one,AB,1,1", limit=101)
  assert_true(read("one,BA,1,1", limit=100).ba.hits == 1)
}

///|
test "the same data in a different row order gives the same medians" {
  let r = read("1,BA,13,100\n2,BA,1,10\n3,BA,3,30")
  let s = read("3,BA,3,30\n2,BA,1,10\n1,BA,13,100")
  assert_true(r.ba.upper_median == s.ba.upper_median)
}

///|
test "invalid data returns a line number" {
  assert_true(@turnpair.analyze("\na,BA,0,1", 20).contains("line 2:"))
}
