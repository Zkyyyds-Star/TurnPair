///|
fn suite(data : String) -> @turnpair.Suite raise {
  match @turnpair.assess_suite("scenario,id,order,first,second\n" + data, 20) {
    Ok(result) => result
    Err(reason) => fail(reason)
  }
}

///|
test "identical normalized pairs can lead to different gate decisions" {
  let both = suite(
    (
      #|clean,1,AB,180,30
      #|incremental,1,AB,180,30
      #|clean,2,BA,42,180
      #|incremental,2,AB,180,42
      #|clean,3,AB,180,31
      #|incremental,3,BA,31,180
      #|clean,4,BA,39,180
      #|incremental,4,BA,39,180
      #|clean,5,AB,180,33
      #|incremental,5,AB,180,33
      #|clean,6,BA,34,180
      #|incremental,6,BA,34,180
    ),
  )
  assert_false(both.all_passed)
  assert_true(both.scenarios.length() == 2)
  let a = both.scenarios[0].report
  let b = both.scenarios[1].report
  assert_true(a.verdict == "split" && b.verdict == "pass")
  assert_true(a.pooled_masks_failure && !b.pooled_masks_failure)
  assert_true(a.ba.miss_ids == ["2", "4"])
  assert_true(a.pooled.hits == 4 && b.pooled.hits == 4)
  for i in 0..<6 {
    assert_true(a.pairs[i].a == b.pairs[i].a && a.pairs[i].b == b.pairs[i].b)
  }
}

///|
test "empty suites and incomplete subgroups never pass" {
  let empty = suite("")
  assert_true(!empty.all_passed && empty.scenarios.is_empty())
  let r = suite("小,1,BA,1,5\n大,1,AB,5,1")
  assert_true(!r.all_passed && r.scenarios[0].name == "小")
  assert_false(r.scenarios[0].report.pooled_masks_failure)
  assert_true(r.scenarios[1].report.verdict == "insufficient")
}

///|
test "one valid scenario and legacy single scenario interface" {
  let data = "s,1,AB,5,1\ns,2,BA,1,5\ns,3,AB,5,1\ns,4,BA,1,5\ns,5,AB,5,1\ns,6,BA,1,5"
  assert_true(suite(data).all_passed)
  assert_true(
    @turnpair.assess("scenario,id,order,first,second\n" + data, 20) is Err(_),
  )
  assert_true(@turnpair.assess_suite("a,AB,5,1", 20) is Ok(_))
}

///|
test "malformed rows fail closed with physical line numbers" {
  for
    bad in [
      "a,AB,5,1", ",b,BA,1,5", "x,b,AB,1,2,3", "x,a,BA,1,5", "\"x\",b,AB,5,1", "x,b,BA,0,3",
    ] {
    let json = @turnpair.analyze(
      "scenario,id,order,first,second\r\nx,a,AB,5,1\r\n\r\n" + bad,
      20,
    )
    assert_true(json.contains("line 4:"))
  }
}
