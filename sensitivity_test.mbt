///|
test "boundary is rounded up at full Int32 range" {
  let data =
    #|1,AB,2147483647,429496730
    #|2,AB,2147483647,429496730
    #|3,AB,10,2
    #|4,BA,1,10
    #|5,BA,1,10
    #|6,BA,1,10
  guard @turnpair.assess(data, 20) is Ok(r) else { fail("bad fixture") }
  assert_true(r.min_limit == Some(21) && r.verdict == "split")
  assert_true(r.ba.min_limit == Some(10))
  guard @turnpair.assess(data, 21) is Ok(next) else { fail("bad fixture") }
  assert_true(next.verdict == "pass")
}

///|
test "ties and odd majorities have different decisive observations" {
  let data =
    #|a,AB,10,1
    #|b,AB,10,1
    #|c,AB,10,12
    #|d,AB,10,11
    #|e,BA,1,10
    #|f,BA,1,10
    #|g,BA,2,10
    #|h,BA,3,10
    #|i,BA,4,10
  guard @turnpair.assess(data, 20) is Ok(r) else { fail("bad fixture") }
  assert_true(r.ab.critical_ids == ["c", "d"])
  assert_true(r.ba.critical_ids == ["e", "f", "g"])
  assert_true(r.min_limit == None && r.ba.min_limit == Some(20))
}

///|
test "too few observations never generate a recommended threshold" {
  guard @turnpair.assess("1,AB,20,1\n2,AB,20,1\n3,AB,20,1", 20) is Ok(r) else {
    fail("bad fixture")
  }
  assert_true(r.min_limit == None && r.ab.min_limit == Some(5))
  assert_true(r.ab.critical_ids.is_empty())
}
