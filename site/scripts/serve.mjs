import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DIST = path.resolve(__dirname, "../dist");
const PORT = Number(process.env.PORT || 4173);

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".md": "text/markdown; charset=utf-8",
  ".txt": "text/plain; charset=utf-8",
  ".xml": "application/xml; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".mp4": "video/mp4",
  ".wav": "audio/wav",
};

function wantsMarkdown(accept = "") {
  const lower = accept.toLowerCase();
  return lower.includes("text/markdown") || (lower.includes("text/plain") && !lower.includes("text/html"));
}

function markdownTarget(pathname) {
  const clean = pathname.replace(/\/+$/, "") || "/";
  if (clean === "/") return "/llms.txt";
  if (clean === "/ko") return "/ko/llms.txt";
  if (clean === "/docs") return "/docs/index.md";
  if (clean === "/ko/docs") return "/ko/docs/index.md";
  if ((clean.startsWith("/docs/") || clean.startsWith("/ko/docs/")) && !clean.endsWith(".md")) {
    return `${clean}.md`;
  }
  return null;
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url || "/", `http://127.0.0.1:${PORT}`);
  let rel = decodeURIComponent(url.pathname);
  const mdMode = wantsMarkdown(req.headers.accept);

  if (mdMode) {
    const target = markdownTarget(rel);
    if (target) rel = target;
  }

  let filePath = path.join(DIST, rel);
  if (fs.existsSync(filePath) && fs.statSync(filePath).isDirectory()) {
    filePath = path.join(filePath, "index.html");
  }

  const resolved = path.resolve(filePath);
  if (!resolved.startsWith(DIST) || !fs.existsSync(resolved) || fs.statSync(resolved).isDirectory()) {
    if (mdMode) {
      res.writeHead(404, { "Content-Type": "text/markdown; charset=utf-8", Vary: "Accept" });
      res.end(`# Document not found\n\nNo Markdown document exists at \`${url.pathname}\`.\n\n- Map: /llms.txt\n- Korean map: /ko/llms.txt\n`);
      return;
    }
    res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("Not found");
    return;
  }

  const ext = path.extname(resolved);
  const stat = fs.statSync(resolved);
  const contentType = MIME[ext] || "application/octet-stream";

  if (req.headers.range && (ext === ".mp4" || ext === ".wav")) {
    const match = /bytes=(\d*)-(\d*)/.exec(req.headers.range);
    const start = match && match[1] ? Number(match[1]) : 0;
    const end = match && match[2] ? Math.min(Number(match[2]), stat.size - 1) : stat.size - 1;
    res.writeHead(206, {
      "Content-Type": contentType,
      "Content-Range": `bytes ${start}-${end}/${stat.size}`,
      "Accept-Ranges": "bytes",
      "Content-Length": end - start + 1,
    });
    fs.createReadStream(resolved, { start, end }).pipe(res);
    return;
  }

  res.writeHead(200, {
    "Content-Type": contentType,
    "Content-Length": stat.size,
    "Accept-Ranges": "bytes",
    Vary: "Accept",
  });
  fs.createReadStream(resolved).pipe(res);
});

server.listen(PORT, "127.0.0.1", () => {
  console.log(`Serving spkaloud site at http://127.0.0.1:${PORT}`);
});
