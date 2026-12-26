//// チートシート ＆ このアプリ自身のソースコード解剖（App X-Ray）モジュール 🔍
////
//// 学習中にいつでも参照できる「Gleam 虎の巻（チートシート）」と、
//// **この『ルーシーの Gleam 道場』自身がどうやって Gleam で作られているか** を
//// 解説する「ソースコード解剖」データを提供します。

import gleam/string

pub type CheatCard {
  CheatCard(category: String, title: String, summary: String, code: String)
}

pub type XRayModule {
  XRayModule(
    file_path: String,
    title: String,
    role: String,
    gleam_features: List(String),
    highlight_code: String,
    try_modifying_idea: String,
  )
}

pub fn all_cheat_cards() -> List(CheatCard) {
  [
    CheatCard(
      category: "基本と型",
      title: "プリミティブ型と演算子",
      summary: "Int と Float の演算子が明確に区別され、文字列連結は <> を使います。",
      code: string.join(
        [
          "let hp: Int = 100 + 20",
          "let speed: Float = 1.5 *. 2.0",
          "let name: String = \"Lucy\" <> \" ⭐\"",
          "let ok: Bool = True && !False",
        ],
        "\n",
      ),
    ),
    CheatCard(
      category: "基本と型",
      title: "デバッグの相棒 `echo`",
      summary: "任意の式の前に `echo` を置くだけで、値を出力しつつそのまま元の値を返します！パイプの途中にも挟めます。",
      code: string.join(
        [
          "[1, 2, 3]",
          "|> list.map(fn(x) { x * 10 })",
          "|> echo  // ← コンソールに [10, 20, 30] を表示してそのまま次へ流す！",
          "|> int.sum",
        ],
        "\n",
      ),
    ),
    CheatCard(
      category: "関数とパイプ",
      title: "関数定義・ラベル付き引数・return 不要",
      summary: "最後の式が自動的に戻り値になります。引数に公開ラベルを付けると呼び出し側が読みやすくなります。",
      code: string.join(
        [
          "pub fn damage(attack atk: Int, defense def: Int) -> Int {",
          "  int.max(1, atk - def)",
          "}",
          "",
          "// ラベル付きで呼び出せる！",
          "let dmg = damage(attack: 50, defense: 18)",
        ],
        "\n",
      ),
    ),
    CheatCard(
      category: "関数とパイプ",
      title: "パイプ演算子 `|>` と関数キャプチャ `_`",
      summary: "左の値を右の関数へ流し込みます。`_` を使うと第2引数以降にも自在に差し込めます。",
      code: string.join(
        [
          "\"  gleam dojo  \"",
          "|> string.trim           // 第1引数に入る",
          "|> string.uppercase",
          "|> string.append(\"⭐ \", _) // _ の位置（第2引数）に入る！",
        ],
        "\n",
      ),
    ),
    CheatCard(
      category: "型とパターンマッチ",
      title: "カスタム型（代数的データ型）と `case`",
      summary: "`if` の代わりにすべて `case` で分岐します。パターン漏れはコンパイラが100%検出します。",
      code: string.join(
        [
          "pub type Item {",
          "  Potion(heal: Int)",
          "  Key(door_name: String)",
          "  EmptyBox",
          "}",
          "",
          "pub fn describe(item: Item) -> String {",
          "  case item {",
          "    Potion(h) if h >= 100 -> \"超回復ポーション！\"",
          "    Potion(h) -> \"HPを \" <> int.to_string(h) <> \" 回復\"",
          "    Key(door) -> door <> \" の鍵\"",
          "    EmptyBox -> \"空っぽ…\"",
          "  }",
          "}",
        ],
        "\n",
      ),
    ),
    CheatCard(
      category: "型とパターンマッチ",
      title: "リストと文字列のパターンマッチ・レコード更新",
      summary: "`[first, ..rest]` でリスト分解、`\"prefix\" <> rest` で文字列分解、`Type(..old, field: new)` で不変更新！",
      code: string.join(
        [
          "// リスト先頭と残りの分解",
          "case scores {",
          "  [] -> \"データなし\"",
          "  [top, ..rest] -> \"首位: \" <> int.to_string(top)",
          "}",
          "",
          "// 不変レコードのコピー更新",
          "let next_hero = Hero(..hero, level: hero.level + 1)",
        ],
        "\n",
      ),
    ),
    CheatCard(
      category: "エラー処理と use",
      title: "`Result(ok, err)` と `Option(a)`",
      summary: "Gleam には `null` も例外もありません。失敗しうる処理は `Result`、値の有無は `Option` で型に表します。",
      code: string.join(
        [
          "import gleam/int",
          "import gleam/option.{type Option, None, Some}",
          "import gleam/result",
          "",
          "let n: Int = int.parse(\"42\") |> result.unwrap(0)",
          "let nick: Option(String) = Some(\"ルーシー\")",
        ],
        "\n",
      ),
    ),
    CheatCard(
      category: "エラー処理と use",
      title: "`use` 式によるフラットなエラー連鎖",
      summary: "コールバックを受け取る高階関数（`result.try` や `list.flat_map`、デコーダなど）をネストゼロで書ける構文糖衣です！",
      code: string.join(
        [
          "pub fn calc_ratio(a_s: String, b_s: String) -> Result(Int, String) {",
          "  use a <- result.try(int.parse(a_s) |> result.replace_error(\"aが数値でない\"))",
          "  use b <- result.try(int.parse(b_s) |> result.replace_error(\"bが数値でない\"))",
          "  use <- bool.guard(when: b == 0, return: Error(\"0では割れません\"))",
          "  Ok(a / b)",
          "}",
        ],
        "\n",
      ),
    ),
  ]
}

pub fn all_xray_modules() -> List(XRayModule) {
  [
    XRayModule(
      file_path: "src/gleam_dojo/tea.gleam",
      title: "1. 自作 TEA（The Elm Architecture）仮想DOMエンジン",
      role: "この画面そのものを描画している、純粋 Gleam 製の宣言的 UI フレームワーク（Lustre と同じ設計思想）です！",
      gleam_features: [
        "ジェネリックな再帰カスタム型 Element(msg)",
        "イベントハンドラを関数値として持つ Attr(msg)",
        "副作用をデータとして分離する Effect(msg)",
        "@external(javascript, ...) による最小限の DOM パッチ FFI",
      ],
      highlight_code: string.join(
        [
          "pub type Element(msg) {",
          "  Text(String)",
          "  Node(tag: String, attrs: List(Attr(msg)), children: List(Element(msg)))",
          "  Empty",
          "}",
          "",
          "// Model と Msg を受け取り、新しい状態と副作用を返す単方向データフロー",
          "// update : fn(model, msg) -> #(model, Effect(msg))",
        ],
        "\n",
      ),
      try_modifying_idea: "tea.gleam を開いて、ボタンやカードのヘルパー関数がどう HTML ノードを組み立てているか見てみよう！",
    ),
    XRayModule(
      file_path: "src/gleam_dojo/pipe_game.gleam",
      title: "2. パイプ＆型フロー・ミニ型チェッカー",
      role: "「パイプ＆型パズル」タブで、ブロックをつないだ瞬間に型エラーや中間値を計算している純粋関数エンジンです。",
      gleam_features: [
        "Gleam の型自体をカスタム型 PType / PValue で表現",
        "list.fold と Result の組み合わせで型エラー時に即停止",
        "一級関数 apply: fn(PValue) -> PValue をレコードに格納",
      ],
      highlight_code: string.join(
        [
          "case actual_t == block.in_type {",
          "  True -> #([StepOk(block, block.apply(curr_val)), ..traces], Ok(next_val))",
          "  False -> #([StepTypeError(block, block.in_type, actual_t), ..traces], Error(msg))",
          "}",
        ],
        "\n",
      ),
      try_modifying_idea: "all_puzzles() にあなたオリジナルの Stage 7 パズルを1つ追加して gleam build してみよう！",
    ),
    XRayModule(
      file_path: "src/gleam_dojo/error_helper.gleam",
      title: "3. ルーシーの日本語エラー通訳器",
      role: "本物の Gleam コンパイラが出した英語エラーを解析し、初心者がつまずきやすい原因を日本語で案内します。",
      gleam_features: [
        "タプル #(Bool, LucyAdvice) のリストによる宣言的ルール定義",
        "再帰関数 find_matching_rule とリストパターンマッチ [#(True, advice), ..]",
      ],
      highlight_code: string.join(
        [
          "fn find_matching_rule(rules: List(#(Bool, LucyAdvice)), fallback: LucyAdvice) -> LucyAdvice {",
          "  case rules {",
          "    [] -> fallback",
          "    [#(True, advice), ..] -> advice",
          "    [#(False, _), ..rest] -> find_matching_rule(rest, fallback)",
          "  }",
          "}",
        ],
        "\n",
      ),
      try_modifying_idea: "自分がよく遭遇するエラーパターンを見つけたら rules リストに新しいアドバイスを追加してみよう！",
    ),
    XRayModule(
      file_path: "src/gleam_dojo/types.gleam",
      title: "4. 学習データ・バッジ判定・JSON デコーダ",
      role: "XP・レベル・称号計算と、localStorage 用の型安全な JSON エンコード／デコードを担当します。",
      gleam_features: [
        "gleam/dynamic/decode と use 式による型安全な JSON デコード",
        "case + ガード条件 (l if l >= 10 -> ...) による称号判定",
      ],
      highlight_code: string.join(
        [
          "let decoder = {",
          "  use completed_quests <- decode.field(\"completed_quests\", decode.list(decode.string))",
          "  use xp <- decode.field(\"xp\", decode.int)",
          "  // ...",
          "  decode.success(Progress(completed_quests:, ..., xp:, streak:))",
          "}",
        ],
        "\n",
      ),
      try_modifying_idea: "rank_title 関数の称号や all_badges() に新しいオリジナル実績バッジを追加してみよう！",
    ),
    XRayModule(
      file_path: "src/gleam_dojo/server.gleam",
      title: "5. フルスタック Gleam ローカル実行サーバー",
      role: "ブラウザから送られた Gleam コードを `.sandbox_runner` で実際に `gleam run` して結果を返すバックエンドも Gleam 製！",
      gleam_features: [
        "フロントエンドとバックエンドで types.gleam / error_helper.gleam をコード共有！",
        "Node.js HTTP & 子プロセス FFI と Gleam の JSON ルーティングの連携",
      ],
      highlight_code: string.join(
        [
          "// フロントエンドと同じ error_helper モジュールをサーバー側の Gleam でもそのまま再利用！",
          "let advice = error_helper.analyze_error(output, code)",
        ],
        "\n",
      ),
      try_modifying_idea: "同じ型・同じ関数をブラウザとサーバーの両方で共有できる「フルスタック Gleam」の心地よさを体感しよう！",
    ),
  ]
}
