//// パイプライン＆型フロー・パズルゲームエンジン 🧩
////
//// このモジュールは **100% 純粋な Gleam** で書かれたミニ型チェッカー＆評価器です！
//// ブロックをクリックして `|>` パイプラインを組み立てると、
//// 各ステップでの「値」と「Gleam の型」の変化をリアルタイムで可視化します。

import gleam/int
import gleam/list
import gleam/string

/// パズル内で扱う Gleam の型（代数的データ型で型システム自体を表現！）
pub type PType {
  TInt
  TString
  TBool
  TListInt
  TListString
}

/// パズル内で流れる実際の値
pub type PValue {
  VInt(Int)
  VString(String)
  VBool(Bool)
  VListInt(List(Int))
  VListString(List(String))
}

/// パイプラインに差し込める1つの関数ブロック
pub type PipeBlock {
  PipeBlock(
    id: String,
    code_label: String,
    in_type: PType,
    out_type: PType,
    description: String,
    apply: fn(PValue) -> PValue,
  )
}

/// パズル1問分の定義
pub type PipePuzzle {
  PipePuzzle(
    id: String,
    title: String,
    story: String,
    xp_reward: Int,
    initial_code: String,
    initial_value: PValue,
    target_value: PValue,
    available_blocks: List(PipeBlock),
    hint: String,
  )
}

/// パイプラインの1ステップ評価結果
pub type StepTrace {
  StepOk(block: PipeBlock, value: PValue)
  StepTypeError(block: PipeBlock, expected: PType, actual: PType)
}

/// パイプライン全体の評価サマリー
pub type PipelineEval {
  PipelineEval(
    traces: List(StepTrace),
    final_value: Result(PValue, String),
    is_solved: Bool,
    generated_gleam_code: String,
  )
}

/// 型の文字列表現（Gleam の型表記そのまま！）
pub fn type_to_string(t: PType) -> String {
  case t {
    TInt -> "Int"
    TString -> "String"
    TBool -> "Bool"
    TListInt -> "List(Int)"
    TListString -> "List(String)"
  }
}

/// 値からその型を取得
pub fn value_type(v: PValue) -> PType {
  case v {
    VInt(_) -> TInt
    VString(_) -> TString
    VBool(_) -> TBool
    VListInt(_) -> TListInt
    VListString(_) -> TListString
  }
}

/// 値を Gleam コード風の文字列にフォーマット
pub fn value_to_string(v: PValue) -> String {
  case v {
    VInt(n) -> int.to_string(n)
    VString(s) -> "\"" <> s <> "\""
    VBool(True) -> "True"
    VBool(False) -> "False"
    VListInt(nums) ->
      "[" <> string.join(list.map(nums, int.to_string), ", ") <> "]"
    VListString(strs) ->
      "["
      <> string.join(list.map(strs, fn(s) { "\"" <> s <> "\"" }), ", ")
      <> "]"
  }
}

/// ユーザーが選んだブロックID列からパイプラインを評価する純粋関数
pub fn evaluate_pipeline(
  puzzle: PipePuzzle,
  selected_block_ids: List(String),
) -> PipelineEval {
  let blocks =
    list.filter_map(selected_block_ids, fn(bid) {
      list.find(puzzle.available_blocks, fn(b) { b.id == bid })
    })

  let #(rev_traces, final_res) =
    list.fold(blocks, #([], Ok(puzzle.initial_value)), fn(acc, block) {
      let #(traces_so_far, current_res) = acc
      case current_res {
        Error(err) -> #(traces_so_far, Error(err))
        Ok(curr_val) -> {
          let actual_t = value_type(curr_val)
          case actual_t == block.in_type {
            True -> {
              let next_val = block.apply(curr_val)
              #([StepOk(block, next_val), ..traces_so_far], Ok(next_val))
            }
            False -> {
              let msg =
                "型エラー: `"
                <> block.code_label
                <> "` は `"
                <> type_to_string(block.in_type)
                <> "` を受け取りますが、前のステップの出力は `"
                <> type_to_string(actual_t)
                <> "` です！"
              #(
                [StepTypeError(block, block.in_type, actual_t), ..traces_so_far],
                Error(msg),
              )
            }
          }
        }
      }
    })

  let traces = list.reverse(rev_traces)
  let is_solved = case final_res {
    Ok(val) -> val == puzzle.target_value && !list.is_empty(blocks)
    Error(_) -> False
  }

  let generated_code = build_gleam_snippet(puzzle, blocks)

  PipelineEval(
    traces: traces,
    final_value: final_res,
    is_solved: is_solved,
    generated_gleam_code: generated_code,
  )
}

fn build_gleam_snippet(puzzle: PipePuzzle, blocks: List(PipeBlock)) -> String {
  let pipe_lines = case blocks {
    [] -> ["    " <> puzzle.initial_code]
    _ -> [
      "    " <> puzzle.initial_code,
      ..list.map(blocks, fn(b) { "    |> " <> b.code_label })
    ]
  }

  let body_expr = string.join(pipe_lines, "\n")

  // 実際に使われている標準ライブラリだけを賢く import する（Unused import 警告ゼロ！）
  let imports =
    [
      #("int.", "import gleam/int"),
      #("list.", "import gleam/list"),
      #("string.", "import gleam/string"),
    ]
    |> list.filter_map(fn(pair) {
      let #(needle, import_line) = pair
      case string.contains(body_expr, needle) {
        True -> Ok(import_line)
        False -> Error(Nil)
      }
    })

  let header = case imports {
    [] -> ""
    _ -> string.join(imports, "\n") <> "\n\n"
  }

  header
  <> string.join(
    [
      "pub fn main() {",
      "  let result =",
      body_expr,
      "",
      "  echo result",
      "}",
    ],
    "\n",
  )
}

// ============================================================================
// 全6問の厳選パイプライン＆型フロー・パズルカタログ
// ============================================================================

pub fn all_puzzles() -> List(PipePuzzle) {
  [
    // パズル 1: 文字列クレンジング
    PipePuzzle(
      id: "p1_star_badge",
      title: "Stage 1: ルーシーの名札を整えよう",
      story: "空白だらけの小文字文字列から、大文字の名札 `\"STAR: LUCY\"` を作ろう！",
      xp_reward: 50,
      initial_code: "\"  lucy  \"",
      initial_value: VString("  lucy  "),
      target_value: VString("STAR: LUCY"),
      available_blocks: [
        PipeBlock(
          id: "trim",
          code_label: "string.trim",
          in_type: TString,
          out_type: TString,
          description: "前後の空白を取り除く",
          apply: fn(v) {
            case v {
              VString(s) -> VString(string.trim(s))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "upper",
          code_label: "string.uppercase",
          in_type: TString,
          out_type: TString,
          description: "アルファベットを大文字に変換",
          apply: fn(v) {
            case v {
              VString(s) -> VString(string.uppercase(s))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "prefix_star",
          code_label: "string.append(\"STAR: \", _)",
          in_type: TString,
          out_type: TString,
          description: "先頭に \"STAR: \" をくっつける（関数キャプチャ _）",
          apply: fn(v) {
            case v {
              VString(s) -> VString("STAR: " <> s)
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "str_len",
          code_label: "string.length",
          in_type: TString,
          out_type: TInt,
          description: "文字数を数える（String → Int に型が変わる罠ブロック！）",
          apply: fn(v) {
            case v {
              VString(s) -> VInt(string.length(s))
              _ -> v
            }
          },
        ),
      ],
      hint: "まず `string.trim` で空白を消し、`string.uppercase` で大文字にしてから、`string.append(\"STAR: \", _)` につなごう！",
    ),
    // パズル 2: 数値からメッセージ変換（型の遷移 Int -> Int -> String）
    PipePuzzle(
      id: "p2_power_calc",
      title: "Stage 2: スターパワー増幅回路",
      story: "初期エネルギー `7` を3倍にしてから `+ 4` し、文字列 `\"Power: 25\"` に変換しよう！型の変化（`Int` → `String`）に注目！",
      xp_reward: 60,
      initial_code: "7",
      initial_value: VInt(7),
      target_value: VString("Power: 25"),
      available_blocks: [
        PipeBlock(
          id: "mul3",
          code_label: "int.multiply(3)",
          in_type: TInt,
          out_type: TInt,
          description: "整数を3倍にする（第1引数に自動でパイプされる！）",
          apply: fn(v) {
            case v {
              VInt(n) -> VInt(n * 3)
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "add4",
          code_label: "int.add(4)",
          in_type: TInt,
          out_type: TInt,
          description: "整数に 4 を足す",
          apply: fn(v) {
            case v {
              VInt(n) -> VInt(n + 4)
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "to_str",
          code_label: "int.to_string",
          in_type: TInt,
          out_type: TString,
          description: "Int を String に型変換する",
          apply: fn(v) {
            case v {
              VInt(n) -> VString(int.to_string(n))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "label_power",
          code_label: "string.append(\"Power: \", _)",
          in_type: TString,
          out_type: TString,
          description: "先頭に \"Power: \" を付ける（String 専用！）",
          apply: fn(v) {
            case v {
              VString(s) -> VString("Power: " <> s)
              _ -> v
            }
          },
        ),
      ],
      hint: "`7 * 3 + 4 = 25` を作ってから、`int.to_string` で `String` 型に変えないと `string.append` には渡せないよ！",
    ),
    // パズル 3: リスト処理（List(Int) -> List(Int) -> Int）
    PipePuzzle(
      id: "p3_even_crystals",
      title: "Stage 3: 偶数クリスタル精製機",
      story: "採掘したリスト `[1, 2, 3, 4, 5, 6]` から **偶数だけ** を選び、それぞれ **10倍** にして、**合計値 `120`** を求めよう！",
      xp_reward: 70,
      initial_code: "[1, 2, 3, 4, 5, 6]",
      initial_value: VListInt([1, 2, 3, 4, 5, 6]),
      target_value: VInt(120),
      available_blocks: [
        PipeBlock(
          id: "filter_even",
          code_label: "list.filter(int.is_even)",
          in_type: TListInt,
          out_type: TListInt,
          description: "偶数だけを残す",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VListInt(list.filter(xs, int.is_even))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "map_x10",
          code_label: "list.map(fn(n) { n * 10 })",
          in_type: TListInt,
          out_type: TListInt,
          description: "各要素を10倍にする",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VListInt(list.map(xs, fn(n) { n * 10 }))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "sum",
          code_label: "int.sum",
          in_type: TListInt,
          out_type: TInt,
          description: "List(Int) の合計を計算して Int にする",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VInt(int.sum(xs))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "list_len",
          code_label: "list.length",
          in_type: TListInt,
          out_type: TInt,
          description: "要素数を返す（ダミーブロック）",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VInt(list.length(xs))
              _ -> v
            }
          },
        ),
      ],
      hint: "`list.filter(int.is_even)` で `[2, 4, 6]` → `list.map` で `[20, 40, 60]` → `int.sum` で `120`！",
    ),
    // パズル 4: CSV 文字列からの型安全な集計 (String -> List(String) -> List(Int) -> Int -> Bool)
    PipePuzzle(
      id: "p4_csv_decode",
      title: "Stage 4: 壊れた通信ログからの復旧",
      story: "通信文字列 `\"15,err,30,bad,60\"` をカンマで分割し、数値に変換できるものだけ取り出して合計し、ワープ必要量 `100` 以上か（`True`）判定しよう！",
      xp_reward: 85,
      initial_code: "\"15,err,30,bad,60\"",
      initial_value: VString("15,err,30,bad,60"),
      target_value: VBool(True),
      available_blocks: [
        PipeBlock(
          id: "split_comma",
          code_label: "string.split(\",\")",
          in_type: TString,
          out_type: TListString,
          description: "カンマで区切って List(String) にする",
          apply: fn(v) {
            case v {
              VString(s) -> VListString(string.split(s, ","))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "filter_map_int",
          code_label: "list.filter_map(int.parse)",
          in_type: TListString,
          out_type: TListInt,
          description: "Ok になった数値だけ集めて List(Int) にする超便利関数！",
          apply: fn(v) {
            case v {
              VListString(xs) -> VListInt(list.filter_map(xs, int.parse))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "sum_ints",
          code_label: "int.sum",
          in_type: TListInt,
          out_type: TInt,
          description: "数値リストの合計（15 + 30 + 60 = 105）",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VInt(int.sum(xs))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "gte_100",
          code_label: "fn(n) { n >= 100 }",
          in_type: TInt,
          out_type: TBool,
          description: "100 以上なら True を返す無名関数",
          apply: fn(v) {
            case v {
              VInt(n) -> VBool(n >= 100)
              _ -> v
            }
          },
        ),
      ],
      hint: "`String` → `List(String)` (`string.split`) → `List(Int)` (`list.filter_map`) → `Int` (`int.sum`) → `Bool` の順に型をつなごう！",
    ),
    // パズル 5: ランキング上位3件のフォーマット
    PipePuzzle(
      id: "p5_top_scores",
      title: "Stage 5: 銀河スコアボード Top 3",
      story: "バラバラのスコア `[40, 95, 10, 80, 95, 60]` から重複を消し、昇順ソート→逆順（降順）にして先頭2件を取り出し、`\"95 / 80\"` の文字列を作ろう！",
      xp_reward: 90,
      initial_code: "[40, 95, 10, 80, 95, 60]",
      initial_value: VListInt([40, 95, 10, 80, 95, 60]),
      target_value: VString("95 / 80"),
      available_blocks: [
        PipeBlock(
          id: "unique",
          code_label: "list.unique",
          in_type: TListInt,
          out_type: TListInt,
          description: "重複している要素を取り除く",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VListInt(list.unique(xs))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "sort_asc",
          code_label: "list.sort(int.compare)",
          in_type: TListInt,
          out_type: TListInt,
          description: "小さい順（昇順）にソートする",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VListInt(list.sort(xs, int.compare))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "reverse",
          code_label: "list.reverse",
          in_type: TListInt,
          out_type: TListInt,
          description: "リストの順番を逆（大きい順）にする",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VListInt(list.reverse(xs))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "take2",
          code_label: "list.take(2)",
          in_type: TListInt,
          out_type: TListInt,
          description: "先頭から2つだけ取り出す",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VListInt(list.take(xs, 2))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "map_to_str",
          code_label: "list.map(int.to_string)",
          in_type: TListInt,
          out_type: TListString,
          description: "List(Int) を List(String) に変換する",
          apply: fn(v) {
            case v {
              VListInt(xs) -> VListString(list.map(xs, int.to_string))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "join_slash",
          code_label: "string.join(\" / \")",
          in_type: TListString,
          out_type: TString,
          description: "文字列リストを \" / \" で連結する",
          apply: fn(v) {
            case v {
              VListString(xs) -> VString(string.join(xs, " / "))
              _ -> v
            }
          },
        ),
      ],
      hint: "`unique` → `sort` → `reverse` → `take(2)` で `[95, 80]` を作ってから、`list.map(int.to_string)` → `string.join(\" / \")` だ！",
    ),
    // パズル 6: 秘密の呪文デコーダー
    PipePuzzle(
      id: "p6_secret_spell",
      title: "Stage 6: 逆さまの星霊呪文",
      story: "暗号リスト `[\"🌟\", \"gleam\", \"love\", \"we\"]` を逆順にし、各単語を大文字に変換し、スペースでつないで `\"WE LOVE GLEAM 🌟\"` を復号しよう！",
      xp_reward: 80,
      initial_code: "[\"🌟\", \"gleam\", \"love\", \"we\"]",
      initial_value: VListString(["🌟", "gleam", "love", "we"]),
      target_value: VString("WE LOVE GLEAM 🌟"),
      available_blocks: [
        PipeBlock(
          id: "rev_str_list",
          code_label: "list.reverse",
          in_type: TListString,
          out_type: TListString,
          description: "文字列リストを逆順にする",
          apply: fn(v) {
            case v {
              VListString(xs) -> VListString(list.reverse(xs))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "map_upper",
          code_label: "list.map(string.uppercase)",
          in_type: TListString,
          out_type: TListString,
          description: "リスト内の各文字列を大文字にする",
          apply: fn(v) {
            case v {
              VListString(xs) -> VListString(list.map(xs, string.uppercase))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "join_space",
          code_label: "string.join(\" \")",
          in_type: TListString,
          out_type: TString,
          description: "スペース区切りで1つの String に結合",
          apply: fn(v) {
            case v {
              VListString(xs) -> VString(string.join(xs, " "))
              _ -> v
            }
          },
        ),
        PipeBlock(
          id: "drop_first",
          code_label: "list.drop(1)",
          in_type: TListString,
          out_type: TListString,
          description: "先頭1要素を捨てる（罠ブロック！）",
          apply: fn(v) {
            case v {
              VListString(xs) -> VListString(list.drop(xs, 1))
              _ -> v
            }
          },
        ),
      ],
      hint: "`list.reverse` で順番を直してから `list.map(_, string.uppercase)`（または `join` のあとに `uppercase` 相当）→ `string.join(_, \" \")`！",
    ),
  ]
}

/// ID からパズルを検索（見つからなければ最初のパズルを返す）
pub fn find_puzzle(id: String) -> PipePuzzle {
  let puzzles = all_puzzles()
  case list.find(puzzles, fn(p) { p.id == id }) {
    Ok(found) -> found
    Error(_) -> {
      let assert [first, ..] = puzzles
      first
    }
  }
}
