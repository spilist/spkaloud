import { wantsMarkdown, markdownTarget, markdownNotFound } from "./negotiate.ts";

export interface AssetsBinding {
  fetch(request: Request): Promise<Response>;
}

export interface WorkerEnv {
  ASSETS: AssetsBinding;
}

export default {
  async fetch(request: Request, env: WorkerEnv): Promise<Response> {
    const url = new URL(request.url);
    if (url.pathname === "/index.md") url.pathname = "/.md";
    const accept = request.headers.get("Accept") || "";
    const mdWanted = wantsMarkdown(accept);

    if (mdWanted) {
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
            Vary: "Accept",
          },
        });
      }
    }

    const fetchedPath =
      !mdWanted && url.pathname.endsWith("/.md")
        ? `${url.pathname.slice(0, -"/.md".length) || ""}/`
        : url.pathname;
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
