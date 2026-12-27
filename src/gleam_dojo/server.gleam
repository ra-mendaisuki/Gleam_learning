//// ルーシーの Gleam 道場 ⭐ — フルスタック Gleam バックエンドサーバー
////
//// `gleam run -m gleam_dojo/server` で起動する開発＆コード実行サーバーです！
//// - 静的ファイル配信（`public/` およびコンパイル済み `build/dev/javascript/`）
//// - `POST /api/run`：ユーザーがブラウザで書いた Gleam コードを `.sandbox_runner` で
////   **1. `gleam build --no-print-progress`（コンパイル・型チェック・警告取得）**
////   **2. Node.js 実行（純粋な `io.println` / `echo` 出力取得）**
////   の2段階に分離して実行し、警告と標準出力が混ざらないクリーンな結果を返します。

import gleam/dynamic/decode
import gleam/int
import gleam/io
import gleam/json
import gleam/string
import gleam_dojo/error_helper

pub fn main() {
  let port = ffi_get_port(3030)
  ffi_start_http_server(port, handle_health, handle_run_request)
  io.println("============================================================")
  io.println("  ⭐ ルーシーの Gleam 道場 (Lucy's Gleam Dojo) 起動完了！")
  io.println("  🌐 ブラウザで開く: http://localhost:" <> int.to_string(port))
  io.println("  🛑 終了するには Ctrl + C を押してください")
  io.println("============================================================")
}

/// `GET /api/health` の JSON レスポンス生成
fn handle_health() -> String {
  json.object([
    #("ok", json.bool(True)),
    #("app", json.string("Lucy's Gleam Dojo")),
    #("language", json.string("Gleam")),
  ])
  |> json.to_string
}

/// `POST /api/run` のリクエストボディを受け取り、非同期にレスポンス JSON を返す
fn handle_run_request(raw_body: String, reply: fn(String) -> Nil) -> Nil {
  let req_decoder = {
    use code <- decode.field("code", decode.string)
    decode.success(code)
  }

  case json.parse(from: raw_body, using: req_decoder) {
    Error(_) -> reply(encode_system_error("リクエスト JSON の形式が正しくありません。"))

    Ok(code) -> {
      case validate_playground_code(code) {
        Error(reason) -> reply(encode_system_error(reason))
        Ok(valid_code) -> {
          ffi_execute_gleam_sandbox(
            valid_code,
            fn(exit_code, runtime_out, compiler_diag, timed_out, duration_ms) {
              let response_json =
                build_run_response(
                  valid_code,
                  exit_code,
                  runtime_out,
                  compiler_diag,
                  timed_out,
                  duration_ms,
                )
              reply(response_json)
            },
          )
        }
      }
    }
  }
}

/// ローカル学習プレイグラウンド用の安全な入力バリデーション
pub fn validate_playground_code(code: String) -> Result(String, String) {
  let trimmed = string.trim(code)
  case trimmed == "" {
    True -> Error("コードが空です！Gleam のコードを入力してから実行してね ⭐")
    False ->
      case string.length(code) > 20_000 {
        True -> Error("コードが長すぎます（20,000文字以内にしてください）。")
        False ->
          case string.contains(code, "@external") {
            True ->
              Error(
                "安全のため、プレイグラウンドでは外部 FFI (@external) は無効化されています。純粋な Gleam と標準ライブラリ (gleam/*) で実験しよう ⭐",
              )
            False -> Ok(code)
          }
      }
  }
}

/// サンドボックス実行結果からフロントエンド用 JSON 文字列を組み立てる純粋関数
pub fn build_run_response(
  source_code: String,
  exit_code: Int,
  runtime_out: String,
  compiler_diag: String,
  timed_out: Bool,
  duration_ms: Int,
) -> String {
  case timed_out {
    True -> encode_system_error("⏱️ 実行がタイムアウト（8秒）しました！無限再帰ループになっていないか確認してみてね。")

    False ->
      case exit_code == 0 {
        True -> {
          json.object([
            #("status", json.string("ok")),
            #("stdout", json.string(string.trim_end(runtime_out))),
            #("warnings", json.string(string.trim_end(compiler_diag))),
            #("duration_ms", json.int(duration_ms)),
          ])
          |> json.to_string
        }

        False -> {
          let raw_err = combine_outputs(compiler_diag, runtime_out)
          let advice = error_helper.analyze_error(raw_err, source_code)

          json.object([
            #("status", json.string("compile_error")),
            #("stderr", json.string(raw_err)),
            #("duration_ms", json.int(duration_ms)),
            #("advice_title", json.string(advice.title)),
            #("advice_explanation", json.string(advice.explanation)),
            #("advice_tip", json.string(advice.tip_code)),
          ])
          |> json.to_string
        }
      }
  }
}

fn combine_outputs(first: String, second: String) -> String {
  let a = string.trim_end(first)
  let b = string.trim_end(second)
  case a == "", b == "" {
    True, True -> ""
    False, True -> a
    True, False -> b
    False, False -> a <> "\n" <> b
  }
}

fn encode_system_error(message: String) -> String {
  json.object([
    #("status", json.string("system_error")),
    #("message", json.string(message)),
  ])
  |> json.to_string
}

@external(javascript, "./server_ffi.mjs", "getPort")
fn ffi_get_port(default_port: Int) -> Int

@external(javascript, "./server_ffi.mjs", "startHttpServer")
fn ffi_start_http_server(
  port: Int,
  on_health: fn() -> String,
  on_run: fn(String, fn(String) -> Nil) -> Nil,
) -> Nil

@external(javascript, "./server_ffi.mjs", "executeGleamSandbox")
fn ffi_execute_gleam_sandbox(
  code: String,
  on_done: fn(Int, String, String, Bool, Int) -> Nil,
) -> Nil
