//// ルーシーの Gleam 道場 ⭐ — アプリ状態管理 (TEA: Model / Msg / init / update)
////
//// Lustre / Elm と同じ単方向データフロー（The Elm Architecture）で実装されています。
//// UI のあらゆる操作は `Msg` カスタム型として `update` 純粋関数に集約されるため、
//// 状態遷移の見通しが抜群で、ブラウザなしでもユニットテストが可能です！

import gleam/dict.{type Dict}
import gleam/dynamic/decode
import gleam/int
import gleam/json
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import gleam_dojo/pipe_game
import gleam_dojo/quests.{
  type QuestCheckResult, QuestOutputMismatch, QuestPassed,
}
import gleam_dojo/quiz
import gleam_dojo/tea.{type Effect}
import gleam_dojo/types.{
  type ExecOutcome, type LucyMood, type Progress, type Tab, Cheering, DojoTab,
  Excited, ExecCompileError, ExecSuccess, ExecSystemError, Happy, LucyAdvice,
  PipeGameTab, PlaygroundTab, Proud, QuizTab, ReferenceTab, Thinking,
}

const storage_key = "gleam_dojo_progress_v1"

/// アプリ全体の単一状態ツリー（イミュータブルなレコード）
pub type Model {
  Model(
    active_tab: Tab,
    progress: Progress,
    show_badges_modal: Bool,
    confirm_reset: Bool,
    // ルーシーのセリフと表情
    lucy_mood: LucyMood,
    lucy_speech: String,
    // 1. 道場クエスト状態
    current_quest_id: String,
    quest_drafts: Dict(String, String),
    hint_count_shown: Int,
    show_solution: Bool,
    is_running_quest: Bool,
    quest_exec_result: Option(ExecOutcome),
    quest_verdict: Option(QuestCheckResult),
    just_earned_xp: Int,
    // 2. パイプ＆型パズル状態
    current_puzzle_id: String,
    puzzle_selected_blocks: List(String),
    show_puzzle_hint: Bool,
    // 3. 型推論ブリッツ（クイズ）状態
    quiz_index: Int,
    quiz_selected_choice: Option(Int),
    quiz_score: Int,
    quiz_combo: Int,
    quiz_finished: Bool,
    // 4. 自由プレイグラウンド状態
    playground_code: String,
    is_running_playground: Bool,
    playground_result: Option(ExecOutcome),
    // 5. チートシート＆コード解剖状態
    cheat_category_filter: String,
  )
}

/// ユーザー操作や非同期レスポンスを表すメッセージ型
pub type Msg {
  SwitchTab(Tab)
  ToggleBadgesModal(Bool)
  AskResetProgress
  CancelResetProgress
  ConfirmResetProgress
  // 道場クエスト系
  SelectQuest(String)
  UpdateQuestCode(String)
  RevealNextHint
  ToggleSolution
  ResetQuestCode
  RunQuestCode
  QuestRunCompleted(String)
  GoToNextQuest
  // パイプ＆型パズル系
  SelectPuzzle(String)
  AddPipeBlock(String)
  RemovePipeBlockAt(Int)
  ClearPipeBlocks
  TogglePuzzleHint
  OpenPuzzleInPlayground(String)
  // クイズ系
  AnswerQuiz(Int)
  NextQuizQuestion
  RestartQuiz
  // 自由プレイグラウンド系
  UpdatePlaygroundCode(String)
  LoadPlaygroundRecipe(String)
  RunPlaygroundCode
  PlaygroundRunCompleted(String)
  // チートシート系
  FilterCheatCategory(String)
  TrySnippetInPlayground(String)
}

/// 初期状態の構築（localStorage から前回の学習進捗を自動復元！）
pub fn init() -> #(Model, Effect(Msg)) {
  let saved_json = ffi_load_storage(storage_key)
  let initial_progress = case types.decode_progress(saved_json) {
    Ok(p) -> p
    Error(_) -> types.empty_progress()
  }

  init_with_progress(initial_progress)
}

/// テストからも直接呼び出せる純粋な初期化関数
pub fn init_with_progress(initial_progress: Progress) -> #(Model, Effect(Msg)) {
  let first_quest = quests.find_quest("q01_hello_lucy")
  let first_recipe_code = case quests.playground_recipes() {
    [first, ..] -> first.code
    [] ->
      "import gleam/io\n\npub fn main() {\n  io.println(\"Hello, Gleam!\")\n}"
  }

  let welcome_msg = case list.length(initial_progress.completed_quests) {
    0 -> "ようこそ『ルーシーの Gleam 道場』へ！⭐ 左のクエストを選んで、実際に Gleam コードを動かしながら楽しくマスターしよう！"
    n ->
      "おかえりなさい！現在 "
      <> int.to_string(n)
      <> "/14 クエスト達成済み（"
      <> types.rank_title(initial_progress.xp)
      <> "）だよ！今日も楽しく閃こう ⭐"
  }

  let model =
    Model(
      active_tab: DojoTab,
      progress: initial_progress,
      show_badges_modal: False,
      confirm_reset: False,
      lucy_mood: Happy,
      lucy_speech: welcome_msg,
      current_quest_id: first_quest.id,
      quest_drafts: dict.from_list([#(first_quest.id, first_quest.starter_code)]),
      hint_count_shown: 0,
      show_solution: False,
      is_running_quest: False,
      quest_exec_result: None,
      quest_verdict: None,
      just_earned_xp: 0,
      current_puzzle_id: "p1_star_badge",
      puzzle_selected_blocks: [],
      show_puzzle_hint: False,
      quiz_index: 0,
      quiz_selected_choice: None,
      quiz_score: 0,
      quiz_combo: 0,
      quiz_finished: False,
      playground_code: first_recipe_code,
      is_running_playground: False,
      playground_result: None,
      cheat_category_filter: "すべて",
    )

  #(model, tea.none())
}

/// 現在選択中クエストのエディタ内コードを取得
pub fn current_quest_code(model: Model) -> String {
  case dict.get(model.quest_drafts, model.current_quest_id) {
    Ok(code) -> code
    Error(_) -> quests.find_quest(model.current_quest_id).starter_code
  }
}

/// 状態更新関数（Model + Msg -> #(新しいModel, 副作用Effect)）
pub fn update(model: Model, msg: Msg) -> #(Model, Effect(Msg)) {
  case msg {
    SwitchTab(tab) -> {
      let #(mood, speech) = case tab {
        DojoTab -> #(
          Happy,
          "道場クエストでは、本物の Gleam コンパイラでコードを動かしながら1歩ずつ学べるよ！（Ctrl+Enter でも実行OK！）",
        )
        PipeGameTab -> #(
          Excited,
          "パイプ＆型パズルへようこそ！ブロックをクリックして `|>` でつなぎ、型と値がどう流れるか目で見て体感しよう 🧩",
        )
        QuizTab -> #(Cheering, "型推論＆構文ブリッツ！連続正解コンボでボーナス XP を狙おう ⚡")
        PlaygroundTab -> #(
          Happy,
          "自由実験プレイグラウンドだよ！気になるコードを書いたり、上のサンプルレシピを読み込んで改造して遊んでね 🧪",
        )
        ReferenceTab -> #(
          Proud,
          "Gleam 虎の巻と、このアプリ自身の Gleam ソースコード解剖だよ！アプリ自体がどう作られているかも覗いてみてね 🔍",
        )
      }
      #(
        Model(..model, active_tab: tab, lucy_mood: mood, lucy_speech: speech),
        tea.none(),
      )
    }

    ToggleBadgesModal(open) -> #(
      Model(..model, show_badges_modal: open, confirm_reset: False),
      tea.none(),
    )

    AskResetProgress -> #(Model(..model, confirm_reset: True), tea.none())

    CancelResetProgress -> #(Model(..model, confirm_reset: False), tea.none())

    ConfirmResetProgress -> {
      let fresh = types.empty_progress()
      #(
        Model(
          ..model,
          progress: fresh,
          confirm_reset: False,
          show_badges_modal: False,
          lucy_mood: Happy,
          lucy_speech: "学習進捗をリセットしたよ！新鮮な気持ちでまた1から楽しもう ⭐",
        ),
        save_progress_effect(fresh),
      )
    }

    // ------------------------------------------------------------------------
    // 1. 道場クエスト
    // ------------------------------------------------------------------------
    SelectQuest(quest_id) -> {
      let q = quests.find_quest(quest_id)
      let drafts = case dict.has_key(model.quest_drafts, quest_id) {
        True -> model.quest_drafts
        False -> dict.insert(model.quest_drafts, quest_id, q.starter_code)
      }
      #(
        Model(
          ..model,
          current_quest_id: quest_id,
          quest_drafts: drafts,
          hint_count_shown: 0,
          show_solution: False,
          quest_exec_result: None,
          quest_verdict: None,
          just_earned_xp: 0,
          lucy_mood: Happy,
          lucy_speech: "『" <> q.title <> "』に挑戦しよう！" <> q.subtitle <> " ⭐",
        ),
        tea.none(),
      )
    }

    UpdateQuestCode(new_code) -> {
      let drafts =
        dict.insert(model.quest_drafts, model.current_quest_id, new_code)
      #(Model(..model, quest_drafts: drafts), tea.none())
    }

    RevealNextHint -> {
      let q = quests.find_quest(model.current_quest_id)
      let total_hints = list.length(q.hints)
      let next_count = int.min(total_hints, model.hint_count_shown + 1)
      #(
        Model(
          ..model,
          hint_count_shown: next_count,
          lucy_mood: Thinking,
          lucy_speech: "ヒントを開いたよ！じっくり見比べて試してみてね 💡",
        ),
        tea.none(),
      )
    }

    ToggleSolution -> #(
      Model(
        ..model,
        show_solution: !model.show_solution,
        lucy_mood: Happy,
        lucy_speech: "模範解答も参考にして大丈夫！自分の手で打ち直して実行してみるとすごく身につくよ ✨",
      ),
      tea.none(),
    )

    ResetQuestCode -> {
      let q = quests.find_quest(model.current_quest_id)
      let drafts = dict.insert(model.quest_drafts, q.id, q.starter_code)
      #(
        Model(
          ..model,
          quest_drafts: drafts,
          quest_exec_result: None,
          quest_verdict: None,
          just_earned_xp: 0,
          lucy_mood: Happy,
          lucy_speech: "初期コードにリセットしたよ！もう一度書いてみよう ↺",
        ),
        tea.none(),
      )
    }

    RunQuestCode -> {
      case model.is_running_quest {
        True -> #(model, tea.none())
        False -> {
          let code = current_quest_code(model)
          #(
            Model(
              ..model,
              is_running_quest: True,
              just_earned_xp: 0,
              lucy_mood: Thinking,
              lucy_speech: "Gleam コンパイラで型チェック＆実行中だよ…⚡",
            ),
            run_code_effect(code, QuestRunCompleted),
          )
        }
      }
    }

    QuestRunCompleted(raw_json) -> {
      let outcome = decode_exec_response(raw_json)
      let quest = quests.find_quest(model.current_quest_id)
      let user_code = current_quest_code(model)

      case outcome {
        ExecSuccess(stdout, _, _) -> {
          let check = quests.verify_quest(quest, stdout, user_code)
          case check {
            QuestPassed(got_bonus, _) -> {
              let already_done =
                list.contains(model.progress.completed_quests, quest.id)
              let already_bonus =
                list.contains(model.progress.bonus_quests, quest.id)

              let base_xp = case already_done {
                True -> 0
                False -> quest.xp_reward
              }
              let bonus_xp = case got_bonus && !already_bonus {
                True -> 20
                False -> 0
              }
              let gained = base_xp + bonus_xp

              let updated_completed =
                types.add_unique(model.progress.completed_quests, quest.id)
              let updated_bonus = case got_bonus {
                True -> types.add_unique(model.progress.bonus_quests, quest.id)
                False -> model.progress.bonus_quests
              }
              let next_progress =
                types.Progress(
                  ..model.progress,
                  completed_quests: updated_completed,
                  bonus_quests: updated_bonus,
                  xp: model.progress.xp + gained,
                  streak: model.progress.streak + 1,
                )

              let speech = case gained > 0 {
                True ->
                  "やったー！！クエストクリアおめでとう 🎉 +"
                  <> int.to_string(gained)
                  <> " XP ゲット！（現在 "
                  <> types.rank_title(next_progress.xp)
                  <> "）"
                False -> "見事クリア！何度動かして実験しても素晴らしいコードだね ⭐"
              }

              #(
                Model(
                  ..model,
                  is_running_quest: False,
                  quest_exec_result: Some(outcome),
                  quest_verdict: Some(check),
                  progress: next_progress,
                  just_earned_xp: gained,
                  lucy_mood: Cheering,
                  lucy_speech: speech,
                ),
                save_progress_effect(next_progress),
              )
            }

            QuestOutputMismatch(_) -> #(
              Model(
                ..model,
                is_running_quest: False,
                quest_exec_result: Some(outcome),
                quest_verdict: Some(check),
                lucy_mood: Thinking,
                lucy_speech: "コンパイルと実行は成功したよ！あと少しだけ出力をミッションの指定に合わせてみよう 🔍",
              ),
              tea.none(),
            )
          }
        }

        ExecCompileError(_, advice, _) -> #(
          Model(
            ..model,
            is_running_quest: False,
            quest_exec_result: Some(outcome),
            quest_verdict: None,
            lucy_mood: Thinking,
            lucy_speech: "コンパイラが実行前に問題を教えてくれたよ！"
              <> advice.title
              <> " 下の解説を見てみてね ⭐",
          ),
          tea.none(),
        )

        ExecSystemError(err_msg) -> #(
          Model(
            ..model,
            is_running_quest: False,
            quest_exec_result: Some(outcome),
            quest_verdict: None,
            lucy_mood: Thinking,
            lucy_speech: "通信エラーが起きたみたい: " <> err_msg,
          ),
          tea.none(),
        )
      }
    }

    GoToNextQuest -> {
      case quests.next_quest_id(model.current_quest_id) {
        Ok(next_id) -> update(model, SelectQuest(next_id))
        Error(_) -> #(
          Model(
            ..model,
            show_badges_modal: True,
            lucy_mood: Proud,
            lucy_speech: "全14クエスト制覇！！あなたは立派な Gleam 使いだよ！パイプパズルや自由プレイグラウンドでもっと遊ぼう 👑",
          ),
          tea.none(),
        )
      }
    }

    // ------------------------------------------------------------------------
    // 2. パイプ＆型パズル
    // ------------------------------------------------------------------------
    SelectPuzzle(puzzle_id) -> {
      let pz = pipe_game.find_puzzle(puzzle_id)
      #(
        Model(
          ..model,
          current_puzzle_id: puzzle_id,
          puzzle_selected_blocks: [],
          show_puzzle_hint: False,
          lucy_mood: Excited,
          lucy_speech: pz.title <> "！パレットから関数ブロックを選んでパイプラインを作ろう 🧩",
        ),
        tea.none(),
      )
    }

    AddPipeBlock(block_id) -> {
      let next_blocks = list.append(model.puzzle_selected_blocks, [block_id])
      let puzzle = pipe_game.find_puzzle(model.current_puzzle_id)
      let eval = pipe_game.evaluate_pipeline(puzzle, next_blocks)

      case eval.is_solved {
        True -> {
          let already = list.contains(model.progress.solved_puzzles, puzzle.id)
          let gained = case already {
            True -> 0
            False -> puzzle.xp_reward
          }
          let next_progress =
            types.Progress(
              ..model.progress,
              solved_puzzles: types.add_unique(
                model.progress.solved_puzzles,
                puzzle.id,
              ),
              xp: model.progress.xp + gained,
              streak: model.progress.streak + 1,
            )
          let msg_text = case gained > 0 {
            True -> "パズル完成！！型がピタッとつながったね 🎉 +" <> int.to_string(gained) <> " XP！"
            False -> "パズル完成！美しいパイプラインだね ✨"
          }
          #(
            Model(
              ..model,
              puzzle_selected_blocks: next_blocks,
              progress: next_progress,
              lucy_mood: Cheering,
              lucy_speech: msg_text,
            ),
            save_progress_effect(next_progress),
          )
        }
        False -> {
          let #(mood, speech) = case eval.final_value {
            Error(type_err) -> #(
              Thinking,
              "おっと！" <> type_err <> "（ブロックの ✕ ボタンで外せるよ！）",
            )
            Ok(curr) -> #(
              Happy,
              "現在の出力は "
                <> pipe_game.value_to_string(curr)
                <> " : "
                <> pipe_game.type_to_string(pipe_game.value_type(curr))
                <> " だよ！ゴールまであと少し！",
            )
          }
          #(
            Model(
              ..model,
              puzzle_selected_blocks: next_blocks,
              lucy_mood: mood,
              lucy_speech: speech,
            ),
            tea.none(),
          )
        }
      }
    }

    RemovePipeBlockAt(target_idx) -> {
      let next_blocks = remove_at(model.puzzle_selected_blocks, target_idx)
      #(Model(..model, puzzle_selected_blocks: next_blocks), tea.none())
    }

    ClearPipeBlocks -> #(
      Model(
        ..model,
        puzzle_selected_blocks: [],
        lucy_mood: Happy,
        lucy_speech: "パイプラインを空に戻したよ！最初から組み立ててみよう ↺",
      ),
      tea.none(),
    )

    TogglePuzzleHint -> #(
      Model(..model, show_puzzle_hint: !model.show_puzzle_hint),
      tea.none(),
    )

    OpenPuzzleInPlayground(code) -> #(
      Model(
        ..model,
        active_tab: PlaygroundTab,
        playground_code: code,
        is_running_playground: True,
        lucy_mood: Excited,
        lucy_speech: "パズルで作ったパイプラインを本物の Gleam コンパイラで実行中だよ！🧪",
      ),
      run_code_effect(code, PlaygroundRunCompleted),
    )

    // ------------------------------------------------------------------------
    // 3. 型推論＆構文クイズ・ブリッツ
    // ------------------------------------------------------------------------
    AnswerQuiz(choice_idx) -> {
      case model.quiz_selected_choice {
        Some(_) -> #(model, tea.none())
        None -> {
          case quiz.get_question(model.quiz_index) {
            Error(_) -> #(model, tea.none())
            Ok(q) -> {
              let is_correct = choice_idx == q.correct_index
              case is_correct {
                True -> {
                  let new_combo = model.quiz_combo + 1
                  let new_score = model.quiz_score + 1
                  let xp_gain = 15 + int.min(25, new_combo * 5)
                  let best = int.max(model.progress.quiz_best_score, new_score)
                  let next_progress =
                    types.Progress(
                      ..model.progress,
                      quiz_best_score: best,
                      xp: model.progress.xp + xp_gain,
                      streak: model.progress.streak + 1,
                    )
                  #(
                    Model(
                      ..model,
                      quiz_selected_choice: Some(choice_idx),
                      quiz_score: new_score,
                      quiz_combo: new_combo,
                      progress: next_progress,
                      lucy_mood: Cheering,
                      lucy_speech: "大正解！！🔥 "
                        <> int.to_string(new_combo)
                        <> "連続コンボ！（+"
                        <> int.to_string(xp_gain)
                        <> " XP）",
                    ),
                    save_progress_effect(next_progress),
                  )
                }
                False -> #(
                  Model(
                    ..model,
                    quiz_selected_choice: Some(choice_idx),
                    quiz_combo: 0,
                    lucy_mood: Thinking,
                    lucy_speech: "惜しいっ！下の解説ポイントを読むと一気に理解が深まるよ 💡",
                  ),
                  tea.none(),
                )
              }
            }
          }
        }
      }
    }

    NextQuizQuestion -> {
      let total = list.length(quiz.all_questions())
      let next_idx = model.quiz_index + 1
      case next_idx >= total {
        True -> #(
          Model(
            ..model,
            quiz_finished: True,
            lucy_mood: Proud,
            lucy_speech: "全"
              <> int.to_string(total)
              <> "問フィニッシュ！スコアは "
              <> int.to_string(model.quiz_score)
              <> " / "
              <> int.to_string(total)
              <> " だったよ！お見事 ⭐",
          ),
          tea.none(),
        )
        False -> #(
          Model(
            ..model,
            quiz_index: next_idx,
            quiz_selected_choice: None,
            lucy_mood: Happy,
            lucy_speech: "第 "
              <> int.to_string(next_idx + 1)
              <> " 問！じっくりコードと型を見抜こう ⚡",
          ),
          tea.none(),
        )
      }
    }

    RestartQuiz -> #(
      Model(
        ..model,
        quiz_index: 0,
        quiz_selected_choice: None,
        quiz_score: 0,
        quiz_combo: 0,
        quiz_finished: False,
        lucy_mood: Excited,
        lucy_speech: "クイズ再挑戦スタート！全問正解コンボを目指そう 🔥",
      ),
      tea.none(),
    )

    // ------------------------------------------------------------------------
    // 4. 自由実験プレイグラウンド
    // ------------------------------------------------------------------------
    UpdatePlaygroundCode(code) -> #(
      Model(..model, playground_code: code),
      tea.none(),
    )

    LoadPlaygroundRecipe(recipe_id) -> {
      case list.find(quests.playground_recipes(), fn(r) { r.id == recipe_id }) {
        Ok(recipe) -> #(
          Model(
            ..model,
            playground_code: recipe.code,
            playground_result: None,
            lucy_mood: Excited,
            lucy_speech: "レシピ『"
              <> recipe.title
              <> "』を読み込んだよ！▶ 実行ボタンを押して動かしてみよう！",
          ),
          tea.none(),
        )
        Error(_) -> #(model, tea.none())
      }
    }

    RunPlaygroundCode -> {
      case model.is_running_playground {
        True -> #(model, tea.none())
        False -> #(
          Model(
            ..model,
            is_running_playground: True,
            lucy_mood: Thinking,
            lucy_speech: "プレイグラウンドのコードを Gleam コンパイラで実行中…⚡",
          ),
          run_code_effect(model.playground_code, PlaygroundRunCompleted),
        )
      }
    }

    PlaygroundRunCompleted(raw_json) -> {
      let outcome = decode_exec_response(raw_json)
      let #(mood, speech) = case outcome {
        ExecSuccess(_, "", ms) -> #(
          Happy,
          "実行成功！（" <> int.to_string(ms) <> "ms）自由にコードを書き換えて試してみてね ⭐",
        )
        ExecSuccess(_, _, ms) -> #(
          Happy,
          "実行成功！（"
            <> int.to_string(ms)
            <> "ms）※ 未使用の変数や import についてのヒントも下に出ているよ 💡",
        )
        ExecCompileError(_, advice, _) -> #(
          Thinking,
          "コンパイルエラーをキャッチ！" <> advice.title,
        )
        ExecSystemError(m) -> #(Thinking, "システムエラー: " <> m)
      }
      #(
        Model(
          ..model,
          is_running_playground: False,
          playground_result: Some(outcome),
          lucy_mood: mood,
          lucy_speech: speech,
        ),
        tea.none(),
      )
    }

    // ------------------------------------------------------------------------
    // 5. チートシート＆コード解剖
    // ------------------------------------------------------------------------
    FilterCheatCategory(cat) -> #(
      Model(..model, cheat_category_filter: cat),
      tea.none(),
    )

    TrySnippetInPlayground(full_code) -> #(
      Model(
        ..model,
        active_tab: PlaygroundTab,
        playground_code: full_code,
        playground_result: None,
        lucy_mood: Excited,
        lucy_speech: "チートシートのコードをプレイグラウンドに展開したよ！▶ 実行してみよう 🧪",
      ),
      tea.none(),
    )
  }
}

fn remove_at(items: List(a), target_idx: Int) -> List(a) {
  items
  |> list.index_map(fn(item, idx) { #(idx, item) })
  |> list.filter_map(fn(pair) {
    let #(idx, item) = pair
    case idx == target_idx {
      True -> Error(Nil)
      False -> Ok(item)
    }
  })
}

// ============================================================================
// サーバーレスポンス JSON デコーダ (`/api/run`)
// ============================================================================

pub fn decode_exec_response(raw_json: String) -> ExecOutcome {
  let decoder = {
    use status <- decode.field("status", decode.string)
    case status {
      "ok" -> {
        use stdout <- decode.field("stdout", decode.string)
        use warnings <- decode.optional_field("warnings", "", decode.string)
        use duration_ms <- decode.field("duration_ms", decode.int)
        let #(clean_stdout, clean_warnings) =
          normalize_success_output(stdout, warnings)
        decode.success(ExecSuccess(
          stdout: clean_stdout,
          warnings: clean_warnings,
          duration_ms:,
        ))
      }
      "compile_error" -> {
        use stderr <- decode.field("stderr", decode.string)
        use duration_ms <- decode.field("duration_ms", decode.int)
        use advice_title <- decode.field("advice_title", decode.string)
        use advice_explanation <- decode.field(
          "advice_explanation",
          decode.string,
        )
        use advice_tip <- decode.field("advice_tip", decode.string)
        decode.success(ExecCompileError(
          stderr:,
          advice: LucyAdvice(
            title: advice_title,
            explanation: advice_explanation,
            tip_code: advice_tip,
          ),
          duration_ms:,
        ))
      }
      _ -> {
        use message <- decode.field("message", decode.string)
        decode.success(ExecSystemError(message:))
      }
    }
  }

  case json.parse(from: raw_json, using: decoder) {
    Ok(outcome) -> outcome
    Error(_) ->
      ExecSystemError("レスポンスの解析に失敗しました: " <> string.slice(raw_json, 0, 200))
  }
}

/// サーバー再起動前の旧レスポンス形式でも warning と標準出力をきれいに分離する互換ヘルパー
fn normalize_success_output(
  stdout: String,
  warnings: String,
) -> #(String, String) {
  case
    warnings != "" || !string.starts_with(string.trim_start(stdout), "warning:")
  {
    True -> #(stdout, warnings)
    False -> split_legacy_warnings(string.split(stdout, "\n\n"), [])
  }
}

fn split_legacy_warnings(
  blocks: List(String),
  acc_warnings: List(String),
) -> #(String, String) {
  case blocks {
    [] -> #("", string.join(list.reverse(acc_warnings), "\n\n"))
    [first, ..rest] -> {
      let trimmed = string.trim_start(first)
      case
        string.starts_with(trimmed, "warning:")
        || string.starts_with(trimmed, "Hint:")
      {
        True -> split_legacy_warnings(rest, [first, ..acc_warnings])
        False -> #(
          string.join([first, ..rest], "\n\n"),
          string.join(list.reverse(acc_warnings), "\n\n"),
        )
      }
    }
  }
}

// ============================================================================
// ブラウザ副作用 (Effects)
// ============================================================================

fn save_progress_effect(progress: Progress) -> Effect(Msg) {
  tea.from(fn(_dispatch) {
    ffi_save_storage(storage_key, types.encode_progress(progress))
  })
}

fn run_code_effect(code: String, to_msg: fn(String) -> Msg) -> Effect(Msg) {
  tea.from(fn(dispatch) {
    ffi_post_run_code(code, fn(resp_text) { dispatch(to_msg(resp_text)) })
  })
}

@external(javascript, "./browser_ffi.mjs", "loadStorage")
fn ffi_load_storage(key: String) -> String

@external(javascript, "./browser_ffi.mjs", "saveStorage")
fn ffi_save_storage(key: String, value: String) -> Nil

@external(javascript, "./browser_ffi.mjs", "postRunCode")
fn ffi_post_run_code(code: String, on_done: fn(String) -> Nil) -> Nil
