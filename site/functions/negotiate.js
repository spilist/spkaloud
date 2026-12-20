export function wantsMarkdown(acceptHeader = "") {
  const lower = String(acceptHeader).toLowerCase();
  if (lower.includes("text/markdown")) return true;
  if (lower.includes("text/plain") && !lower.includes("text/html")) return true;
  return false;
}

export function markdownTarget(pathname) {
  const clean = pathname.replace(/\/+$/, "") || "/";
  if (clean === "/") return "/llms.txt";
  if (clean === "/ko") return "/ko/llms.txt";
  if (clean === "/docs") return "/docs/index.md";
  if (clean === "/ko/docs") return "/ko/docs/index.md";
  if ((clean.startsWith("/docs/") || clean.startsWith("/ko/docs/")) && !clean.endsWith(".md") && !clean.endsWith(".json")) {
    return `${clean}.md`;
  }
  return null;
}

export function markdownNotFound(pathname) {
  const isKo = pathname.startsWith("/ko/");
  return isKo
    ? `# 문서를 찾을 수 없습니다\n\n요청한 경로 \`${pathname}\`의 마크다운 문서가 없습니다.\n\n- 전체 색인: https://spkaloud.stdy.blog/ko/llms.txt\n- 영문 색인: https://spkaloud.stdy.blog/llms.txt\n- CLI 매니페스트: https://spkaloud.stdy.blog/docs/cli.json\n- 에이전트 스킬: https://spkaloud.stdy.blog/SKILL.md\n`
    : `# Document not found\n\nNo Markdown document exists at \`${pathname}\`.\n\n- Full map: https://spkaloud.stdy.blog/llms.txt\n- Korean map: https://spkaloud.stdy.blog/ko/llms.txt\n- CLI manifest: https://spkaloud.stdy.blog/docs/cli.json\n- Portable skill: https://spkaloud.stdy.blog/SKILL.md\n`;
}
