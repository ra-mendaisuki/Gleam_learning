// browser_ffi.mjs — ブラウザ側の localStorage と API 通信用最小 FFI

export function loadStorage(key) {
  try {
    if (typeof localStorage === "undefined") return "";
    return localStorage.getItem(key) ?? "";
  } catch {
    return "";
  }
}

export function saveStorage(key, value) {
  try {
    if (typeof localStorage === "undefined") return;
    localStorage.setItem(key, value);
  } catch {
    // ignore storage quota errors
  }
}

export function postRunCode(code, onDone) {
  if (typeof fetch === "undefined") {
    onDone(JSON.stringify({ status: "system_error", message: "fetch is not available" }));
    return;
  }

  fetch("/api/run", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ code }),
  })
    .then((res) => res.text())
    .then((text) => onDone(text))
    .catch((err) => {
      onDone(
        JSON.stringify({
          status: "system_error",
          message: "サーバーとの通信に失敗しました: " + String(err),
        }),
      );
    });
}
