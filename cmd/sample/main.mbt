///|
fn main {
  match @lookup.record() {
    Ok(csv) => println(csv)
    Err(reason) => {
      println(reason)
      @env.exit(2)
    }
  }
}
