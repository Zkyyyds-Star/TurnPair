///|
/// Browser and Node bindings use the very same library as moon test.
#export_name("analyze")
pub fn analyze(input : String, limit : Int32) -> String {
  @turnpair.analyze(input, limit)
}

///|
/// Run this in a worker. Return a complete CSV or a non-CSV diagnostic.
#export_name("sampleLookup")
pub fn sample_lookup() -> String {
  match @lookup.record(browser=true) {
    Ok(csv) => csv
    Err(reason) => reason
  }
}
