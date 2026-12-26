//// ルーシーの型推論＆構文クイズ・ブリッツ ⚡
////
//// テンポよく4択問題を解きながら、Gleam ならではのルール
//// （型推論・パターンマッチ・Result・use・不変性）を楽しく定着させます！

import gleam/list
import gleam/string

pub type QuizQuestion {
  QuizQuestion(
    id: String,
    category: String,
    question: String,
    code_snippet: String,
    choices: List(String),
    correct_index: Int,
    explanation: String,
  )
}

pub fn all_questions() -> List(QuizQuestion) {
  [
    QuizQuestion(
      id: "qz1",
      category: "演算子と型",
      question: "Gleam で `1.5` と `2.5` を足し算する正しい式はどれ？",
      code_snippet: "let total = ???",
      choices: [
        "1.5 + 2.5",
        "1.5 +. 2.5",
        "Float.add(1.5, 2.5)",
        "1.5 <> 2.5",
      ],
      correct_index: 1,
      explanation: "大正解！Gleam では `Int` 用の `+` と `Float` 用の `+.` が明確に分かれているため、うっかり型が混ざるバグが起きません。",
    ),
    QuizQuestion(
      id: "qz2",
      category: "文字列",
      question: "次のコードの `msg` の値はどうなるでしょう？",
      code_snippet: "let lang = \"Gleam\"\nlet msg = \"Hello, \" <> lang <> \"!\"",
      choices: [
        "\"Hello, Gleam!\"",
        "コンパイルエラー（+ を使う必要がある）",
        "True（比較演算子になる）",
        "[\"Hello, \", \"Gleam\", \"!\"]",
      ],
      correct_index: 0,
      explanation: "`<>` は Gleam の文字列連結演算子です！ちなみにパターンマッチで `\"Hello, \" <> name -> ...` のようにプレフィックス分解にも使えます！",
    ),
    QuizQuestion(
      id: "qz3",
      category: "制御構文",
      question: "Gleam に「存在しない」キーワード・構文は次のうちどれ？",
      code_snippet: "// Gleam の設計思想は「シンプルで迷わないこと」！",
      choices: [
        "case ... { ... }",
        "let assert Ok(x) = ...",
        "if x > 0 { ... } else { ... }",
        "use x <- result.try(...)",
      ],
      correct_index: 2,
      explanation: "Gleam には `if / else` 文（および `return` や `null`、例外 `throw/try/catch`）が存在しません！条件分岐はすべて `case` 式で統一されています。",
    ),
    QuizQuestion(
      id: "qz4",
      category: "パイプと関数キャプチャ",
      question: "次のパイプラインの結果 `res` は何になる？",
      code_snippet: "fn sub(a: Int, b: Int) -> Int { a - b }\n\nlet res = 3 |> sub(10, _)",
      choices: [
        "-7",
        "7",
        "13",
        "コンパイルエラー",
      ],
      correct_index: 1,
      explanation: "`3 |> sub(10, _)` は関数キャプチャ `_` の位置に `3` が入るため、`sub(10, 3)` つまり `10 - 3 = 7` になります！`_` を使えば第2引数以降にも自由にパイプできます。",
    ),
    QuizQuestion(
      id: "qz5",
      category: "パターンマッチ",
      question: "次のリストのパターンマッチで出力される数値は？",
      code_snippet: "let nums = [10, 20, 30, 40]\ncase nums {\n  [first, second, ..rest] -> first + list.length(rest)\n  _ -> 0\n}",
      choices: [
        "30",
        "12",
        "14",
        "0",
      ],
      correct_index: 1,
      explanation: "`first` が `10`、`second` が `20`、残りの `rest` が `[30, 40]`（長さ `2`）になるため、`10 + 2 = 12` になります！",
    ),
    QuizQuestion(
      id: "qz6",
      category: "型推論",
      question: "型注釈を一切書かなくても Gleam が自動推論する、次の関数 `apply_twice` の型は？",
      code_snippet: "pub fn apply_twice(x, f) {\n  f(f(x))\n}",
      choices: [
        "fn(Dynamic, Dynamic) -> Dynamic",
        "fn(Int, fn(Int) -> Int) -> Int",
        "fn(a, fn(a) -> a) -> a",
        "型注釈がないためコンパイルエラー",
      ],
      correct_index: 2,
      explanation: "Gleam は強力な Hindley-Milner 系の完全型推論を持っています！型引数を書かなくても、最も汎用的なジェネリック型 `fn(a, fn(a) -> a) -> a` を推論します。",
    ),
    QuizQuestion(
      id: "qz7",
      category: "Result とエラー処理",
      question: "`int.parse(\"123\")` の戻り値と型として正しいものはどれ？",
      code_snippet: "import gleam/int\nlet parsed = int.parse(\"123\")",
      choices: [
        "123 : Int",
        "Some(123) : Option(Int)",
        "Ok(123) : Result(Int, Nil)",
        "\"123\" : String",
      ],
      correct_index: 2,
      explanation: "文字列の数値変換は失敗する可能性があるため、例外を投げる代わりに `Result(Int, Nil)` 型を返します。成功時は `Ok(123)`、失敗時は `Error(Nil)` です！",
    ),
    QuizQuestion(
      id: "qz8",
      category: "不変データ更新",
      question: "次のコード実行後、`p1.hp` と `p2.hp` の組み合わせはどれ？",
      code_snippet: "let p1 = Player(name: \"Lucy\", hp: 50)\nlet p2 = Player(..p1, hp: 100)",
      choices: [
        "p1.hp は 50、p2.hp は 100",
        "p1.hp は 100、p2.hp は 100",
        "p1 は破壊されアクセス不可になる",
        "コンパイルエラー",
      ],
      correct_index: 0,
      explanation: "Gleam のデータはすべて **イミュータブル（不変）** です！`Player(..p1, hp: 100)` は `p1` を書き換えるのではなく、`hp` だけが異なる新しい `p2` を返します。",
    ),
    QuizQuestion(
      id: "qz9",
      category: "文字列パターンマッチ",
      question: "次の `case` 式の評価結果はどうなる？",
      code_snippet: "case \"user_42\" {\n  \"admin_\" <> id -> \"管理者:\" <> id\n  \"user_\" <> id -> \"一般:\" <> id\n  _ -> \"不明\"\n}",
      choices: [
        "\"一般:user_42\"",
        "\"一般:42\"",
        "\"不明\"",
        "コンパイルエラー（文字列に <> パターンは使えない）",
      ],
      correct_index: 1,
      explanation: "Gleam の大人気機能！`\"user_\" <> id` と書くだけで、先頭が `\"user_\"` で始まるかを判定しつつ、残りの部分 `\"42\"` を変数 `id` に束縛できます！",
    ),
    QuizQuestion(
      id: "qz10",
      category: "use 式",
      question: "次の `use` を使った関数に `add_strs(\"10\", \"oops\")` を渡すと何が返る？",
      code_snippet: string.join(
        [
          "fn add_strs(a_str: String, b_str: String) -> Result(Int, Nil) {",
          "  use a <- result.try(int.parse(a_str))",
          "  use b <- result.try(int.parse(b_str))",
          "  Ok(a + b)",
          "}",
        ],
        "\n",
      ),
      choices: [
        "Ok(10)",
        "Error(Nil) （途中で安全に早期リターンされる）",
        "実行時クラッシュ（例外発生）",
        "Ok(0)",
      ],
      correct_index: 1,
      explanation: "`result.try` と `use` を組み合わせると、途中の1つでも `Error` になった瞬間にその `Error(Nil)` を返し、すべて `Ok` のときだけ最後の `Ok(a + b)` に進みます（Rust の `?` 演算子のような快適さ！）。",
    ),
  ]
}

/// インデックスから問題を取得
pub fn get_question(index: Int) -> Result(QuizQuestion, Nil) {
  all_questions()
  |> list.drop(index)
  |> list.first
}
