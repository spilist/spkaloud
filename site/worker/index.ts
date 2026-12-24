import { domain, negotiate, markdownNotFound } from "./negotiate.ts";

type WorkerEnv = {
  ASSETS: { fetch(request: Request): Promise<Response> };
  VERSION: { id: string };
};

async function movie(request: Request, asset: Response, headers: Headers) {
  headers.set("Accept-Ranges", "bytes");
  const range = request.headers.get("Range")?.match(/^bytes=(\d*)-(\d*)$/i);
  const validator = request.headers.get("If-Range");
  if (request.method !== "GET" || !range || (!range[1] && !range[2]) ||
    (validator && (!validator.startsWith('"') || validator !== headers.get("ETag")))) {
    return new Response(asset.body, { headers });
  }
  const data = await asset.blob();
  const start = range[1] ? Number(range[1]) : Math.max(0, data.size - Number(range[2]));
  const end = range[1] && range[2] ? Math.min(data.size, Number(range[2]) + 1) : data.size;
  if (start >= end) {
    headers.set("Content-Range", `bytes */${data.size}`);
    headers.set("Content-Length", "0");
    return new Response(null, { status: 416, headers });
  }
  headers.set("Content-Range", `bytes ${start}-${end - 1}/${data.size}`);
  headers.set("Content-Length", String(end - start));
  return new Response(data.slice(start, end), { status: 206, headers });
}

export default {
  async fetch(request: Request, env: WorkerEnv): Promise<Response> {
    const url = new URL(request.url);
    if (url.protocol === "http:" && url.hostname === domain) {
      url.protocol = "https:";
      return Response.redirect(url.href, 301);
    }
    const { path, markdown } = negotiate(url.pathname, request.headers.get("Accept") || "");
    url.pathname = path;
    const asset = await env.ASSETS.fetch(new Request(url, request));
    const headers = new Headers(asset.headers);
    headers.set("X-Spkaloud-Version", env.VERSION.id);
    const type = headers.get("Content-Type") || "";
    if (asset.status === 200 && type.startsWith("video/mp4")) return movie(request, asset, headers);
    const html = type.startsWith("text/html");
    if (html) headers.append("Cache-Control", "no-transform");
    if (markdown || html || path.endsWith(".txt")) headers.set("Vary", "Accept");
    if (markdown) {
      headers.set("Content-Type", "text/markdown; charset=utf-8");
      if (asset.status === 404) {
        headers.delete("Content-Length");
        headers.delete("Content-Encoding");
        headers.delete("ETag");
        return new Response(markdownNotFound(path), { status: 404, headers });
      }
      headers.set("Link", `<${path}>; rel="canonical"`);
    }
    return new Response(asset.body, { status: asset.status, headers });
  },
};
