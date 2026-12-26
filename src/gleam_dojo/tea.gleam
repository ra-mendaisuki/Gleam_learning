//// 純粋 Gleam 製 ミニ TEA (The Elm Architecture) ＆ 仮想DOMエンジン ⭐
////
//// Gleam の人気 Web フレームワーク「Lustre」と同じ **Model - View - Update** パターンを、
//// 学習用に読みやすく・Windows のシンボリックリンク制限なしでも100%動作するように
//// 純粋な Gleam のカスタム型（ADT）＋最小限の DOM パッチ FFI で実装しています！

import gleam/list

/// 仮想DOM要素を表すジェネリックなカスタム型（`msg` はイベントメッセージの型）
pub type Element(msg) {
  Text(String)
  Node(tag: String, attrs: List(Attr(msg)), children: List(Element(msg)))
  Empty
}

/// HTML 属性・プロパティ・イベントリスナーを表すカスタム型
pub type Attr(msg) {
  Attr(name: String, value: String)
  Prop(name: String, value: String)
  BoolProp(name: String, value: Bool)
  OnClick(msg)
  OnInput(fn(String) -> msg)
  OnCtrlEnter(msg)
}

/// 副作用（HTTP通信や localStorage 保存など）をデータとして扱う Effect 型
pub opaque type Effect(msg) {
  Effect(tasks: List(fn(fn(msg) -> Nil) -> Nil))
}

/// 副作用なしを表す値
pub fn none() -> Effect(msg) {
  Effect(tasks: [])
}

/// カスタム副作用を作成する（`dispatch` 関数を受け取って非同期にメッセージを送れます）
pub fn from(task: fn(fn(msg) -> Nil) -> Nil) -> Effect(msg) {
  Effect(tasks: [task])
}

/// 複数の副作用をまとめる
pub fn batch(effects: List(Effect(msg))) -> Effect(msg) {
  let tasks =
    list.flat_map(effects, fn(eff) {
      let Effect(t) = eff
      t
    })
  Effect(tasks: tasks)
}

/// Effect 内のすべてのタスクを実行するランタイム用ヘルパー
fn run_effect(effect: Effect(msg), dispatch: fn(msg) -> Nil) -> Nil {
  let Effect(tasks) = effect
  list.each(tasks, fn(task) { task(dispatch) })
}

// ============================================================================
// HTML 要素コンストラクタ（宣言的 UI DSL）
// ============================================================================

pub fn text(content: String) -> Element(msg) {
  Text(content)
}

pub fn empty() -> Element(msg) {
  Empty
}

pub fn el(
  tag: String,
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node(tag:, attrs:, children:)
}

pub fn div(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("div", attrs, children)
}

pub fn span(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("span", attrs, children)
}

pub fn p(attrs: List(Attr(msg)), children: List(Element(msg))) -> Element(msg) {
  Node("p", attrs, children)
}

pub fn h1(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("h1", attrs, children)
}

pub fn h2(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("h2", attrs, children)
}

pub fn h3(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("h3", attrs, children)
}

pub fn h4(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("h4", attrs, children)
}

pub fn header(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("header", attrs, children)
}

pub fn nav(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("nav", attrs, children)
}

pub fn main_el(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("main", attrs, children)
}

pub fn section(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("section", attrs, children)
}

pub fn aside(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("aside", attrs, children)
}

pub fn ul(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("ul", attrs, children)
}

pub fn li(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("li", attrs, children)
}

pub fn button(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("button", [Attr("type", "button"), ..attrs], children)
}

pub fn textarea(attrs: List(Attr(msg)), content: String) -> Element(msg) {
  Node("textarea", [Prop("value", content), ..attrs], [])
}

pub fn input(attrs: List(Attr(msg))) -> Element(msg) {
  Node("input", attrs, [])
}

pub fn pre(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("pre", attrs, children)
}

pub fn code(
  attrs: List(Attr(msg)),
  children: List(Element(msg)),
) -> Element(msg) {
  Node("code", attrs, children)
}

// ============================================================================
// 属性・イベントヘルパー
// ============================================================================

pub fn class(name: String) -> Attr(msg) {
  Attr("class", name)
}

pub fn classes(items: List(#(String, Bool))) -> Attr(msg) {
  let active =
    list.filter_map(items, fn(pair) {
      let #(name, enabled) = pair
      case enabled {
        True -> Ok(name)
        False -> Error(Nil)
      }
    })
  Attr("class", join_spaces(active))
}

fn join_spaces(words: List(String)) -> String {
  case words {
    [] -> ""
    [only] -> only
    [first, ..rest] -> first <> " " <> join_spaces(rest)
  }
}

pub fn id(val: String) -> Attr(msg) {
  Attr("id", val)
}

pub fn attr(name: String, val: String) -> Attr(msg) {
  Attr(name, val)
}

pub fn style(css: String) -> Attr(msg) {
  Attr("style", css)
}

pub fn title(tip: String) -> Attr(msg) {
  Attr("title", tip)
}

pub fn placeholder(text_val: String) -> Attr(msg) {
  Attr("placeholder", text_val)
}

pub fn value(val: String) -> Attr(msg) {
  Prop("value", val)
}

pub fn disabled(is_disabled: Bool) -> Attr(msg) {
  BoolProp("disabled", is_disabled)
}

pub fn spellcheck(enabled: Bool) -> Attr(msg) {
  case enabled {
    True -> Attr("spellcheck", "true")
    False -> Attr("spellcheck", "false")
  }
}

pub fn code_editor_mode() -> Attr(msg) {
  Attr("data-code-editor", "true")
}

pub fn on_click(message: msg) -> Attr(msg) {
  OnClick(message)
}

pub fn on_input(handler: fn(String) -> msg) -> Attr(msg) {
  OnInput(handler)
}

pub fn on_ctrl_enter(message: msg) -> Attr(msg) {
  OnCtrlEnter(message)
}

// ============================================================================
// アプリケーション起動ランタイム（JS 仮想DOM パッチャーへのブリッジ）
// ============================================================================

type JsVNode

type JsAttr

/// TEA アプリケーションを指定セレクタ（例: `"#app"`）にマウントして開始します！
pub fn start_application(
  selector: String,
  init: fn() -> #(model, Effect(msg)),
  update: fn(model, msg) -> #(model, Effect(msg)),
  view: fn(model) -> Element(msg),
) -> Nil {
  ffi_mount_app(
    selector,
    init,
    update,
    fn(model, dispatch) { to_js_vnode(view(model), dispatch) },
    run_effect,
  )
}

fn to_js_vnode(el: Element(msg), dispatch: fn(msg) -> Nil) -> JsVNode {
  case el {
    Empty -> ffi_vempty()
    Text(s) -> ffi_vtext(s)
    Node(tag, attrs, children) -> {
      let js_attrs = list.map(attrs, fn(a) { to_js_attr(a, dispatch) })
      let js_children = list.map(children, fn(c) { to_js_vnode(c, dispatch) })
      ffi_vnode(tag, ffi_to_array(js_attrs), ffi_to_array(js_children))
    }
  }
}

fn to_js_attr(a: Attr(msg), dispatch: fn(msg) -> Nil) -> JsAttr {
  case a {
    Attr(k, v) -> ffi_attr(k, v)
    Prop(k, v) -> ffi_prop(k, v)
    BoolProp(k, b) -> ffi_bool_prop(k, b)
    OnClick(msg) -> ffi_on_click(fn() { dispatch(msg) })
    OnInput(to_msg) -> ffi_on_input(fn(val) { dispatch(to_msg(val)) })
    OnCtrlEnter(msg) -> ffi_on_ctrl_enter(fn() { dispatch(msg) })
  }
}

@external(javascript, "./tea_ffi.mjs", "toArray")
fn ffi_to_array(list: List(a)) -> a

@external(javascript, "./tea_ffi.mjs", "vempty")
fn ffi_vempty() -> JsVNode

@external(javascript, "./tea_ffi.mjs", "vtext")
fn ffi_vtext(text: String) -> JsVNode

@external(javascript, "./tea_ffi.mjs", "vnode")
fn ffi_vnode(tag: String, attrs: a, children: b) -> JsVNode

@external(javascript, "./tea_ffi.mjs", "vattr")
fn ffi_attr(name: String, value: String) -> JsAttr

@external(javascript, "./tea_ffi.mjs", "vprop")
fn ffi_prop(name: String, value: String) -> JsAttr

@external(javascript, "./tea_ffi.mjs", "vboolProp")
fn ffi_bool_prop(name: String, value: Bool) -> JsAttr

@external(javascript, "./tea_ffi.mjs", "vonClick")
fn ffi_on_click(cb: fn() -> Nil) -> JsAttr

@external(javascript, "./tea_ffi.mjs", "vonInput")
fn ffi_on_input(cb: fn(String) -> Nil) -> JsAttr

@external(javascript, "./tea_ffi.mjs", "vonCtrlEnter")
fn ffi_on_ctrl_enter(cb: fn() -> Nil) -> JsAttr

@external(javascript, "./tea_ffi.mjs", "mountApp")
fn ffi_mount_app(
  selector: String,
  init: fn() -> #(model, Effect(msg)),
  update: fn(model, msg) -> #(model, Effect(msg)),
  render: fn(model, fn(msg) -> Nil) -> JsVNode,
  run_effect: fn(Effect(msg), fn(msg) -> Nil) -> Nil,
) -> Nil
