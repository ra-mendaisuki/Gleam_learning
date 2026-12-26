// server_ffi.mjs — Gleam バックエンドサーバー用の Node.js HTTP & 子プロセス FFI
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { spawn } from "node:child_process";

const PROJECT_ROOT = process.cwd();
const SANDBOX_DIR = path.join(PROJECT_ROOT, ".sandbox_runner");
const SANDBOX_SRC = path.join(SANDBOX_DIR, "src", "playground_runner.gleam");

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

// 連続クリック時もファイル競合しないよう実行キューで直列化
let runQueue = Promise.resolve();

export function executeGleamSandbox(code, onDone) {
  runQueue = runQueue
    .catch(() => {})
    .then(
      () =>
        new Promise((resolve) => {
          const startedAt = Date.now();
          try {
            fs.mkdirSync(path.dirname(SANDBOX_SRC), { recursive: true });
            fs.writeFileSync(SANDBOX_SRC, code, "utf8");
          } catch (err) {
            onDone(1, "", "ファイル書き込み失敗: " + String(err), false, 0);
            resolve();
            return;
          }

          const gleamBin = resolveGleamBinary();
          const child = spawn(gleamBin, ["run", "--no-print-progress"], {
            cwd: SANDBOX_DIR,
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
          }, 8000);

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
            const ms = Date.now() - startedAt;
            onDone(1, stdout, "Gleam 実行エラー: " + String(err), false, ms);
            resolve();
          });

          child.on("close", (exitCode) => {
            if (finished) return;
            finished = true;
            clearTimeout(timer);
            const ms = Date.now() - startedAt;
            const stripAnsi = (s) => s.replace(/\x1B\[[0-9;]*[A-Za-z]/g, "");
            onDone(
              exitCode ?? 1,
              stripAnsi(stdout),
              stripAnsi(stderr),
              timedOut,
              ms,
            );
            resolve();
          });
        }),
    );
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
