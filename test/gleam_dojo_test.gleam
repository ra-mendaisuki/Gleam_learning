//// ルーシーの Gleam 道場 ⭐ — ユニットテストスイート
////
//// `gleam test`（または `.\gleam.cmd test`）で実行できます！
//// Gleam 1.11 以降で導入された言語組み込みの `assert` 式を使って、
//// クエスト判定・パイプパズル型チェッカー・エラー通訳・TEA 状態遷移を検証しています。

import gleam/list
import gleam/string
import gleam_dojo/app_state.{
  AddPipeBlock, AnswerQuiz, QuestRunCompleted, SelectQuest, SwitchTab,
}
import gleam_dojo/error_helper
import gleam_dojo/pipe_game
import gleam_dojo/quests.{QuestOutputMismatch, QuestPassed}
import gleam_dojo/server
import gleam_dojo/types.{PipeGameTab}
import gleeunit

pub fn main() -> Nil {
  gleeunit.main()
}

// 1. Progress の JSON エンコード＆デコード往復テスト
pub fn progress_json_roundtrip_test() {
  let original =
    types.Progress(
      completed_quests: ["q01_hello_lucy", "q05_pipe_magic"],
      bonus_quests: ["q05_pipe_magic"],
      solved_puzzles: ["p1_star_badge"],
      quiz_best_score: 9,
      xp: 260,
      streak: 4,
    )

  let encoded = types.encode_progress(original)
  let decoded = types.decode_progress(encoded)

  assert decoded == Ok(original)
  assert types.calculate_level(260) == 3
  assert types.is_badge_unlocked(original, "first_gleam") == True
  assert types.is_badge_unlocked(original, "quiz_ace") == True
}

// 2. 全14クエストの整合性＆正解出力チェックテスト
pub fn all_quests_integrity_test() {
  let all = quests.all_quests()
  assert list.length(all) == 14

  // すべてのクエストで expected_outputs を連結した出力が模範解答コードで合格判定になるか検証
  list.each(all, fn(q) {
    let fake_stdout = string.join(q.expected_outputs, "\n")
    let check = quests.verify_quest(q, fake_stdout, q.solution_code)
    case check {
      QuestPassed(_, _) -> Nil
      QuestOutputMismatch(_) -> panic as { "Quest failed self-check: " <> q.id }
    }
  })
}

// 3. パイプライン＆型フローパズルの正常クリアと型不一致検出テスト
pub fn pipe_puzzle_engine_test() {
  let p1 = pipe_game.find_puzzle("p1_star_badge")

  // 正解パイプライン: trim -> upper -> prefix_star
  let solved_eval =
    pipe_game.evaluate_pipeline(p1, ["trim", "upper", "prefix_star"])
  assert solved_eval.is_solved == True

  // Stage 1 の生成コードに不要な import (gleam/int, gleam/list) が含まれないことを検証！
  assert string.contains(
    solved_eval.generated_gleam_code,
    "import gleam/string",
  )
  assert !string.contains(solved_eval.generated_gleam_code, "import gleam/int")
  assert !string.contains(solved_eval.generated_gleam_code, "import gleam/list")

  // 型エラーのパイプライン: str_len (String -> Int) の直後に upper (String -> String) を接続
  let err_eval = pipe_game.evaluate_pipeline(p1, ["str_len", "upper"])
  assert err_eval.is_solved == False
  case err_eval.final_value {
    Error(msg) -> {
      assert string.contains(msg, "型エラー")
    }
    Ok(_) -> panic as "Expected a type mismatch error!"
  }
}

// 4. ルーシーの日本語コンパイラエラー通訳テスト
pub fn error_helper_translation_test() {
  // Float / Int 混同エラー
  let float_advice =
    error_helper.analyze_error(
      "Type mismatch\nExpected type:\n    Int\nFound type:\n    Float",
      "let x = 1 + 2.5",
    )
  assert string.contains(float_advice.title, "Float")

  // if / else 構文エラー
  let if_advice =
    error_helper.analyze_error(
      "Syntax error: Unexpected token",
      "if x > 0 { 1 } else { 0 }",
    )
  assert string.contains(if_advice.title, "case")
}

// 5. TEA (app_state.update) の状態遷移テスト（ブラウザ不要！）
pub fn tea_state_transitions_test() {
  let #(m0, _) = app_state.init_with_progress(types.empty_progress())

  // タブ切り替え
  let #(m1, _) = app_state.update(m0, SwitchTab(PipeGameTab))
  assert m1.active_tab == PipeGameTab

  // パズルクリアで XP 獲得
  let #(m2, _) = app_state.update(m1, AddPipeBlock("trim"))
  let #(m3, _) = app_state.update(m2, AddPipeBlock("upper"))
  let #(m4, _) = app_state.update(m3, AddPipeBlock("prefix_star"))
  assert m4.progress.xp == 50
  assert list.contains(m4.progress.solved_puzzles, "p1_star_badge")

  // クイズ第1問（正解は index 1: "1.5 +. 2.5"）
  let #(m5, _) = app_state.update(m4, AnswerQuiz(1))
  assert m5.quiz_score == 1
  assert m5.quiz_combo == 1

  // クエストクリア通知のシミュレーション
  let #(m6, _) = app_state.update(m5, SelectQuest("q01_hello_lucy"))
  let ok_resp =
    server.build_run_response(
      "let x = \"a\" <> \"b\"",
      0,
      "こんにちは、ルーシー！⭐\n",
      "",
      False,
      42,
    )
  let #(m7, _) = app_state.update(m6, QuestRunCompleted(ok_resp))
  assert list.contains(m7.progress.completed_quests, "q01_hello_lucy")
}

// 6. サーバー側の入力バリデーション（@external ブロックなど）テスト
pub fn server_code_validation_test() {
  assert server.validate_playground_code("   ") != Ok("   ")
  assert server.validate_playground_code("@external(javascript, \"a\", \"b\")")
    != Ok("@external(javascript, \"a\", \"b\")")
  assert server.validate_playground_code("pub fn main() { Nil }")
    == Ok("pub fn main() { Nil }")
}
