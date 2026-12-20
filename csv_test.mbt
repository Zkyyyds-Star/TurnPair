///|
test "spreadsheet quoting, BOM and header spaces" {
  let input = "\uFEFF\"scenario\",id, order ,first,second\r\n\"热,身\", \"第\"\"一轮\", \"BA\", \"2\", 10\r\n"
  guard @turnpair.assess_suite(input, 20) is Ok(s) else {
    fail("spreadsheet CSV")
  }
  assert_true(s.scenarios[0].name == "热,身")
  let r = s.scenarios[0].report
  assert_true(r.pairs[0].id == "第\"一轮" && r.ba.hits == 1)
}

///|
test "no silent repair of malformed or multi-line fields" {
  for
    row in [
      "\"x\"z,AB,2,3", "\"x\" \",AB,2,3", "x\",BA,2,3", "\"x\nx\",AB,2,3", "\"\",AB,2,3",
    ] {
    assert_true(@turnpair.analyze(row, 20).contains("line 1:"))
  }
  assert_true(
    @turnpair.analyze("x,AB,3,4\n\"x\",BA,4,3", 20).contains("line 2:"),
  )
}
