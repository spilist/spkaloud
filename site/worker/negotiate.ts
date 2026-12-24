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

export function wantsMarkdown(acceptHeader: string | undefined = ""): boolean {
  const mdQ = mediaQuality(acceptHeader, "text/markdown");
  const htmlQ = mediaQuality(acceptHeader, "text/html");
  const plainQ = mediaQuality(acceptHeader, "text/plain");
  if (mdQ > 0 && mdQ >= Math.max(0, htmlQ)) return true;
  if (plainQ > 0 && htmlQ <= 0) return true;
  return false;
}

export const indexRoutes: Record<string, string> = {
  "/index.md": "/",
  "/ko.md": "/ko/",
  "/docs.md": "/docs/",
  "/ko/docs.md": "/ko/docs/",
};

export function pagePath(pathname: string): string {
  return pathname.endsWith("/.md") ? pathname.slice(0, -3) : indexRoutes[pathname] ?? pathname;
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
