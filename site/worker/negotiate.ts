function mediaQuality(acceptHeader: string | undefined, mediaType: string): number {
  let best = -1;
  for (const part of String(acceptHeader || "").split(",")) {
    const [rawType, ...params] = part.trim().toLowerCase().split(";");
    if (rawType.trim() !== mediaType) continue;
    let q = 1;
    for (const p of params) {
      const m = p.trim().match(/^q=([0-9.]+)$/);
      if (m) q = Number(m[1]);
    }
    if (!Number.isNaN(q)) best = Math.max(best, q);
  }
  return best;
}

export const indexRoutes: Record<string, string> = {
  "/index.md": "/",
  "/ko.md": "/ko/",
  "/docs.md": "/docs/",
  "/ko/docs.md": "/ko/docs/",
};

export function negotiate(pathname: string, accept: string) {
  const md = mediaQuality(accept, "text/markdown");
  const html = mediaQuality(accept, "text/html");
  const markdown = (md > 0 && md >= html) || (html <= 0 && mediaQuality(accept, "text/plain") > 0);
  let path = indexRoutes[pathname] ?? pathname;
  if (path.endsWith("/.md")) path = path.slice(0, -3);
  else if (md >= 0 && !markdown && /^\/(?:ko\/)?docs\/[^/]+\.md$/.test(path)) {
    path = path.replace(/(?:\/index)?\.md$/, "/");
  }
  return { path, markdown };
}

export function markdownTarget(pathname: string): string | null {
  const clean = pathname.replace(/\/+$/, "") || "/";
  if (clean === "/") return "/llms.txt";
  if (clean === "/ko") return "/ko/llms.txt";
  if (clean === "/docs") return "/docs/index.md";
  if (clean === "/ko/docs") return "/ko/docs/index.md";
  if (
    (clean.startsWith("/docs/") || clean.startsWith("/ko/docs/")) &&
    !clean.endsWith(".md") &&
    !clean.endsWith(".json")
  ) {
    return `${clean}.md`;
  }
  return null;
}

export function markdownNotFound(pathname: string): string {
  const isKo = pathname.startsWith("/ko/");
  return isKo
    ? `# 문서를 찾을 수 없습니다\n\n요청한 경로 \`${pathname}\`의 마크다운 문서가 없습니다.\n\n- 전체 색인: https://spkaloud.stdy.blog/ko/llms.txt\n- 영문 색인: https://spkaloud.stdy.blog/llms.txt\n- CLI 매니페스트: https://spkaloud.stdy.blog/docs/cli.json\n- 에이전트 스킬: https://spkaloud.stdy.blog/SKILL.md\n`
    : `# Document not found\n\nNo Markdown document exists at \`${pathname}\`.\n\n- Full map: https://spkaloud.stdy.blog/llms.txt\n- Korean map: https://spkaloud.stdy.blog/ko/llms.txt\n- CLI manifest: https://spkaloud.stdy.blog/docs/cli.json\n- Portable skill: https://spkaloud.stdy.blog/SKILL.md\n`;
}
