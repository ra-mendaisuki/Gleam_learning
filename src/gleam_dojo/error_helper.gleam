//// ルーシーの日本語コンパイラエラー通訳モジュール ⭐
////
//// Gleam のコンパイラエラーはとても親切（英語）ですが、
//// 他言語（JavaScript / Python / Rust など）から来た人が最初につまずきやすい
//// 「あるあるポイント」を検出し、ルーシーが日本語でやさしく解説します！

import gleam/list
import gleam/string
import gleam_dojo/types.{type LucyAdvice, LucyAdvice}

/// コンパイラのエラー出力（とユーザーが書いたソースコード）を解析し、
/// 日本語のわかりやすい解説と修正ヒントを返します。
pub fn analyze_error(raw_error: String, source_code: String) -> LucyAdvice {
  let err_lower = string.lowercase(raw_error)

  // パターンごとに順番にチェックするルールリスト
  let rules = [
    #(
      // Float と Int の演算子混同 (`+` vs `+.`)
      contains_any(raw_error, ["Float", "float"])
        && contains_any(raw_error, [
        "Binary operator",
        "Type mismatch",
        "Expected type:\n\n    Int",
        "Found type:\n\n    Float",
      ]),
      LucyAdvice(
        title: "🔢 整数 (Int) と 小数 (Float) の演算子の違いだよ！",
        explanation: "Gleam には暗黙の型変換がありません。整数 `Int` には `+` `-` `*` `/` を使いますが、小数 `Float` には後ろにドットが付いた `+.` `-.` `*.` `/.` を使います！また、`Int` と `Float` を混ぜて計算するときは `int.to_float(n)` で変換してね。",
        tip_code: string.join(
          [
            "let int_sum = 10 + 20         // Int 同士は +",
            "let float_sum = 1.5 +. 2.5    // Float 同士は +.",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // 文字列に `+` を使ってしまったケース (`<>` が正解)
      contains_any(raw_error, ["String"])
        && contains_any(raw_error, ["Int", "Binary operator `+`", "operator"]),
      LucyAdvice(
        title: "🧵 文字列の結合は `+` ではなく `<>` を使うよ！",
        explanation: "JavaScript や Python では `\"Hello \" + name` と書きますが、Gleam では `+` は整数 (`Int`) 専用です！文字列どうしをつなぐときはダイヤモンド型の演算子 `<>` を使おう！数値を文字列にしたいときは `int.to_string(n)` を使ってね。",
        tip_code: string.join(
          [
            "import gleam/int",
            "let msg = \"レベル: \" <> int.to_string(5) <> \" ⭐\"",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // Result や Option を取り出さずにそのまま使っているケース
      contains_any(raw_error, ["Result(", "Option("])
        && contains_any(raw_error, ["Type mismatch", "Expected type"]),
      LucyAdvice(
        title: "🎁 Result や Option の「箱」から値を取り出そう！",
        explanation: "`int.parse(\"42\")` などの関数は、失敗する可能性があるため `Int` ではなく `Result(Int, Nil)` という箱に入った値を返します。そのまま計算に使うことはできないので、`case` で `Ok(val)` / `Error(_)` に分岐するか、`result.unwrap(res, 0)` や `use` 式を使おう！",
        tip_code: string.join(
          [
            "case int.parse(\"42\") {",
            "  Ok(n) -> n * 2",
            "  Error(_) -> 0",
            "}",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // パターンマッチの網羅性エラー (Inexhaustive patterns)
      contains_any(err_lower, [
        "inexhaustive",
        "not exhaustive",
        "missing patterns",
      ]),
      LucyAdvice(
        title: "🛡️ パターンマッチの漏れをコンパイラが見つけてくれたよ！",
        explanation: "これぞ Gleam 最大の強み！`case` 式ですべてのパターンを網羅していないとき、実行時バグになる前にコンパイラが教えてくれます。エラーメッセージに書かれている不足パターンを追加するか、ワイルドカード `_ -> ...` を追加しよう！",
        tip_code: string.join(
          [
            "case rank {",
            "  Gold -> \"金メダル！\"",
            "  Silver -> \"銀メダル！\"",
            "  _ -> \"その他のランク\" // 残りのケースをすべてカバー",
            "}",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // `if` 文を書こうとして構文エラーになったケース
      contains_any(err_lower, ["syntax error", "unexpected"])
        && contains_any(source_code, ["if (", "if ", "else {", "} else"]),
      LucyAdvice(
        title: "💡 Gleam には `if / else` 文がないよ！代わりに `case` を使おう！",
        explanation: "他の多くの言語と違い、Gleam には `if ... else ...` がありません！すべての条件分岐は強力で統一された `case` 式で書きます。（※ `case` のパターン後ろに書くガード条件 `n if n > 0 -> ...` でのみ `if` キーワードを使います）",
        tip_code: string.join(
          [
            "case score >= 80 {",
            "  True -> \"合格！🎉\"",
            "  False -> \"もう一回チャレンジ！\"",
            "}",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // `return` 文を書こうとしたケース
      contains_any(source_code, ["return "])
        && contains_any(err_lower, ["unknown variable", "syntax error"]),
      LucyAdvice(
        title: "✨ Gleam には `return` キーワードはないよ！",
        explanation: "Gleam はすべてが「式（Expression）」の関数型言語です。関数ブロック `{ ... }` の一番最後に書かれた式の値が、自動的にその関数の戻り値になります！`return` を消すだけで動くかも！",
        tip_code: string.join(
          [
            "pub fn double(n: Int) -> Int {",
            "  n * 2  // ← return は不要！最後の式がそのまま返ります",
            "}",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // シングルクォート `'...'` を使ったケース
      contains_any(source_code, ["'"])
        && contains_any(err_lower, ["syntax error", "unexpected"]),
      LucyAdvice(
        title: "💬 文字列は必ずダブルクォート `\"...\"` で囲もう！",
        explanation: "Gleam ではシングルクォート `'hello'` は使えません。文字列は常にダブルクォート `\"hello\"` を使います！",
        tip_code: "let greeting = \"こんにちは、ルーシー！\"",
      ),
    ),
    #(
      // Unknown module / import 忘れ
      contains_any(err_lower, ["unknown module", "unknown variable"])
        && contains_any(raw_error, [
        "io",
        "int",
        "list",
        "string",
        "result",
        "option",
      ]),
      LucyAdvice(
        title: "📦 標準ライブラリの `import` を忘れていないかな？",
        explanation: "`io.println` や `int.to_string`、`list.map` などを使うには、ファイルの先頭で対応するモジュールを `import` する必要があります！",
        tip_code: string.join(
          [
            "import gleam/int",
            "import gleam/io",
            "import gleam/list",
            "import gleam/result",
            "import gleam/string",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // Unknown variable (変数名・関数名のタイポ)
      contains_any(err_lower, ["unknown variable", "unknown record field"]),
      LucyAdvice(
        title: "🔍 変数名や関数名のスペルを確認してみよう！",
        explanation: "定義されていない名前が使われています。下のコンパイラ出力に `Did you mean ...?`（もしかして…？）と候補が出ていたら、そこがヒントだよ！また Gleam では変数・関数名は `snake_case`（小文字とアンダースコア）、型名・コンストラクタ名は `PascalCase` で書きます。",
        tip_code: "let star_count = 5  // 変数は小文字の snake_case",
      ),
    ),
    #(
      // main 関数がないケース
      contains_any(err_lower, ["main", "does not have a `main`"]),
      LucyAdvice(
        title: "🚀 エントリーポイント `pub fn main()` を用意しよう！",
        explanation: "コードを実行するには、`pub`（公開）付きの `pub fn main() { ... }` 関数が必要です！`fn main()` の前に `pub` が付いているかもチェックしてね。",
        tip_code: string.join(
          [
            "import gleam/io",
            "",
            "pub fn main() {",
            "  io.println(\"Hello, Gleam!\")",
            "}",
          ],
          "\n",
        ),
      ),
    ),
    #(
      // 一般的な型不一致 (Type mismatch)
      contains_any(err_lower, ["type mismatch"]),
      LucyAdvice(
        title: "🧩 型が噛み合っていない箇所があるよ！",
        explanation: "コンパイラ出力の `Expected type:`（期待された型）と `Found type:`（実際に渡された型）を見比べてみよう！パイプ `|>` の途中で型が変わったか、関数の引数の順番が違うかもしれません（`|> func(_, arg)` のアンダースコア位置も要チェック！）。",
        tip_code: string.join(
          [
            "// パイプで第2引数に流し込みたいときは _ を使おう",
            "\"Gleam\" |> string.append(\"Hello, \", _)",
          ],
          "\n",
        ),
      ),
    ),
  ]

  let default_advice =
    LucyAdvice(
      title: "🔧 コンパイラのヒントを読んで一緒に直そう！",
      explanation: "エラーメッセージの行番号（`┌─ ...:行:列`）と波線 `^^^` の場所を見てみよう！カッコ `{ }` や `( )` の閉じ忘れ、カンマの抜け、型の違いがないかチェックしてみてね。",
      tip_code: "// 困ったら「💡 ヒントを見る」ボタンも活用してね！",
    )

  find_matching_rule(rules, default_advice)
}

fn contains_any(haystack: String, needles: List(String)) -> Bool {
  list.any(needles, fn(needle) { string.contains(haystack, needle) })
}

fn find_matching_rule(
  rules: List(#(Bool, LucyAdvice)),
  fallback: LucyAdvice,
) -> LucyAdvice {
  case rules {
    [] -> fallback
    [#(True, advice), ..] -> advice
    [#(False, _), ..rest] -> find_matching_rule(rest, fallback)
  }
}
