import { wantsMarkdown, markdownTarget, markdownNotFound, pagePath } from "./negotiate.ts";

export interface AssetsBinding {
  fetch(request: Request): Promise<Response>;
}

export interface WorkerEnv {
  ASSETS: AssetsBinding;
}

export default {
  async fetch(request: Request, env: WorkerEnv): Promise<Response> {
    const url = new URL(request.url);
    const fetchedPath = pagePath(url.pathname);
    const accept = request.headers.get("Accept") || "";
    const mdWanted = wantsMarkdown(accept);

    if (mdWanted) {
      const mdPath = markdownTarget(fetchedPath);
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
            Vary: "Accept",
          },
        });
      }
    }

    const fetchRequest =
      fetchedPath !== url.pathname
        ? new Request(new URL(fetchedPath, url.origin), { method: request.method })
        : request;
    const response = await env.ASSETS.fetch(fetchRequest);
    if (response.status === 404 && (mdWanted || fetchedPath.endsWith(".md"))) {
      return new Response(markdownNotFound(url.pathname), {
        status: 404,
        headers: {
          "Content-Type": "text/markdown; charset=utf-8",
          Vary: "Accept",
        },
      });
    }

    const contentType = response.headers.get("Content-Type") || "";
    if (contentType.includes("text/html") || fetchedPath.endsWith(".md") || fetchedPath.endsWith(".txt")) {
      const headers = new Headers(response.headers);
      headers.set("Vary", "Accept");
      if (fetchedPath.endsWith(".md")) {
        headers.set("Content-Type", "text/markdown; charset=utf-8");
        headers.set("Link", `<${fetchedPath}>; rel="canonical"`);
      }
      return new Response(response.body, { status: response.status, headers });
    }
    return response;
  },
};
