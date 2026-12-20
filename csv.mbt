///|
/// Single-record CSV with doubled quotes and optional whitespace. Reject
/// multiline fields to preserve physical line numbers and prevent ambiguity.
fn cells(row : StringView) -> Result[Array[String], String] {
  if !row.contains("\"") {
    return Ok(row.split(",").map(c => c.trim().to_owned()).collect())
  }
  let fields = []
  let value = StringBuilder()
  let mut quoted = false
  let mut closed = false
  let mut gap = false
  for ch in row {
    if quoted {
      if ch == '"' {
        quoted = false
        closed = true
      } else {
        value.write_char(ch)
      }
    } else if ch == ',' {
      fields.push(value.to_string().trim().to_owned())
      value.reset()
      closed = false
      gap = false
    } else if closed {
      if ch == '"' && !gap {
        value.write_char(ch)
        quoted = true
        closed = false
      } else if ch == ' ' || ch == '\t' {
        gap = true
      } else {
        return Err("unexpected text after a closing quote")
      }
    } else if ch == '"' {
      if !value.is_empty() {
        return Err("misplaced quote")
      }
      quoted = true
    } else if !value.is_empty() || (ch != ' ' && ch != '\t') {
      value.write_char(ch)
    }
  }
  if quoted {
    return Err("unclosed quote or multiline field")
  }
  fields.push(value.to_string().trim().to_owned())
  Ok(fields)
}
