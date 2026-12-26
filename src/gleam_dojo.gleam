//// ルーシーの Gleam 道場 ⭐ — フロントエンドエントリーポイント
////
//// ブラウザでは `#app` に TEA アプリケーションをマウントします。
//// ローカル開発サーバーの起動は `gleam run -m gleam_dojo/server`（または `start.cmd`）を使います！

import gleam_dojo/app_state
import gleam_dojo/tea
import gleam_dojo/views

pub fn main() {
  tea.start_application("#app", app_state.init, app_state.update, views.view)
}
