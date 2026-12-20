///|
/// Browser and Node bindings use the very same library as moon test.
#export_name("analyze")
pub fn analyze(input : String, limit : Int32) -> String {
  @turnpair.analyze(input, limit)
}
