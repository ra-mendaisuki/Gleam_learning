# ⭐ ルーシーの Gleam 道場 (Lucy's Gleam Dojo)

**プログラミング言語 Gleam を楽しく・実践的に学ぶために、フロントエンドからバックエンドまで 100% Gleam で作られたインタラクティブ学習アプリです！**

---

## 🚀 起動方法（ワンコマンド！）

このプロジェクトには Windows 用ポータブル Gleam コンパイラ (`v1.19.2`) が `.tools/gleam/` に同梱されているため、追加インストールなしですぐに動かせます（Node.js ランタイムを使用）。

### 方法 1: バッチファイルで起動（おすすめ）
```powershell
.\start.cmd
```

### 方法 2: Gleam コマンドまたは npm で起動
```powershell
.\gleam.cmd run -m gleam_dojo/server
# または
npm start
```

起動したらブラウザで **http://localhost:3030** を開いてください！

---

## 🎮 5つの楽しい学習モード

1. **🏯 道場クエスト（全7章・14クエスト）**
   - `io.println` や `<>`、`Int` vs `Float`（`+` vs `+.`）の基礎から、パイプ演算子 `|>`、カスタム型（代数的データ型）と `case` パターンマッチ、不変レコード更新、`Result` / `Option`、そして Gleam の花形機能 **`use` 式** までストーリー仕立てでステップアップ！
   - ブラウザのエディタに書いたコードを **本物の Gleam コンパイラ** でコンパイル＆実行して自動採点します（`Ctrl + Enter` ショートカット対応、`Tab` で2スペース挿入）。
   - 型エラーや構文エラーが出ても、マスコットの **ルーシー ⭐** が「なぜ起きたか・どう直せばいいか」を **やさしい日本語で通訳** してくれます！

2. **🧩 パイプ＆型パズル（全6ステージ）**
   - 関数ブロックをクリックして `|>` パイプラインを組み立てるミニゲーム！
   - 1ステップごとに **「今どんな値で、Gleam の何型か（`String` → `List(String)` → `List(Int)` → `Int` など）」** がリアルタイム可視化され、型が合わないブロックをつなぐと即座に型エラーを体験できます。
   - 完成したパイプラインはワンクリックでプレイグラウンドに送って実機実行できます！

3. **⚡ 型推論＆構文ブリッツ（全10問クイズ）**
   - 4択クイズで連続コンボをつなぎながら、Gleam の型推論・`if`/`return`/`null` がない設計思想・パターンマッチを楽しく復習できます。

4. **🧪 自由実験プレイグラウンド**
   - `gleam_stdlib`（`gleam/int`, `gleam/list`, `gleam/string`, `gleam/dict`, `gleam/result`, `gleam/option` など）を自由に使えるライブ実行環境です。
   - FizzBuzz、RPG属性ダメージ計算、二分探索木、単語カウンター、「あえて型エラーを体験するレシピ」などのプリセット付き！

5. **🔍 Gleam 虎の巻（チートシート）＆ このアプリのコード解剖（App X-Ray）**
   - よく使う構文のクイックリファレンスに加え、**このアプリ自身がどうやって Gleam で実装されているか** をファイルごとに解説しています！

---

## 🗂️ プロジェクト構成（コードを読んで改造してみよう！）

```text
Step3_Gleam_learning/
├── gleam.toml                     # Gleam プロジェクト設定 (target = "javascript")
├── start.cmd / gleam.cmd          # ワンクリック起動＆ Gleam CLI ラッパー
├── public/
│   ├── index.html                 # コンパイル済み Gleam ES Module のマウント先
│   └── styles.css                 # Gleam Starlight Night テーマ CSS
├── src/
│   ├── gleam_dojo.gleam           # フロントエンド TEA アプリ起動エントリーポイント
│   └── gleam_dojo/
│       ├── tea.gleam              # 純粋 Gleam 製 仮想DOM & TEA (Model-View-Update) エンジン
│       ├── tea_ffi.mjs            # 差分DOMパッチ用最小 JS FFI
│       ├── types.gleam            # ドメイン型・XP/称号計算・実績バッジ・JSONデコーダ
│       ├── quests.gleam           # 全7章14クエスト＆プレイグラウンドレシピ定義
│       ├── pipe_game.gleam        # パイプ＆型フロー・ミニ型チェッカー＆パズル定義
│       ├── quiz.gleam             # 型推論＆構文クイズ・ブリッツ問題集
│       ├── error_helper.gleam     # ルーシーの日本語コンパイラエラー通訳器
│       ├── reference.gleam        # チートシート＆アプリ自身のソースコード解剖データ
│       ├── app_state.gleam        # TEA 状態管理 (Model / Msg / init / update)
│       ├── views.gleam            # TEA 宣言的 UI コンポーネント群 (view)
│       ├── browser_ffi.mjs        # localStorage & fetch API ブリッジ
│       ├── server.gleam           # 実コード実行対応 フルスタック Gleam バックエンド
│       └── server_ffi.mjs         # Node.js HTTP & サンドボックス gleam run 実行キュー
└── test/
    └── gleam_dojo_test.gleam      # gleeunit による自動ユニットテスト
```

---

## 🧪 テスト・ビルド・フォーマットを試す

```powershell
# ユニットテストを実行
.\gleam.cmd test

# 型チェック＆ビルド
.\gleam.cmd build

# Gleam 公式フォーマッタでコードを自動整形
.\gleam.cmd format
```
