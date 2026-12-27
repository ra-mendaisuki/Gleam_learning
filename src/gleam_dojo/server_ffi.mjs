// server_ffi.mjs — Gleam バックエンドサーバー用の Node.js HTTP & 子プロセス FFI
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { spawn } from "node:child_process";
import { pathToFileURL } from "node:url";

const PROJECT_ROOT = process.cwd();
const SANDBOX_DIR = path.join(PROJECT_ROOT, ".sandbox_runner");
const SANDBOX_SRC = path.join(SANDBOX_DIR, "src", "playground_runner.gleam");
const BUILT_ENTRY = path.join(
  SANDBOX_DIR,
  "build",
  "dev",
  "javascript",
  "playground_runner",
  "playground_runner.mjs",
);

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".ico": "image/x-icon",
};

export function getPort(defaultPort) {
  const envPort = Number(process.env.PORT);
  return Number.isInteger(envPort) && envPort > 0 ? envPort : defaultPort;
}

function resolveGleamBinary() {
  const winBundled = path.join(PROJECT_ROOT, ".tools", "gleam", "gleam.exe");
  if (fs.existsSync(winBundled)) return winBundled;
  const unixBundled = path.join(PROJECT_ROOT, ".tools", "gleam", "gleam");
  if (fs.existsSync(unixBundled)) return unixBundled;
  return "gleam";
}

// ANSI エスケープ除去 ＆ 長いローカルパスをすっきり "src/playground.gleam" に整形
function cleanDiagnosticText(raw) {
  return raw
    .replace(/\x1B\[[0-9;]*[A-Za-z]/g, "")
    .replace(
      /[A-Za-z]:[\\/][^\s:]*?[\\/]\.sandbox_runner[\\/]src[\\/]playground_runner\.gleam/g,
      "src/playground.gleam",
    )
    .replace(/[^\s:]*?\.sandbox_runner[\\/]src[\\/]playground_runner\.gleam/g, "src/playground.gleam")
    .replace(/src[\\/]playground_runner\.gleam/g, "src/playground.gleam");
}

function runSubprocess(cmd, args, cwd, timeoutMs) {
  return new Promise((resolve) => {
    const child = spawn(cmd, args, {
      cwd,
      env: { ...process.env, NO_COLOR: "1" },
      windowsHide: true,
    });

    let stdout = "";
    let stderr = "";
    let timedOut = false;
    let finished = false;

    const timer = setTimeout(() => {
      if (!finished) {
        timedOut = true;
        child.kill("SIGKILL");
      }
    }, timeoutMs);

    child.stdout.on("data", (chunk) => {
      if (stdout.length < 64_000) stdout += chunk.toString("utf8");
    });

    child.stderr.on("data", (chunk) => {
      if (stderr.length < 64_000) stderr += chunk.toString("utf8");
    });

    child.on("error", (err) => {
      if (finished) return;
      finished = true;
      clearTimeout(timer);
      resolve({
        exitCode: 1,
        stdout,
        stderr: stderr + "\n実行エラー: " + String(err),
        timedOut: false,
      });
    });

    child.on("close", (exitCode) => {
      if (finished) return;
      finished = true;
      clearTimeout(timer);
      resolve({
        exitCode: exitCode ?? 1,
        stdout,
        stderr,
        timedOut,
      });
    });
  });
}

// 連続クリック時もファイル競合しないよう実行キューで直列化
let runQueue = Promise.resolve();

export function executeGleamSandbox(code, onDone) {
  runQueue = runQueue
    .catch(() => {})
    .then(async () => {
      const startedAt = Date.now();
      try {
        fs.mkdirSync(path.dirname(SANDBOX_SRC), { recursive: true });
        fs.writeFileSync(SANDBOX_SRC, code, "utf8");
      } catch (err) {
        onDone(1, "", "ファイル書き込み失敗: " + String(err), false, 0);
        return;
      }

      // Phase 1: gleam build でコンパイルエラーと警告を純粋に取得！
      const gleamBin = resolveGleamBinary();
      const buildRes = await runSubprocess(
        gleamBin,
        ["build", "--no-print-progress"],
        SANDBOX_DIR,
        8000,
      );

      if (buildRes.timedOut) {
        onDone(1, "", "", true, Date.now() - startedAt);
        return;
      }

      const compilerDiag = cleanDiagnosticText(
        [buildRes.stderr, buildRes.stdout].filter((s) => s.trim()).join("\n"),
      );

      if (buildRes.exitCode !== 0) {
        onDone(buildRes.exitCode, "", compilerDiag, false, Date.now() - startedAt);
        return;
      }

      // Phase 2: ビルド済み JS モジュールの main() を Node.js で実行（警告が標準出力に混ざらない！）
      const entryUrl = pathToFileURL(BUILT_ENTRY).href;
      const runnerScript = `
        import(${JSON.stringify(entryUrl)}).then((m) => {
          if (typeof m.main !== "function") {
            console.error("error: 公開エントリーポイント pub fn main() が見つかりません。");
            process.exitCode = 1;
            return;
          }
          m.main();
        });
      `;

      const execRes = await runSubprocess(
        process.execPath,
        ["--input-type=module", "-e", runnerScript],
        SANDBOX_DIR,
        8000,
      );

      const ms = Date.now() - startedAt;
      if (execRes.timedOut) {
        onDone(1, "", "", true, ms);
        return;
      }

      if (execRes.exitCode !== 0) {
        const errText = cleanDiagnosticText(
          [execRes.stderr, execRes.stdout].filter((s) => s.trim()).join("\n"),
        );
        onDone(execRes.exitCode, "", errText, false, ms);
        return;
      }

      // Gleam の echo は Node の stderr に、io.println は stdout に出力されるため両方クリーンに結合
      const runtimeParts = [execRes.stderr.trimEnd(), execRes.stdout.trimEnd()].filter(
        (s) => s.length > 0,
      );
      const runtimeOut = cleanDiagnosticText(runtimeParts.join("\n"));

      onDone(0, runtimeOut, compilerDiag, false, ms);
    });
}

function serveStaticFile(reqUrl, res) {
  const urlObj = new URL(reqUrl, "http://localhost");
  const pathname = decodeURIComponent(urlObj.pathname);

  let relPath;
  if (pathname === "/" || pathname === "/index.html") {
    relPath = path.join("public", "index.html");
  } else if (
    pathname.startsWith("/public/") ||
    pathname.startsWith("/build/dev/javascript/")
  ) {
    relPath = pathname.slice(1);
  } else {
    res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("404 Not Found");
    return;
  }

  const fullPath = path.resolve(PROJECT_ROOT, relPath);
  if (!fullPath.startsWith(path.resolve(PROJECT_ROOT))) {
    res.writeHead(403, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("403 Forbidden");
    return;
  }

  fs.readFile(fullPath, (err, data) => {
    if (err) {
      res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
      res.end("404 Not Found");
      return;
    }
    const ext = path.extname(fullPath).toLowerCase();
    const contentType = MIME_TYPES[ext] || "application/octet-stream";
    res.writeHead(200, {
      "Content-Type": contentType,
      "Cache-Control": "no-store",
    });
    res.end(data);
  });
}

export function startHttpServer(port, onHealth, onRun) {
  const server = http.createServer((req, res) => {
    const method = req.method || "GET";
    const reqUrl = req.url || "/";

    if (method === "GET" && reqUrl === "/api/health") {
      const body = onHealth();
      res.writeHead(200, {
        "Content-Type": "application/json; charset=utf-8",
        "Cache-Control": "no-store",
      });
      res.end(body);
      return;
    }

    if (method === "POST" && reqUrl === "/api/run") {
      let body = "";
      req.on("data", (chunk) => {
        if (body.length < 100_000) body += chunk.toString("utf8");
      });
      req.on("end", () => {
        onRun(body, (responseJson) => {
          res.writeHead(200, {
            "Content-Type": "application/json; charset=utf-8",
            "Cache-Control": "no-store",
          });
          res.end(responseJson);
        });
      });
      return;
    }

    if (method === "GET") {
      serveStaticFile(reqUrl, res);
      return;
    }

    res.writeHead(405, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("405 Method Not Allowed");
  });

  server.listen(port, "127.0.0.1");
}
