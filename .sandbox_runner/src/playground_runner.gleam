import gleam/io

pub fn main() {
  let name = "ルーシー"
  // TODO: <> を使って「こんにちは、ルーシー！⭐」と出力しよう！
  let greeting = "こんにちは、" <> "ルーシー！⭐"
  io.println(greeting)
}