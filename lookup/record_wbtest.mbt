///|
test "linear and binary agree with exact insertion positions across query range" {
  let data = Array::makei(1024, i => 2 * i)
  for key in 0..<2051 {
    let expected = if key >= 2048 { 1024 } else { (key + 1) / 2 }
    assert_true(linear(data, key) == expected && binary(data, key) == expected)
  }
  assert_true(linear([], 0) == 0 && binary([], 0) == 0)
}
