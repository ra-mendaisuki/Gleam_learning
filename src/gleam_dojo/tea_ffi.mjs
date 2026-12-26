// tea_ffi.mjs — 軽量・高速な仮想DOMパッチャー & TEA ランタイム
// textarea のフォーカスやカーソル位置を一切失わずに差分更新し、
// コードエディタでの Tab インデント挿入（2スペース）と Ctrl+Enter 実行もサポートします！

export function toArray(gleamList) {
  return gleamList.toArray ? gleamList.toArray() : Array.from(gleamList);
}

export function vempty() {
  return { kind: "empty" };
}

export function vtext(text) {
  return { kind: "text", text };
}

export function vnode(tag, attrs, children) {
  return { kind: "node", tag, attrs, children };
}

export function vattr(name, value) {
  return { kind: "attr", name, value };
}

export function vprop(name, value) {
  return { kind: "prop", name, value };
}

export function vboolProp(name, value) {
  return { kind: "bool", name, value };
}

export function vonClick(cb) {
  return { kind: "click", cb };
}

export function vonInput(cb) {
  return { kind: "input", cb };
}

export function vonCtrlEnter(cb) {
  return { kind: "ctrl_enter", cb };
}

function createDom(vn) {
  if (vn.kind === "empty") {
    return document.createComment("empty");
  }
  if (vn.kind === "text") {
    return document.createTextNode(vn.text);
  }
  const el = document.createElement(vn.tag);
  applyAttrs(el, [], vn.attrs);
  for (const child of vn.children) {
    el.appendChild(createDom(child));
  }
  return el;
}

function ensureEvents(el) {
  if (!el.__tea) {
    el.__tea = {
      click: null,
      input: null,
      ctrl_enter: null,
    };
    el.addEventListener("click", (e) => {
      if (el.__tea.click) el.__tea.click(e);
    });
    el.addEventListener("input", (e) => {
      if (el.__tea.input) el.__tea.input(e.target.value ?? "");
    });
    el.addEventListener("keydown", (e) => {
      // Ctrl+Enter または Cmd+Enter でコード実行！
      if ((e.ctrlKey || e.metaKey) && e.key === "Enter" && el.__tea.ctrl_enter) {
        e.preventDefault();
        el.__tea.ctrl_enter();
        return;
      }
      // コードエディタモードでは Tab キーで Gleam 標準の2スペースを挿入！
      if (
        e.key === "Tab" &&
        !e.ctrlKey &&
        !e.metaKey &&
        !e.altKey &&
        el.getAttribute("data-code-editor") === "true"
      ) {
        e.preventDefault();
        const start = el.selectionStart ?? 0;
        const end = el.selectionEnd ?? 0;
        const val = el.value ?? "";
        el.value = val.slice(0, start) + "  " + val.slice(end);
        el.selectionStart = el.selectionEnd = start + 2;
        if (el.__tea.input) {
          el.__tea.input(el.value);
        }
      }
    });
  }
  return el.__tea;
}

function applyAttrs(el, oldAttrs, newAttrs) {
  const handlers = ensureEvents(el);
  handlers.click = null;
  handlers.input = null;
  handlers.ctrl_enter = null;

  const nextAttrNames = new Set();
  const nextBoolProps = new Set();

  for (const a of newAttrs) {
    if (a.kind === "attr") {
      nextAttrNames.add(a.name);
      if (el.getAttribute(a.name) !== a.value) {
        el.setAttribute(a.name, a.value);
      }
    } else if (a.kind === "prop") {
      if (el[a.name] !== a.value) {
        el[a.name] = a.value;
      }
    } else if (a.kind === "bool") {
      nextBoolProps.add(a.name);
      if (el[a.name] !== a.value) {
        el[a.name] = a.value;
      }
    } else if (a.kind === "click") {
      handlers.click = a.cb;
    } else if (a.kind === "input") {
      handlers.input = a.cb;
    } else if (a.kind === "ctrl_enter") {
      handlers.ctrl_enter = a.cb;
    }
  }

  for (const old of oldAttrs) {
    if (old.kind === "attr" && !nextAttrNames.has(old.name)) {
      el.removeAttribute(old.name);
    } else if (old.kind === "bool" && !nextBoolProps.has(old.name)) {
      el[old.name] = false;
    }
  }
}

function patchDom(parent, domNode, oldVn, newVn) {
  if (!oldVn || !domNode) {
    const fresh = createDom(newVn);
    parent.appendChild(fresh);
    return fresh;
  }

  if (oldVn.kind !== newVn.kind || (oldVn.kind === "node" && oldVn.tag !== newVn.tag)) {
    const fresh = createDom(newVn);
    parent.replaceChild(fresh, domNode);
    return fresh;
  }

  if (newVn.kind === "empty") {
    return domNode;
  }

  if (newVn.kind === "text") {
    if (oldVn.text !== newVn.text) {
      domNode.nodeValue = newVn.text;
    }
    return domNode;
  }

  // newVn.kind === "node"
  applyAttrs(domNode, oldVn.attrs, newVn.attrs);

  const oldChildren = oldVn.children;
  const newChildren = newVn.children;
  const commonLen = Math.min(oldChildren.length, newChildren.length);

  for (let i = 0; i < commonLen; i++) {
    patchDom(domNode, domNode.childNodes[i], oldChildren[i], newChildren[i]);
  }

  if (newChildren.length > oldChildren.length) {
    for (let i = oldChildren.length; i < newChildren.length; i++) {
      domNode.appendChild(createDom(newChildren[i]));
    }
  } else if (oldChildren.length > newChildren.length) {
    for (let i = oldChildren.length - 1; i >= newChildren.length; i--) {
      const child = domNode.childNodes[i];
      if (child) domNode.removeChild(child);
    }
  }

  return domNode;
}

export function mountApp(selector, init, update, render, runEffect) {
  if (typeof document === "undefined") return;

  const root = document.querySelector(selector);
  if (!root) {
    console.error(`[Gleam Dojo TEA] Mount target not found: ${selector}`);
    return;
  }

  let currentVNode = null;
  let rootDom = null;
  let isDispatching = false;
  const queue = [];

  const [initialModel, initialEffect] = init();
  let currentModel = initialModel;

  function dispatch(msg) {
    queue.push(msg);
    if (isDispatching) return;
    isDispatching = true;

    const effectsToRun = [];
    while (queue.length > 0) {
      const nextMsg = queue.shift();
      const [nextModel, effect] = update(currentModel, nextMsg);
      currentModel = nextModel;
      effectsToRun.push(effect);
    }

    const nextVNode = render(currentModel, dispatch);
    rootDom = patchDom(root, rootDom, currentVNode, nextVNode);
    currentVNode = nextVNode;
    isDispatching = false;

    for (const eff of effectsToRun) {
      runEffect(eff, dispatch);
    }
  }

  root.innerHTML = "";
  currentVNode = render(currentModel, dispatch);
  rootDom = createDom(currentVNode);
  root.appendChild(rootDom);
  runEffect(initialEffect, dispatch);
}
