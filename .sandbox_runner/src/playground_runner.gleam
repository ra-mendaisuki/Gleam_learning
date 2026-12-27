import gleam/int
import gleam/io
import gleam/result

fn synthesize(a_str: String, b_str: String) -> Result(Int, Nil) {
  use a <- result.try(int.parse(a_str))
  use b <- result.try(int.parse(b_str))
  // TODO: use b <- result.try(...) で b_str もパースし、Ok(a + b) を返そう！
  Ok(a+b)
}

fn format_synth(res: Result(Int, Nil)) -> String {
  case res {
    Ok(total) -> "合成成功: " <> int.to_string(total)
    Error(_) -> "合成失敗"
  }
}

pub fn main() {
  io.println(format_synth(synthesize("35", "65")))
  io.println(format_synth(synthesize("35", "broken")))
}