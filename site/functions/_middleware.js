function wantsMarkdown(acceptHeader) {
  if (!acceptHeader) return false;
  const lower = acceptHeader.toLowerCase();
  if (lower.includes("text/markdown")) return true;
  if (lower.includes("text/plain") && !lower.includes("text/html")) return true;
  return false;
}

function markdownTarget(pathname) {
  const clean = pathname.replace(/\/+$/, "") || "/";
  if (clean === "/") return "/llms.txt";
  if (clean === "/ko") return "/ko/llms.txt";
  if (clean === "/docs") return "/docs/index.md";
  if (clean === "/ko/docs") return "/ko/docs/index.md";
  if (clean.startsWith("/docs/") && !clean.endsWith(".md")) {
    return `${clean}.md`;
  }
  if (clean.startsWith("/ko/docs/") && !clean.endsWith(".md")) {
    return `${clean}.md`;
  }
  return null;
}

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
        headers.set("X-Spkaloud-Format", "markdown");
        return new Response(assetRes.body, { status: 200, headers });
      }
      const isKo = url.pathname.startsWith("/ko/");
      const notFoundBody = isKo
        ? `# 문서를 찾을 수 없습니다\n\n요청한 경로 \`${url.pathname}\`의 마크다운 문서가 없습니다.\n\n- 전체 색인: https://spkaloud.stdy.blog/ko/llms.txt\n- 영문 색인: https://spkaloud.stdy.blog/llms.txt\n- 에이전트 스킬: https://spkaloud.stdy.blog/SKILL.md\n`
        : `# Document not found\n\nNo Markdown document exists at \`${url.pathname}\`.\n\n- Full map: https://spkaloud.stdy.blog/llms.txt\n- Korean map: https://spkaloud.stdy.blog/ko/llms.txt\n- Portable skill: https://spkaloud.stdy.blog/SKILL.md\n`;
      return new Response(notFoundBody, {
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
