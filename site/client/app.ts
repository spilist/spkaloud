const root = document.documentElement;
try {
  const theme = localStorage.getItem("spka-theme");
  if (theme === "light" || theme === "dark") root.dataset.theme = theme;
} catch {}

const themeBtn = document.querySelector<HTMLButtonElement>("[data-theme-toggle]");
if (themeBtn) {
  themeBtn.addEventListener("click", () => {
    const darkMedia = window.matchMedia("(prefers-color-scheme: dark)").matches;
    const current = root.getAttribute("data-theme") || (darkMedia ? "dark" : "light");
    const next = current === "dark" ? "light" : "dark";
    root.setAttribute("data-theme", next);
    try { localStorage.setItem("spka-theme", next); } catch {}
  });
}

document.querySelectorAll<HTMLAnchorElement>("[data-lang-link]").forEach((link) => {
  link.addEventListener("click", () => {
    if (window.location.hash && !link.href.includes("#")) {
      const href = link.getAttribute("href");
      if (href) link.href = href + window.location.hash;
    }
  });
});

function feedback(button: HTMLElement, message: string) {
  const original = button.dataset.original ??= button.textContent || "";
  clearTimeout(Number(button.dataset.reset));
  button.textContent = message;
  button.dataset.reset = String(window.setTimeout(() => { button.textContent = original; }, 1800));
}

async function copyText(text: string, button: HTMLElement) {
  await navigator.clipboard.writeText(text);
  feedback(button, button.dataset.copied!);
}

document.querySelectorAll<HTMLButtonElement>("[data-copy-code]").forEach((button) => {
  button.addEventListener("click", async () => {
    const code = button.closest(".code-block-wrap")?.querySelector("code");
    if (!code?.textContent) return;
    try {
      await copyText(code.textContent, button);
    } catch {
      window.getSelection()?.selectAllChildren(code);
      feedback(button, root.lang === "ko" ? "선택한 내용을 복사하세요" : "Copy the selection");
    }
  });
});

document.querySelectorAll<HTMLElement>("[data-copy-url]").forEach((btn) => {
  btn.addEventListener("click", async () => {
    const url = btn.getAttribute("data-copy-url");
    if (!url) return;
    try {
      const res = await fetch(url, { headers: { Accept: "text/markdown" } });
      if (!res.ok) throw new Error(String(res.status));
      await copyText(await res.text(), btn);
    } catch {
      window.location.href = url;
    }
  });
});

const walkthrough = document.querySelector("[data-loop-showcase]");
const player = walkthrough?.querySelector<HTMLVideoElement>("[data-loop-video-el]");
if (walkthrough && player) {
  const chapters = walkthrough.querySelectorAll<HTMLAnchorElement>("[data-loop-row]");
  const instructions = walkthrough.querySelectorAll<HTMLElement>("[data-instructions]");
  chapters.forEach((chapter, index) => {
    chapter.addEventListener("click", (event) => {
      if (event.metaKey || event.ctrlKey || event.altKey || event.shiftKey || event.button !== 0) return;
      event.preventDefault();
      if (chapter.ariaCurrent === "step") return;
      chapters.forEach((row) => row.removeAttribute("aria-current"));
      chapter.ariaCurrent = "step";
      instructions.forEach((item, i) => { item.hidden = i !== index; });
      player.pause();
      player.poster = chapter.dataset.poster!;
      player.src = chapter.href;
      player.ariaLabel = chapter.textContent;
    });
  });
}

if (document.querySelector("[data-island]")) {
  void import("./islands.ts");
}

const filterInput = document.querySelector<HTMLInputElement>("[data-docs-filter]");
if (filterInput) {
  const empty = document.querySelector<HTMLElement>("[data-no-matches]")!;
  const groups = [...document.querySelectorAll<HTMLElement>(".docs-nav-group")].map((group) => ({
    group,
    items: [...group.querySelectorAll<HTMLElement>("[data-docs-nav-item]")],
    open: group.hasAttribute("open"),
  }));
  let filtering = false;
  filterInput.addEventListener("input", () => {
    const q = filterInput.value.trim().toLowerCase();
    for (const item of groups) {
      const { group, items } = item;
      for (const link of items) {
        const text = `${link.textContent} ${link.dataset.keywords}`.toLowerCase();
        link.hidden = !text.includes(q);
      }
      group.hidden = items.every((link) => link.hidden);
      if (group instanceof HTMLDetailsElement) {
        if (!filtering) item.open = group.open;
        group.open = q ? !group.hidden : item.open;
      }
    }
    empty.hidden = groups.some(({ group }) => !group.hidden);
    filtering = Boolean(q);
  });
}

root.classList.add("interactive");
