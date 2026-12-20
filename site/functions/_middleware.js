import { wantsMarkdown, markdownTarget, markdownNotFound } from "./negotiate.js";

export async function onRequest(context) {
  const { request, next, env } = context;
  const url = new URL(request.url);
  const accept = request.headers.get("Accept") || "";

  if (wantsMarkdown(accept)) {
    const mdPath = markdownTarget(url.pathname);
    if (mdPath) {
      const assetReq = new Request(new URL(mdPath, url.origin), { method: request.method });
      const assetRes = await env.ASSETS.fetch(assetReq);
      if (assetRes.ok) {
        const headers = new Headers(assetRes.headers);
        headers.set("Content-Type", "text/markdown; charset=utf-8");
        headers.set("Vary", "Accept");
        headers.set("Link", `<${mdPath}>; rel="canonical"`);
        return new Response(assetRes.body, { status: 200, headers });
      }
      return new Response(markdownNotFound(url.pathname), {
        status: 404,
        headers: {
          "Content-Type": "text/markdown; charset=utf-8",
          "Vary": "Accept",
        },
      });
    }
  }

  const response = await next();
  const contentType = response.headers.get("Content-Type") || "";
  if (contentType.includes("text/html") || url.pathname.endsWith(".md") || url.pathname.endsWith(".txt")) {
    const headers = new Headers(response.headers);
    headers.set("Vary", "Accept");
    if (url.pathname.endsWith(".md")) {
      headers.set("Content-Type", "text/markdown; charset=utf-8");
    }
    return new Response(response.body, { status: response.status, headers });
  }
  return response;
}
