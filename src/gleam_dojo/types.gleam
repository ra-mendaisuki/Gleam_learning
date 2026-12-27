//// ルーシーの Gleam 道場 ⭐ — ドメイン型定義モジュール
////
//// このファイル自体も Gleam 学習の良い教材になっています！
//// - カスタム型（代数的データ型 / ADT）
//// - レコード更新構文
//// - `gleam/json` と `gleam/dynamic/decode` を使った型安全な JSON 変換
//// ぜひ中身も覗いてみてください。

import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option}

/// アプリ上部のナビゲーションタブを表すカスタム型（列挙型）
pub type Tab {
  DojoTab
  PipeGameTab
  QuizTab
  PlaygroundTab
  ReferenceTab
}

/// クエストの難易度ランク
pub type Difficulty {
  Sprout
  Star
  Comet
  Supernova
}

/// マスコット「ルーシー ⭐」の表情・ムード
pub type LucyMood {
  Happy
  Excited
  Thinking
  Cheering
  Proud
}

/// コンパイルエラー時にルーシーが日本語で教えてくれるアドバイス
pub type LucyAdvice {
  LucyAdvice(title: String, explanation: String, tip_code: String)
}

/// インタラクティブ道場の1クエスト分のデータ定義
pub type Quest {
  Quest(
    id: String,
    chapter: Int,
    chapter_title: String,
    title: String,
    subtitle: String,
    difficulty: Difficulty,
    xp_reward: Int,
    concept_tags: List(String),
    lesson_points: List(String),
    other_lang_note: String,
    mission: String,
    bonus_challenge: Option(#(String, String)),
    starter_code: String,
    hints: List(String),
    solution_code: String,
    expected_outputs: List(String),
  )
}

/// コード実行 API (`/api/run`) からのレスポンス結果
pub type ExecOutcome {
  ExecSuccess(stdout: String, warnings: String, duration_ms: Int)
  ExecCompileError(stderr: String, advice: LucyAdvice, duration_ms: Int)
  ExecSystemError(message: String)
}

/// 実績バッジ
pub type Badge {
  Badge(id: String, icon: String, name: String, description: String)
}

/// ユーザーの学習進捗データ（ブラウザの localStorage に JSON 保存されます）
pub type Progress {
  Progress(
    completed_quests: List(String),
    bonus_quests: List(String),
    solved_puzzles: List(String),
    quiz_best_score: Int,
    xp: Int,
    streak: Int,
  )
}

/// 初期状態の学習進捗
pub fn empty_progress() -> Progress {
  Progress(
    completed_quests: [],
    bonus_quests: [],
    solved_puzzles: [],
    quiz_best_score: 0,
    xp: 0,
    streak: 0,
  )
}

/// 難易度の日本語ラベル
pub fn difficulty_label(difficulty: Difficulty) -> String {
  case difficulty {
    Sprout -> "🌱 入門"
    Star -> "⭐ 初級"
    Comet -> "☄️ 中級"
    Supernova -> "🌟 卒業試験"
  }
}

/// 難易度に応じた CSS クラス名
pub fn difficulty_class(difficulty: Difficulty) -> String {
  case difficulty {
    Sprout -> "badge-sprout"
    Star -> "badge-star"
    Comet -> "badge-comet"
    Supernova -> "badge-supernova"
  }
}

/// XP から現在のレベルを計算（100 XP ごとにレベルアップ！）
pub fn calculate_level(xp: Int) -> Int {
  1 + xp / 120
}

/// 現在のレベル内での進捗パーセンテージ（0〜100）
pub fn level_progress_percent(xp: Int) -> Int {
  let rem = xp % 120
  rem * 100 / 120
}

/// レベルに応じた道場の称号を返す（ガード条件 `if` の活用例！）
pub fn rank_title(xp: Int) -> String {
  let level = calculate_level(xp)
  case level {
    l if l >= 10 -> "🌌 銀河の Gleam 師範"
    l if l >= 7 -> "🌟 超新星アーキテクト"
    l if l >= 5 -> "☄️ 流星のパイプ職人"
    l if l >= 3 -> "⭐ 輝く型安全ファイター"
    l if l >= 2 -> "✨ 星屑の見習い騎士"
    _ -> "🌱 Gleam 道場入門生"
  }
}

/// 全バッジ一覧
pub fn all_badges() -> List(Badge) {
  [
    Badge(
      id: "first_gleam",
      icon: "⭐",
      name: "はじめての閃光",
      description: "最初のクエストをクリアした！",
    ),
    Badge(
      id: "pipe_artisan",
      icon: "🔗",
      name: "パイプライン職人",
      description: "パイプ演算子 |> クエストまたはパズルを3つ達成！",
    ),
    Badge(
      id: "pattern_master",
      icon: "🎯",
      name: "パターンマッチの達人",
      description: "第4章・第5章のパターンマッチ課題を制覇！",
    ),
    Badge(
      id: "null_free",
      icon: "🛡️",
      name: "Null安全の守護者",
      description: "Option と Result のクエストを両方クリア！",
    ),
    Badge(
      id: "use_wizard",
      icon: "🪄",
      name: "use 式の魔術師",
      description: "Gleam 特有の use 式クエストをクリア！",
    ),
    Badge(
      id: "puzzle_champ",
      icon: "🧩",
      name: "型フロー・パズラー",
      description: "パイプ＆型パズルを5問以上クリア！",
    ),
    Badge(
      id: "quiz_ace",
      icon: "⚡",
      name: "型推論ブリッツのエース",
      description: "クイズで8問以上正解を達成！",
    ),
    Badge(
      id: "dojo_master",
      icon: "👑",
      name: "ルーシーの免許皆伝",
      description: "全14クエストをすべてクリア！おめでとう！",
    ),
  ]
}

/// 現在の進捗でバッジが解除されているか判定する純粋関数
pub fn is_badge_unlocked(progress: Progress, badge_id: String) -> Bool {
  let has_quest = fn(qid) { list.contains(progress.completed_quests, qid) }
  case badge_id {
    "first_gleam" -> !list.is_empty(progress.completed_quests)
    "pipe_artisan" ->
      has_quest("q05_pipe_magic")
      && {
        has_quest("q06_list_pipeline")
        || list.length(progress.solved_puzzles) >= 2
      }
    "pattern_master" ->
      has_quest("q07_case_and_guards")
      && has_quest("q08_custom_types")
      && has_quest("q10_list_recursion")
    "null_free" ->
      has_quest("q11_result_safety") && has_quest("q12_option_quest")
    "use_wizard" -> has_quest("q13_use_expression")
    "puzzle_champ" -> list.length(progress.solved_puzzles) >= 5
    "quiz_ace" -> progress.quiz_best_score >= 8
    "dojo_master" -> list.length(progress.completed_quests) >= 14
    _ -> False
  }
}

/// リストに重複なく要素を追加するヘルパー関数
pub fn add_unique(items: List(String), item: String) -> List(String) {
  case list.contains(items, item) {
    True -> items
    False -> list.append(items, [item])
  }
}

/// Progress を JSON 文字列へエンコード（localStorage 保存用）
pub fn encode_progress(progress: Progress) -> String {
  json.object([
    #("completed_quests", json.array(progress.completed_quests, json.string)),
    #("bonus_quests", json.array(progress.bonus_quests, json.string)),
    #("solved_puzzles", json.array(progress.solved_puzzles, json.string)),
    #("quiz_best_score", json.int(progress.quiz_best_score)),
    #("xp", json.int(progress.xp)),
    #("streak", json.int(progress.streak)),
  ])
  |> json.to_string
}

/// JSON 文字列から Progress を安全にデコード（`use` 式のリアルな活用例！）
pub fn decode_progress(raw_json: String) -> Result(Progress, json.DecodeError) {
  let decoder = {
    use completed_quests <- decode.field(
      "completed_quests",
      decode.list(decode.string),
    )
    use bonus_quests <- decode.field("bonus_quests", decode.list(decode.string))
    use solved_puzzles <- decode.field(
      "solved_puzzles",
      decode.list(decode.string),
    )
    use quiz_best_score <- decode.field("quiz_best_score", decode.int)
    use xp <- decode.field("xp", decode.int)
    use streak <- decode.field("streak", decode.int)
    decode.success(Progress(
      completed_quests:,
      bonus_quests:,
      solved_puzzles:,
      quiz_best_score:,
      xp:,
      streak:,
    ))
  }
  json.parse(from: raw_json, using: decoder)
}

/// 学習サマリー文字列の生成
pub fn progress_summary_text(progress: Progress) -> String {
  "Lv."
  <> int.to_string(calculate_level(progress.xp))
  <> " ("
  <> int.to_string(progress.xp)
  <> " XP)"
}
