///|
fn main {
  let times =
    #|id,order,first,second
    #|1,AB,180,30
    #|2,BA,42,180
    #|3,AB,180,31
    #|4,BA,39,180
    #|5,AB,180,33
    #|6,BA,34,180
  println(@turnpair.analyze(times, 20))
}
