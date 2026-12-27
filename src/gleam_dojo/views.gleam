//// ルーシーの Gleam 道場 ⭐ — ビュー描画モジュール (TEA: view)
////
//// `Model` を受け取り、宣言的に `Element(Msg)`（仮想DOMツリー）を返す純粋関数群です。
//// 状態がどう見た目に対応するかが 100% 型安全に記述されています！

import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/string
import gleam_dojo/app_state.{
  type Model, type Msg, AddPipeBlock, AnswerQuiz, AskResetProgress,
  CancelResetProgress, ClearPipeBlocks, ConfirmResetProgress,
  FilterCheatCategory, GoToNextQuest, LoadPlaygroundRecipe, NextQuizQuestion,
  OpenPuzzleInPlayground, RemovePipeBlockAt, ResetQuestCode, RestartQuiz,
  RevealNextHint, RunPlaygroundCode, RunQuestCode, SelectPuzzle, SelectQuest,
  SwitchTab, ToggleBadgesModal, TogglePuzzleHint, ToggleSolution,
  TrySnippetInPlayground, UpdatePlaygroundCode, UpdateQuestCode,
}
import gleam_dojo/pipe_game.{StepOk, StepTypeError}
import gleam_dojo/quests.{
  type QuestCheckResult, QuestOutputMismatch, QuestPassed,
}
import gleam_dojo/quiz
import gleam_dojo/reference
import gleam_dojo/tea.{type Element}
import gleam_dojo/types.{
  type ExecOutcome, type LucyMood, type Quest, Cheering, DojoTab, Excited,
  ExecCompileError, ExecSuccess, ExecSystemError, Happy, PipeGameTab,
  PlaygroundTab, Proud, QuizTab, ReferenceTab, Thinking,
}

/// アプリ全体のルート View 関数
pub fn view(model: Model) -> Element(Msg) {
  tea.div([tea.class("app-shell")], [
    view_header(model),
    view_lucy_banner(model),
    tea.main_el([tea.class("main-content")], [
      case model.active_tab {
        DojoTab -> view_dojo_tab(model)
        PipeGameTab -> view_pipe_game_tab(model)
        QuizTab -> view_quiz_tab(model)
        PlaygroundTab -> view_playground_tab(model)
        ReferenceTab -> view_reference_tab(model)
      },
    ]),
    case model.show_badges_modal {
      True -> view_badges_modal(model)
      False -> tea.empty()
    },
  ])
}

// ============================================================================
// ヘッダー ＆ ナビゲーション ＆ XP ステータスバー
// ============================================================================

fn view_header(model: Model) -> Element(Msg) {
  let completed_q = list.length(model.progress.completed_quests)
  let total_q = list.length(quests.all_quests())
  let solved_p = list.length(model.progress.solved_puzzles)
  let total_p = list.length(pipe_game.all_puzzles())
  let unlocked_badges =
    list.count(types.all_badges(), fn(b) {
      types.is_badge_unlocked(model.progress, b.id)
    })
  let level = types.calculate_level(model.progress.xp)
  let pct = types.level_progress_percent(model.progress.xp)

  tea.header([tea.class("top-header")], [
    tea.div([tea.class("header-inner")], [
      // ブランドロゴ
      tea.div([tea.class("brand-block")], [
        tea.div([tea.class("brand-star")], [tea.text("⭐")]),
        tea.div([], [
          tea.h1([tea.class("brand-title")], [
            tea.text("ルーシーの Gleam 道場"),
          ]),
          tea.span([tea.class("brand-sub")], [
            tea.text("100% Built in Gleam v1.19 • 楽しく学ぶ型安全プログラミング"),
          ]),
        ]),
      ]),
      // ナビゲーションタブ
      tea.nav([tea.class("main-nav")], [
        nav_tab_btn(
          model.active_tab == DojoTab,
          SwitchTab(DojoTab),
          "🏯 道場クエスト",
          int.to_string(completed_q) <> "/" <> int.to_string(total_q),
        ),
        nav_tab_btn(
          model.active_tab == PipeGameTab,
          SwitchTab(PipeGameTab),
          "🧩 パイプ＆型パズル",
          int.to_string(solved_p) <> "/" <> int.to_string(total_p),
        ),
        nav_tab_btn(
          model.active_tab == QuizTab,
          SwitchTab(QuizTab),
          "⚡ 型推論ブリッツ",
          "Best " <> int.to_string(model.progress.quiz_best_score),
        ),
        nav_tab_btn(
          model.active_tab == PlaygroundTab,
          SwitchTab(PlaygroundTab),
          "🧪 プレイグラウンド",
          "自由実行",
        ),
        nav_tab_btn(
          model.active_tab == ReferenceTab,
          SwitchTab(ReferenceTab),
          "🔍 虎の巻＆解剖",
          "Cheat",
        ),
      ]),
      // プレイヤーステータス
      tea.div([tea.class("player-stats")], [
        tea.div([tea.class("xp-box")], [
          tea.div([tea.class("xp-top-row")], [
            tea.span([tea.class("rank-label")], [
              tea.text(types.rank_title(model.progress.xp)),
            ]),
            tea.span([tea.class("lv-number")], [
              tea.text(
                "Lv."
                <> int.to_string(level)
                <> " ("
                <> int.to_string(model.progress.xp)
                <> " XP)",
              ),
            ]),
          ]),
          tea.div([tea.class("xp-bar-track")], [
            tea.div(
              [
                tea.class("xp-bar-fill"),
                tea.style("width: " <> int.to_string(pct) <> "%"),
              ],
              [],
            ),
          ]),
        ]),
        tea.button(
          [
            tea.class("badges-trigger-btn"),
            tea.on_click(ToggleBadgesModal(True)),
            tea.title("獲得した実績バッジを見る"),
          ],
          [
            tea.text(
              "🏅 "
              <> int.to_string(unlocked_badges)
              <> "/"
              <> int.to_string(list.length(types.all_badges())),
            ),
          ],
        ),
      ]),
    ]),
  ])
}

fn nav_tab_btn(
  is_active: Bool,
  msg: Msg,
  label: String,
  pill: String,
) -> Element(Msg) {
  tea.button(
    [
      tea.classes([#("nav-tab", True), #("active", is_active)]),
      tea.on_click(msg),
    ],
    [
      tea.span([], [tea.text(label)]),
      tea.span([tea.class("nav-pill")], [tea.text(pill)]),
    ],
  )
}

// ============================================================================
// マスコット「ルーシー ⭐」のコンパニオンバー
// ============================================================================

fn view_lucy_banner(model: Model) -> Element(Msg) {
  let #(face, mood_class, mood_tag) = lucy_mood_visual(model.lucy_mood)

  tea.section([tea.class("lucy-banner " <> mood_class)], [
    tea.div([tea.class("lucy-avatar")], [
      tea.div([tea.class("lucy-star-shape")], [
        tea.span([tea.class("lucy-face")], [tea.text(face)]),
      ]),
    ]),
    tea.div([tea.class("lucy-bubble")], [
      tea.div([tea.class("lucy-name-row")], [
        tea.span([tea.class("lucy-name")], [tea.text("Lucy (ルーシー)")]),
        tea.span([tea.class("lucy-mood-tag")], [tea.text(mood_tag)]),
        case model.progress.streak > 0 {
          True ->
            tea.span([tea.class("streak-pill")], [
              tea.text(
                "🔥 クリア累計 " <> int.to_string(model.progress.streak) <> " 回！",
              ),
            ])
          False -> tea.empty()
        },
      ]),
      tea.p([tea.class("lucy-text")], [tea.text(model.lucy_speech)]),
    ]),
  ])
}

fn lucy_mood_visual(mood: LucyMood) -> #(String, String, String) {
  case mood {
    Happy -> #("◕‿◕", "mood-happy", "ガイド中")
    Excited -> #("★‿★", "mood-excited", "ワクワク！")
    Thinking -> #("◔_◔", "mood-thinking", "解析＆ヒント")
    Cheering -> #("≧▽≦", "mood-cheering", "大喝采！")
    Proud -> #("˘◡˘", "mood-proud", "免許皆伝モード")
  }
}

// ============================================================================
// Tab 1: 🏯 インタラクティブ道場クエスト
// ============================================================================

fn view_dojo_tab(model: Model) -> Element(Msg) {
  let quest = quests.find_quest(model.current_quest_id)
  let code = app_state.current_quest_code(model)
  let is_done = list.contains(model.progress.completed_quests, quest.id)
  let has_bonus = list.contains(model.progress.bonus_quests, quest.id)

  tea.div([tea.class("dojo-grid")], [
    // 左サイドバー：クエスト一覧
    tea.aside([tea.class("quest-sidebar")], [
      tea.div([tea.class("sidebar-header")], [
        tea.h3([], [tea.text("📜 カリキュラム一覧")]),
        tea.span([tea.class("sidebar-sub")], [
          tea.text("好きな章からでも挑戦OK！"),
        ]),
      ]),
      tea.div(
        [tea.class("quest-list")],
        view_grouped_quest_items(model, quests.all_quests(), 0),
      ),
    ]),
    // 中央：レッスン解説＆ミッション
    tea.section([tea.class("lesson-panel")], [
      tea.div([tea.class("quest-header-card")], [
        tea.div([tea.class("quest-meta-row")], [
          tea.span([tea.class("chapter-tag")], [tea.text(quest.chapter_title)]),
          tea.span(
            [
              tea.class(
                "diff-badge " <> types.difficulty_class(quest.difficulty),
              ),
            ],
            [tea.text(types.difficulty_label(quest.difficulty))],
          ),
          tea.span([tea.class("xp-tag")], [
            tea.text("+" <> int.to_string(quest.xp_reward) <> " XP"),
          ]),
          case is_done {
            True ->
              tea.span([tea.class("cleared-pill")], [
                tea.text(case has_bonus {
                  True -> "✅ クリア済 🌟ボーナス達成"
                  False -> "✅ クリア済"
                }),
              ])
            False -> tea.empty()
          },
        ]),
        tea.h2([tea.class("quest-title")], [tea.text(quest.title)]),
        tea.p([tea.class("quest-subtitle")], [tea.text(quest.subtitle)]),
        tea.div(
          [tea.class("concept-tags")],
          list.map(quest.concept_tags, fn(tag) {
            tea.span([tea.class("concept-chip")], [tea.text(tag)])
          }),
        ),
      ]),
      // ポイント解説カード
      tea.div([tea.class("lesson-card")], [
        tea.h3([tea.class("card-heading")], [tea.text("📘 今日のポイント")]),
        tea.ul(
          [tea.class("lesson-list")],
          list.map(quest.lesson_points, fn(pt) { tea.li([], [tea.text(pt)]) }),
        ),
        tea.div([tea.class("lang-compare-note")], [
          tea.span([tea.class("note-icon")], [tea.text("💡")]),
          tea.span([], [tea.text(quest.other_lang_note)]),
        ]),
      ]),
      // ミッションカード
      tea.div([tea.class("mission-card")], [
        tea.h3([tea.class("card-heading")], [tea.text("🎯 クエストミッション")]),
        tea.p([tea.class("mission-body")], [tea.text(quest.mission)]),
        tea.div([tea.class("expected-box")], [
          tea.span([tea.class("expected-label")], [tea.text("期待される出力:")]),
          tea.div(
            [tea.class("expected-lines")],
            list.map(quest.expected_outputs, fn(line) {
              tea.code([tea.class("expected-code")], [tea.text(line)])
            }),
          ),
        ]),
        case quest.bonus_challenge {
          Some(#(kw, desc)) ->
            tea.div([tea.class("bonus-box")], [
              tea.span([tea.class("bonus-star")], [tea.text("🌟 ボーナス課題:")]),
              tea.span([], [
                tea.text("コード内で `" <> kw <> "` を使ってクリアしよう！ → " <> desc),
              ]),
            ])
          None -> tea.empty()
        },
      ]),
      // 段階的ヒント＆模範解答表示
      view_hints_and_solution(model, quest),
    ]),
    // 右パネル：本物の Gleam コードエディタ ＆ 実行コンソール
    tea.section([tea.class("editor-panel")], [
      tea.div([tea.class("editor-card")], [
        tea.div([tea.class("editor-toolbar")], [
          tea.div([tea.class("file-tab")], [
            tea.span([tea.class("gleam-dot")], []),
            tea.text("src/playground.gleam"),
          ]),
          tea.div([tea.class("toolbar-actions")], [
            tea.button([tea.class("btn-ghost"), tea.on_click(RevealNextHint)], [
              tea.text(
                "💡 ヒント ("
                <> int.to_string(model.hint_count_shown)
                <> "/"
                <> int.to_string(list.length(quest.hints))
                <> ")",
              ),
            ]),
            tea.button([tea.class("btn-ghost"), tea.on_click(ToggleSolution)], [
              tea.text(case model.show_solution {
                True -> "🙈 解答を隠す"
                False -> "📖 模範解答"
              }),
            ]),
            tea.button([tea.class("btn-ghost"), tea.on_click(ResetQuestCode)], [
              tea.text("↺ リセット"),
            ]),
          ]),
        ]),
        tea.div([tea.class("editor-body")], [
          view_line_numbers(code),
          tea.textarea(
            [
              tea.class("code-editor"),
              tea.code_editor_mode(),
              tea.spellcheck(False),
              tea.on_input(UpdateQuestCode),
              tea.on_ctrl_enter(RunQuestCode),
            ],
            code,
          ),
        ]),
        tea.div([tea.class("editor-footer")], [
          tea.span([tea.class("shortcut-hint")], [
            tea.text("⌨️ Tab で2スペース • Ctrl + Enter で即コンパイル＆実行"),
          ]),
          tea.button(
            [
              tea.class("btn-primary-gleam"),
              tea.disabled(model.is_running_quest),
              tea.on_click(RunQuestCode),
            ],
            [
              tea.text(case model.is_running_quest {
                True -> "⏳ Gleam コンパイル中..."
                False -> "▶ 実行 ＆ 採点する"
              }),
            ],
          ),
        ]),
      ]),
      view_quest_console(
        model.quest_exec_result,
        model.quest_verdict,
        model.just_earned_xp,
      ),
    ]),
  ])
}

fn view_grouped_quest_items(
  model: Model,
  remaining: List(Quest),
  last_chapter: Int,
) -> List(Element(Msg)) {
  case remaining {
    [] -> []
    [q, ..rest] -> {
      let is_active = q.id == model.current_quest_id
      let is_done = list.contains(model.progress.completed_quests, q.id)
      let is_bonus = list.contains(model.progress.bonus_quests, q.id)

      let item =
        tea.button(
          [
            tea.classes([
              #("quest-item", True),
              #("active", is_active),
              #("done", is_done),
            ]),
            tea.on_click(SelectQuest(q.id)),
          ],
          [
            tea.span([tea.class("quest-status-icon")], [
              tea.text(case is_done, is_bonus {
                True, True -> "🌟"
                True, False -> "✅"
                False, _ -> "○"
              }),
            ]),
            tea.div([tea.class("quest-item-info")], [
              tea.span([tea.class("quest-item-title")], [tea.text(q.title)]),
              tea.span([tea.class("quest-item-sub")], [tea.text(q.subtitle)]),
            ]),
          ],
        )

      case q.chapter != last_chapter {
        True -> [
          tea.div([tea.class("chapter-divider")], [tea.text(q.chapter_title)]),
          item,
          ..view_grouped_quest_items(model, rest, q.chapter)
        ]
        False -> [item, ..view_grouped_quest_items(model, rest, last_chapter)]
      }
    }
  }
}

fn view_hints_and_solution(model: Model, quest: Quest) -> Element(Msg) {
  let shown_hints = list.take(quest.hints, model.hint_count_shown)

  tea.div([tea.class("assist-stack")], [
    case shown_hints {
      [] -> tea.empty()
      _ ->
        tea.div([tea.class("hints-card")], [
          tea.h4([], [tea.text("💡 ルーシーのヒント")]),
          ..list.index_map(shown_hints, fn(h, idx) {
            tea.p([tea.class("hint-item")], [
              tea.text("ヒント " <> int.to_string(idx + 1) <> ": " <> h),
            ])
          })
        ])
    },
    case model.show_solution {
      False -> tea.empty()
      True ->
        tea.div([tea.class("solution-card")], [
          tea.div([tea.class("solution-header")], [
            tea.h4([], [tea.text("📖 模範解答コード")]),
            tea.button(
              [
                tea.class("btn-tiny"),
                tea.on_click(UpdateQuestCode(quest.solution_code)),
              ],
              [tea.text("エディタにコピーする")],
            ),
          ]),
          tea.pre([tea.class("code-preview")], [
            tea.code([], [tea.text(quest.solution_code)]),
          ]),
        ])
    },
  ])
}

fn view_line_numbers(code: String) -> Element(Msg) {
  let nums =
    code
    |> string.split("\n")
    |> list.index_map(fn(_, idx) { int.to_string(idx + 1) })
    |> string.join("\n")
  tea.pre([tea.class("line-numbers")], [tea.text(nums)])
}

fn view_quest_console(
  exec_opt: Option(ExecOutcome),
  verdict_opt: Option(QuestCheckResult),
  just_earned_xp: Int,
) -> Element(Msg) {
  tea.div([tea.class("console-card")], [
    tea.div([tea.class("console-header")], [
      tea.span([tea.class("console-title")], [
        tea.text("🖥️ Gleam コンパイラ ＆ 実行コンソール"),
      ]),
      case exec_opt {
        Some(ExecSuccess(_, _, ms)) | Some(ExecCompileError(_, _, ms)) ->
          tea.span([tea.class("duration-pill")], [
            tea.text("⚡ " <> int.to_string(ms) <> " ms"),
          ])
        _ -> tea.empty()
      },
    ]),
    case exec_opt {
      None ->
        tea.div([tea.class("console-placeholder")], [
          tea.text(
            "上の「▶ 実行 ＆ 採点する」（または Ctrl+Enter）を押すと、実際に gleam run が走って結果がここに表示されます！",
          ),
        ])

      Some(ExecSuccess(stdout, warnings, _)) ->
        tea.div([tea.class("console-body")], [
          tea.pre([tea.class("stdout-box")], [
            tea.text(case string.trim(stdout) {
              "" -> "(出力なし — io.println や echo で出力してみよう！)"
              s -> s
            }),
          ]),
          view_compiler_warnings(warnings),
          case verdict_opt {
            Some(QuestPassed(got_bonus, bonus_label)) ->
              tea.div([tea.class("verdict-pass")], [
                tea.div([tea.class("verdict-pass-main")], [
                  tea.span([tea.class("verdict-icon")], [tea.text("🎉")]),
                  tea.div([], [
                    tea.h4([], [
                      tea.text(
                        "クエストクリア！"
                        <> case just_earned_xp > 0 {
                          True ->
                            " (+" <> int.to_string(just_earned_xp) <> " XP)"
                          False -> ""
                        },
                      ),
                    ]),
                    case got_bonus && bonus_label != "" {
                      True ->
                        tea.p([tea.class("bonus-achieved")], [
                          tea.text("🌟 ボーナス達成: " <> bonus_label),
                        ])
                      False -> tea.empty()
                    },
                  ]),
                ]),
                tea.button(
                  [tea.class("btn-next-quest"), tea.on_click(GoToNextQuest)],
                  [tea.text("次のクエストへ進む →")],
                ),
              ])

            Some(QuestOutputMismatch(missing)) ->
              tea.div([tea.class("verdict-almost")], [
                tea.h4([], [
                  tea.text("✨ コンパイル成功！あと一歩でミッション達成だよ！"),
                ]),
                tea.p([], [
                  tea.text("以下の出力が含まれるようにコードを調整してみよう："),
                ]),
                tea.div(
                  [tea.class("missing-list")],
                  list.map(missing, fn(m) {
                    tea.code([tea.class("expected-code")], [tea.text(m)])
                  }),
                ),
              ])

            None -> tea.empty()
          },
        ])

      Some(ExecCompileError(stderr, advice, _)) ->
        view_compile_error_box(stderr, advice)

      Some(ExecSystemError(msg)) ->
        tea.div([tea.class("verdict-error")], [tea.text("⚠️ " <> msg)])
    },
  ])
}

fn view_compiler_warnings(warnings: String) -> Element(Msg) {
  case string.trim(warnings) {
    "" -> tea.empty()
    w ->
      tea.div([tea.class("compiler-warning-box")], [
        tea.div([tea.class("compiler-warning-title")], [
          tea.text("💡 コンパイラからの改善ヒント（警告 — プログラムの実行自体は成功しています！）"),
        ]),
        tea.pre([tea.class("warning-pre")], [tea.text(w)]),
      ])
  }
}

fn view_compile_error_box(
  stderr: String,
  advice: types.LucyAdvice,
) -> Element(Msg) {
  tea.div([tea.class("compile-error-stack")], [
    tea.div([tea.class("lucy-advice-card")], [
      tea.div([tea.class("advice-title")], [
        tea.text("⭐ ルーシーのエラー解説: " <> advice.title),
      ]),
      tea.p([tea.class("advice-body")], [tea.text(advice.explanation)]),
      tea.pre([tea.class("advice-tip-code")], [
        tea.code([], [tea.text(advice.tip_code)]),
      ]),
    ]),
    tea.div([tea.class("raw-compiler-box")], [
      tea.div([tea.class("raw-compiler-label")], [
        tea.text("📋 本物の Gleam コンパイラ出力 (英語原文に慣れるチャンス！):"),
      ]),
      tea.pre([tea.class("stderr-pre")], [tea.text(stderr)]),
    ]),
  ])
}

// ============================================================================
// Tab 2: 🧩 パイプ＆型フロー・パズル
// ============================================================================

fn view_pipe_game_tab(model: Model) -> Element(Msg) {
  let puzzles = pipe_game.all_puzzles()
  let puzzle = pipe_game.find_puzzle(model.current_puzzle_id)
  let eval = pipe_game.evaluate_pipeline(puzzle, model.puzzle_selected_blocks)
  let init_type =
    pipe_game.type_to_string(pipe_game.value_type(puzzle.initial_value))
  let target_type =
    pipe_game.type_to_string(pipe_game.value_type(puzzle.target_value))

  tea.div([tea.class("puzzle-container")], [
    // ステージ選択バー
    tea.div(
      [tea.class("stage-selector")],
      list.map(puzzles, fn(pz) {
        let solved = list.contains(model.progress.solved_puzzles, pz.id)
        let active = pz.id == puzzle.id
        tea.button(
          [
            tea.classes([
              #("stage-pill", True),
              #("active", active),
              #("solved", solved),
            ]),
            tea.on_click(SelectPuzzle(pz.id)),
          ],
          [
            tea.text(
              case solved {
                True -> "✅ "
                False -> "🧩 "
              }
              <> pz.title,
            ),
          ],
        )
      }),
    ),
    // パズル説明ヘッダー
    tea.div([tea.class("puzzle-hero-card")], [
      tea.div([tea.class("puzzle-hero-top")], [
        tea.div([], [
          tea.h2([], [tea.text(puzzle.title)]),
          tea.p([tea.class("puzzle-story")], [tea.text(puzzle.story)]),
        ]),
        tea.div([tea.class("puzzle-actions")], [
          tea.span([tea.class("xp-tag")], [
            tea.text("+" <> int.to_string(puzzle.xp_reward) <> " XP"),
          ]),
          tea.button([tea.class("btn-ghost"), tea.on_click(TogglePuzzleHint)], [
            tea.text("💡 ヒント"),
          ]),
          tea.button([tea.class("btn-ghost"), tea.on_click(ClearPipeBlocks)], [
            tea.text("↺ クリア"),
          ]),
        ]),
      ]),
      case model.show_puzzle_hint {
        True ->
          tea.div([tea.class("hints-card")], [
            tea.text("💡 " <> puzzle.hint),
          ])
        False -> tea.empty()
      },
      tea.div([tea.class("io-endpoints")], [
        tea.div([tea.class("endpoint-box start")], [
          tea.span([tea.class("endpoint-label")], [tea.text("📥 入力値 (Input)")]),
          tea.code([tea.class("endpoint-val")], [
            tea.text(pipe_game.value_to_string(puzzle.initial_value)),
          ]),
          tea.span([tea.class("type-badge")], [tea.text(init_type)]),
        ]),
        tea.div([tea.class("endpoint-arrow")], [
          tea.text("|> ... |>"),
        ]),
        tea.div([tea.class("endpoint-box goal")], [
          tea.span([tea.class("endpoint-label")], [tea.text("🎯 目標出力 (Goal)")]),
          tea.code([tea.class("endpoint-val")], [
            tea.text(pipe_game.value_to_string(puzzle.target_value)),
          ]),
          tea.span([tea.class("type-badge")], [tea.text(target_type)]),
        ]),
      ]),
    ]),
    // メイン2カラム：ブロックパレット ＆ ライブ型フローパイプライン
    tea.div([tea.class("puzzle-workspace")], [
      // 左：クリックして追加できるブロックパレット
      tea.div([tea.class("palette-card")], [
        tea.h3([tea.class("card-heading")], [
          tea.text("🧰 関数ブロック（クリックしてパイプラインに追加）"),
        ]),
        tea.div(
          [tea.class("block-palette")],
          list.map(puzzle.available_blocks, fn(b) {
            tea.button(
              [tea.class("pipe-block-btn"), tea.on_click(AddPipeBlock(b.id))],
              [
                tea.div([tea.class("block-top")], [
                  tea.code([tea.class("block-code")], [
                    tea.text("|> " <> b.code_label),
                  ]),
                  tea.span([tea.class("type-flow-pill")], [
                    tea.text(
                      pipe_game.type_to_string(b.in_type)
                      <> " → "
                      <> pipe_game.type_to_string(b.out_type),
                    ),
                  ]),
                ]),
                tea.span([tea.class("block-desc")], [tea.text(b.description)]),
              ],
            )
          }),
        ),
      ]),
      // 右：組み立て中のパイプラインと型の流れ
      tea.div([tea.class("pipeline-live-card")], [
        tea.h3([tea.class("card-heading")], [
          tea.text("⚡ リアルタイム型フロー・ビジュアライザ"),
        ]),
        tea.div([tea.class("flow-chain")], [
          tea.div([tea.class("flow-step initial")], [
            tea.span([tea.class("step-tag")], [tea.text("初期値")]),
            tea.code([], [
              tea.text(pipe_game.value_to_string(puzzle.initial_value)),
            ]),
            tea.span([tea.class("type-badge")], [tea.text(init_type)]),
          ]),
          ..list.index_map(eval.traces, fn(trace, idx) {
            case trace {
              StepOk(block, val) ->
                tea.div([tea.class("flow-step ok")], [
                  tea.div([tea.class("flow-step-header")], [
                    tea.code([tea.class("flow-code")], [
                      tea.text("|> " <> block.code_label),
                    ]),
                    tea.button(
                      [
                        tea.class("remove-step-btn"),
                        tea.on_click(RemovePipeBlockAt(idx)),
                        tea.title("このブロックを外す"),
                      ],
                      [tea.text("✕")],
                    ),
                  ]),
                  tea.div([tea.class("flow-step-val")], [
                    tea.span([tea.class("arrow-down")], [tea.text("↳ 値:")]),
                    tea.code([], [tea.text(pipe_game.value_to_string(val))]),
                    tea.span([tea.class("type-badge")], [
                      tea.text(
                        pipe_game.type_to_string(pipe_game.value_type(val)),
                      ),
                    ]),
                  ]),
                ])

              StepTypeError(block, expected, actual) ->
                tea.div([tea.class("flow-step type-err")], [
                  tea.div([tea.class("flow-step-header")], [
                    tea.code([tea.class("flow-code")], [
                      tea.text("|> " <> block.code_label),
                    ]),
                    tea.button(
                      [
                        tea.class("remove-step-btn"),
                        tea.on_click(RemovePipeBlockAt(idx)),
                      ],
                      [tea.text("✕")],
                    ),
                  ]),
                  tea.p([tea.class("type-err-msg")], [
                    tea.text(
                      "💥 型エラー！期待された入力型は "
                      <> pipe_game.type_to_string(expected)
                      <> " ですが、直前の値は "
                      <> pipe_game.type_to_string(actual)
                      <> " です！",
                    ),
                  ]),
                ])
            }
          })
        ]),
        case eval.is_solved {
          True ->
            tea.div([tea.class("puzzle-clear-banner")], [
              tea.h4([], [tea.text("🎉 ステージクリア！目標の値と型にピタリ一致！")]),
              tea.button(
                [
                  tea.class("btn-primary-gleam"),
                  tea.on_click(OpenPuzzleInPlayground(eval.generated_gleam_code)),
                ],
                [tea.text("🧪 生成された Gleam コードをプレイグラウンドで実機実行する →")],
              ),
            ])
          False -> tea.empty()
        },
        tea.div([tea.class("generated-code-section")], [
          tea.span([tea.class("expected-label")], [
            tea.text("自動生成された本物の Gleam コード:"),
          ]),
          tea.pre([tea.class("code-preview")], [
            tea.code([], [tea.text(eval.generated_gleam_code)]),
          ]),
        ]),
      ]),
    ]),
  ])
}

// ============================================================================
// Tab 3: ⚡ 型推論＆構文クイズ・ブリッツ
// ============================================================================

fn view_quiz_tab(model: Model) -> Element(Msg) {
  let all_qs = quiz.all_questions()
  let total = list.length(all_qs)

  case model.quiz_finished {
    True ->
      tea.div([tea.class("quiz-finish-card")], [
        tea.div([tea.class("finish-icon")], [tea.text("🏆")]),
        tea.h2([], [tea.text("型推論ブリッツ 完走おめでとう！")]),
        tea.p([tea.class("finish-score")], [
          tea.text(
            "スコア: "
            <> int.to_string(model.quiz_score)
            <> " / "
            <> int.to_string(total)
            <> " 問正解！（自己ベスト: "
            <> int.to_string(model.progress.quiz_best_score)
            <> "）",
          ),
        ]),
        tea.button([tea.class("btn-primary-gleam"), tea.on_click(RestartQuiz)], [
          tea.text("🔥 もう一度チャレンジする"),
        ]),
      ])

    False ->
      case quiz.get_question(model.quiz_index) {
        Error(_) -> tea.empty()
        Ok(q) ->
          tea.div([tea.class("quiz-wrapper")], [
            tea.div([tea.class("quiz-top-bar")], [
              tea.span([tea.class("chapter-tag")], [
                tea.text(
                  "Question "
                  <> int.to_string(model.quiz_index + 1)
                  <> " / "
                  <> int.to_string(total)
                  <> " • "
                  <> q.category,
                ),
              ]),
              tea.div([tea.class("quiz-stats")], [
                tea.span([tea.class("xp-tag")], [
                  tea.text("正解数: " <> int.to_string(model.quiz_score)),
                ]),
                tea.span([tea.class("streak-pill")], [
                  tea.text("🔥 コンボ: " <> int.to_string(model.quiz_combo)),
                ]),
              ]),
            ]),
            tea.div([tea.class("quiz-card")], [
              tea.h2([tea.class("quiz-question")], [tea.text(q.question)]),
              tea.pre([tea.class("code-preview quiz-code")], [
                tea.code([], [tea.text(q.code_snippet)]),
              ]),
              tea.div(
                [tea.class("quiz-choices")],
                list.index_map(q.choices, fn(choice_text, idx) {
                  let state_class = case model.quiz_selected_choice {
                    None -> ""
                    Some(picked) ->
                      case idx == q.correct_index, idx == picked {
                        True, _ -> "correct"
                        False, True -> "wrong"
                        False, False -> "dimmed"
                      }
                  }
                  tea.button(
                    [
                      tea.class("quiz-choice-btn " <> state_class),
                      tea.on_click(AnswerQuiz(idx)),
                    ],
                    [
                      tea.span([tea.class("choice-letter")], [
                        tea.text(choice_label(idx)),
                      ]),
                      tea.code([], [tea.text(choice_text)]),
                    ],
                  )
                }),
              ),
              case model.quiz_selected_choice {
                None -> tea.empty()
                Some(picked) ->
                  tea.div([tea.class("quiz-explanation-box")], [
                    tea.h4([], [
                      tea.text(case picked == q.correct_index {
                        True -> "⭕ 正解！！"
                        False -> "💡 解説ポイント"
                      }),
                    ]),
                    tea.p([], [tea.text(q.explanation)]),
                    tea.button(
                      [
                        tea.class("btn-primary-gleam"),
                        tea.on_click(NextQuizQuestion),
                      ],
                      [
                        tea.text(case model.quiz_index + 1 >= total {
                          True -> "結果発表を見る 🏆"
                          False -> "次の問題へ →"
                        }),
                      ],
                    ),
                  ])
              },
            ]),
          ])
      }
  }
}

fn choice_label(idx: Int) -> String {
  case idx {
    0 -> "A"
    1 -> "B"
    2 -> "C"
    _ -> "D"
  }
}

// ============================================================================
// Tab 4: 🧪 自由実験プレイグラウンド
// ============================================================================

fn view_playground_tab(model: Model) -> Element(Msg) {
  tea.div([tea.class("playground-layout")], [
    tea.div([tea.class("recipe-bar")], [
      tea.span([tea.class("recipe-bar-label")], [
        tea.text("📚 サンプルレシピを読み込む:"),
      ]),
      ..list.map(quests.playground_recipes(), fn(r) {
        tea.button(
          [
            tea.class("recipe-chip"),
            tea.on_click(LoadPlaygroundRecipe(r.id)),
          ],
          [
            tea.span([tea.class("recipe-badge")], [tea.text(r.badge)]),
            tea.text(r.title),
          ],
        )
      })
    ]),
    tea.div([tea.class("playground-split")], [
      tea.div([tea.class("editor-card")], [
        tea.div([tea.class("editor-toolbar")], [
          tea.div([tea.class("file-tab")], [
            tea.span([tea.class("gleam-dot")], []),
            tea.text("playground_runner.gleam (gleam_stdlib 利用可能！)"),
          ]),
          tea.button(
            [
              tea.class("btn-primary-gleam"),
              tea.disabled(model.is_running_playground),
              tea.on_click(RunPlaygroundCode),
            ],
            [
              tea.text(case model.is_running_playground {
                True -> "⏳ Gleam 実行中..."
                False -> "▶ 本物の Gleam で実行 (Ctrl+Enter)"
              }),
            ],
          ),
        ]),
        tea.div([tea.class("editor-body tall")], [
          view_line_numbers(model.playground_code),
          tea.textarea(
            [
              tea.class("code-editor"),
              tea.code_editor_mode(),
              tea.spellcheck(False),
              tea.on_input(UpdatePlaygroundCode),
              tea.on_ctrl_enter(RunPlaygroundCode),
            ],
            model.playground_code,
          ),
        ]),
      ]),
      tea.div([tea.class("console-card")], [
        tea.div([tea.class("console-header")], [
          tea.span([tea.class("console-title")], [
            tea.text("🖥️ 実行出力 & ルーシーのコンパイラ診断"),
          ]),
          case model.playground_result {
            Some(ExecSuccess(_, _, ms)) | Some(ExecCompileError(_, _, ms)) ->
              tea.span([tea.class("duration-pill")], [
                tea.text("⚡ " <> int.to_string(ms) <> " ms"),
              ])
            _ -> tea.empty()
          },
        ]),
        case model.playground_result {
          None ->
            tea.div([tea.class("console-placeholder")], [
              tea.text(
                "自由に Gleam コードを書いて「▶ 本物の Gleam で実行」を押してみよう！\nio.println や echo の出力、そして型エラー時の日本語解説がここに表示されます ⭐",
              ),
            ])
          Some(ExecSuccess(stdout, warnings, _)) ->
            tea.div([tea.class("console-body")], [
              tea.pre([tea.class("stdout-box tall-out")], [
                tea.text(case string.trim(stdout) {
                  "" -> "(正常終了・標準出力なし)"
                  s -> s
                }),
              ]),
              view_compiler_warnings(warnings),
            ])
          Some(ExecCompileError(stderr, advice, _)) ->
            view_compile_error_box(stderr, advice)
          Some(ExecSystemError(msg)) ->
            tea.div([tea.class("verdict-error")], [tea.text("⚠️ " <> msg)])
        },
      ]),
    ]),
  ])
}

// ============================================================================
// Tab 5: 🔍 Gleam 虎の巻（チートシート）＆ このアプリのコード解剖
// ============================================================================

fn view_reference_tab(model: Model) -> Element(Msg) {
  let categories = ["すべて", "基本と型", "関数とパイプ", "型とパターンマッチ", "エラー処理と use"]
  let cards =
    list.filter(reference.all_cheat_cards(), fn(c) {
      model.cheat_category_filter == "すべて"
      || c.category == model.cheat_category_filter
    })

  tea.div([tea.class("reference-container")], [
    // セクション1: チートシート
    tea.section([tea.class("ref-section")], [
      tea.div([tea.class("ref-header")], [
        tea.div([], [
          tea.h2([], [tea.text("📘 Gleam 虎の巻（クイック・チートシート）")]),
          tea.p([tea.class("quest-subtitle")], [
            tea.text("よく使う構文をパッと確認して、ワンクリックでプレイグラウンドに送って実験できます！"),
          ]),
        ]),
        tea.div(
          [tea.class("category-pills")],
          list.map(categories, fn(cat) {
            tea.button(
              [
                tea.classes([
                  #("stage-pill", True),
                  #("active", model.cheat_category_filter == cat),
                ]),
                tea.on_click(FilterCheatCategory(cat)),
              ],
              [tea.text(cat)],
            )
          }),
        ),
      ]),
      tea.div(
        [tea.class("cheat-grid")],
        list.map(cards, fn(card) {
          tea.div([tea.class("cheat-card")], [
            tea.div([tea.class("cheat-card-top")], [
              tea.span([tea.class("chapter-tag")], [tea.text(card.category)]),
              tea.button(
                [
                  tea.class("btn-tiny"),
                  tea.on_click(TrySnippetInPlayground(card.playground_code)),
                ],
                [tea.text("🧪 プレイグラウンドで試す")],
              ),
            ]),
            tea.h3([], [tea.text(card.title)]),
            tea.p([tea.class("cheat-summary")], [tea.text(card.summary)]),
            tea.pre([tea.class("code-preview")], [
              tea.code([], [tea.text(card.code)]),
            ]),
          ])
        }),
      ),
    ]),
    // セクション2: このアプリのソースコード解剖 (App X-Ray)
    tea.section([tea.class("ref-section xray-section")], [
      tea.h2([], [
        tea.text("🔬 このアプリ自身の Gleam ソースコード解剖 (App X-Ray)"),
      ]),
      tea.p([tea.class("quest-subtitle")], [
        tea.text(
          "『ルーシーの Gleam 道場』はフロントエンドもバックエンドも Gleam で書かれています！実際のワークスペース内のファイルを覗いて改造してみよう！",
        ),
      ]),
      tea.div(
        [tea.class("xray-list")],
        list.map(reference.all_xray_modules(), fn(xm) {
          tea.div([tea.class("xray-card")], [
            tea.div([tea.class("xray-top")], [
              tea.h3([], [tea.text(xm.title)]),
              tea.code([tea.class("xray-path")], [tea.text(xm.file_path)]),
            ]),
            tea.p([tea.class("xray-role")], [tea.text(xm.role)]),
            tea.div(
              [tea.class("concept-tags")],
              list.map(xm.gleam_features, fn(f) {
                tea.span([tea.class("concept-chip")], [tea.text("✨ " <> f)])
              }),
            ),
            tea.pre([tea.class("code-preview")], [
              tea.code([], [tea.text(xm.highlight_code)]),
            ]),
            tea.div([tea.class("lang-compare-note")], [
              tea.span([tea.class("note-icon")], [tea.text("🛠️ 改造アイデア:")]),
              tea.span([], [tea.text(xm.try_modifying_idea)]),
            ]),
          ])
        }),
      ),
    ]),
  ])
}

// ============================================================================
// 🏅 実績バッジ一覧モーダル
// ============================================================================

fn view_badges_modal(model: Model) -> Element(Msg) {
  tea.div([tea.class("modal-backdrop")], [
    tea.div([tea.class("modal-card")], [
      tea.div([tea.class("modal-header")], [
        tea.div([], [
          tea.h2([], [tea.text("🏅 ルーシーの実績バッジコレクション")]),
          tea.p([tea.class("quest-subtitle")], [
            tea.text(
              "現在の称号: "
              <> types.rank_title(model.progress.xp)
              <> " • 合計 "
              <> int.to_string(model.progress.xp)
              <> " XP",
            ),
          ]),
        ]),
        tea.button(
          [tea.class("btn-ghost"), tea.on_click(ToggleBadgesModal(False))],
          [tea.text("✕ 閉じる")],
        ),
      ]),
      tea.div(
        [tea.class("badges-grid")],
        list.map(types.all_badges(), fn(badge) {
          let unlocked = types.is_badge_unlocked(model.progress, badge.id)
          tea.div(
            [
              tea.classes([
                #("badge-card", True),
                #("unlocked", unlocked),
                #("locked", !unlocked),
              ]),
            ],
            [
              tea.div([tea.class("badge-big-icon")], [
                tea.text(case unlocked {
                  True -> badge.icon
                  False -> "🔒"
                }),
              ]),
              tea.div([], [
                tea.h4([], [tea.text(badge.name)]),
                tea.p([], [tea.text(badge.description)]),
              ]),
            ],
          )
        }),
      ),
      tea.div([tea.class("modal-footer")], [
        case model.confirm_reset {
          False ->
            tea.button(
              [tea.class("btn-danger-ghost"), tea.on_click(AskResetProgress)],
              [tea.text("🗑️ 学習進捗をリセットする")],
            )
          True ->
            tea.div([tea.class("reset-confirm-row")], [
              tea.span([], [tea.text("本当に進捗をリセットしますか？")]),
              tea.button(
                [tea.class("btn-danger"), tea.on_click(ConfirmResetProgress)],
                [tea.text("はい、リセットする")],
              ),
              tea.button(
                [tea.class("btn-ghost"), tea.on_click(CancelResetProgress)],
                [tea.text("キャンセル")],
              ),
            ])
        },
      ]),
    ]),
  ])
}
