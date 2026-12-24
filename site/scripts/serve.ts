import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { wantsMarkdown, markdownTarget, markdownNotFound, pagePath } from "../worker/negotiate.ts";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DIST = path.resolve(__dirname, "../dist");

const MIME: Record<string, string> = {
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

const server = http.createServer((req, res) => {
  const url = new URL(req.url || "/", "http://127.0.0.1");
  let rel = pagePath(decodeURIComponent(url.pathname));
  const mdMode = wantsMarkdown(req.headers.accept);
  let canonicalLink: string | null = null;

  if (mdMode) {
    const target = markdownTarget(rel);
    if (target) {
      rel = target;
      canonicalLink = target;
    }
  }

  let filePath = path.join(DIST, rel);
  if (fs.existsSync(filePath) && fs.statSync(filePath).isDirectory()) {
    filePath = path.join(filePath, "index.html");
  }

  const resolved = path.resolve(filePath);
  if (!resolved.startsWith(DIST) || !fs.existsSync(resolved) || fs.statSync(resolved).isDirectory()) {
    if (mdMode) {
      res.writeHead(404, { "Content-Type": "text/markdown; charset=utf-8", Vary: "Accept" });
      res.end(markdownNotFound(url.pathname));
      return;
    }
    res.writeHead(404, { "Content-Type": "text/plain; charset=utf-8" });
    res.end("Not found");
    return;
  }

  const ext = path.extname(resolved);
  const stat = fs.statSync(resolved);
  const contentType = MIME[ext] || "application/octet-stream";
  const headers: Record<string, string | number> = {
    "Content-Type": contentType,
    "Accept-Ranges": "bytes",
    Vary: "Accept",
  };
  if (canonicalLink) headers.Link = `<${canonicalLink}>; rel="canonical"`;

  if (req.headers.range && (ext === ".mp4" || ext === ".wav")) {
    const match = /bytes=(\d*)-(\d*)/.exec(req.headers.range);
    const start = match && match[1] ? Number(match[1]) : 0;
    const end = match && match[2] ? Math.min(Number(match[2]), stat.size - 1) : stat.size - 1;
    res.writeHead(206, {
      ...headers,
      "Content-Range": `bytes ${start}-${end}/${stat.size}`,
      "Content-Length": end - start + 1,
    });
    fs.createReadStream(resolved, { start, end }).pipe(res);
    return;
  }

  res.writeHead(200, { ...headers, "Content-Length": stat.size });
  fs.createReadStream(resolved).pipe(res);
});

export function serve(port: number): Promise<http.Server> {
  return new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(port, "127.0.0.1", () => resolve(server));
  });
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const port = Number(process.env.PORT || 4173);
  await serve(port);
  console.log(`Serving spkaloud site at http://127.0.0.1:${port}`);
}
