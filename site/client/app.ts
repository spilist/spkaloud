import { hydrate, type Component } from "svelte";
import type { Locale } from "../content/i18n.ts";
import type { IslandName } from "../ssr.ts";
import Theater from "../components/Theater.svelte";
import LoopShowcase from "../components/LoopShowcase.svelte";
import BoundarySwitchboard from "../components/BoundarySwitchboard.svelte";
import TimelineExplorer from "../components/TimelineExplorer.svelte";
import HostStateSim from "../components/HostStateSim.svelte";

const ISLANDS: Record<IslandName, Component<{ lang: Locale }>> = {
  theater: Theater,
  loop: LoopShowcase,
  switchboard: BoundarySwitchboard,
  timeline: TimelineExplorer,
  host: HostStateSim,
};

const root = document.documentElement;
const savedTheme = localStorage.getItem("spka-theme");
if (savedTheme === "light" || savedTheme === "dark") {
  root.setAttribute("data-theme", savedTheme);
}

const themeBtn = document.querySelector<HTMLButtonElement>("[data-theme-toggle]");
if (themeBtn) {
  themeBtn.addEventListener("click", () => {
    const darkMedia = window.matchMedia("(prefers-color-scheme: dark)").matches;
    const current = root.getAttribute("data-theme") || (darkMedia ? "dark" : "light");
    const next = current === "dark" ? "light" : "dark";
    root.setAttribute("data-theme", next);
    localStorage.setItem("spka-theme", next);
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

async function copyText(text: string, button: HTMLElement) {
  try {
    await navigator.clipboard.writeText(text);
    const original = button.textContent;
    button.textContent = button.getAttribute("data-copied") || "Copied";
    setTimeout(() => {
      button.textContent = original;
    }, 1400);
  } catch {
    window.prompt("Copy:", text);
  }
}

document.querySelectorAll<HTMLElement>("[data-copy-text]").forEach((btn) => {
  btn.addEventListener("click", () => {
    copyText(btn.getAttribute("data-copy-text") || "", btn);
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

document.querySelectorAll<HTMLElement>("[data-island]").forEach((target) => {
  const name = target.getAttribute("data-island") as IslandName | null;
  const lang: Locale = target.getAttribute("data-lang") === "ko" ? "ko" : "en";
  if (name && name in ISLANDS) {
    hydrate(ISLANDS[name], { target, props: { lang } });
  }
});

const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
const journeyVideos = [...document.querySelectorAll<HTMLVideoElement>("[data-journey-video]")];
if (journeyVideos.length && !reduceMotion && "IntersectionObserver" in window) {
  const observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        const video = entry.target as HTMLVideoElement;
        if (entry.isIntersecting && entry.intersectionRatio >= 0.35) {
          video.play().catch(() => {});
        } else {
          video.pause();
        }
      }
    },
    { threshold: [0, 0.35] }
  );
  journeyVideos.forEach((v) => observer.observe(v));
}

document.querySelectorAll<HTMLElement>("[data-tabs]").forEach((container) => {
  const buttons = [...container.querySelectorAll<HTMLButtonElement>('[role="tab"]')];
  const panels = [...container.querySelectorAll<HTMLElement>('[role="tabpanel"]')];
  const activate = (id: string | null) => {
    buttons.forEach((b) => {
      b.setAttribute("aria-selected", b.getAttribute("aria-controls") === id ? "true" : "false");
    });
    panels.forEach((p) => {
      p.hidden = p.id !== id;
    });
  };
  buttons.forEach((b) => {
    b.addEventListener("click", () => activate(b.getAttribute("aria-controls")));
  });
});

const filterInput = document.querySelector<HTMLInputElement>("[data-docs-filter]");
if (filterInput) {
  const items = [...document.querySelectorAll<HTMLElement>("[data-docs-nav-item]")];
  filterInput.addEventListener("input", () => {
    const q = filterInput.value.trim().toLowerCase();
    items.forEach((li) => {
      const text = (li.textContent || "").toLowerCase();
      const keywords = (li.getAttribute("data-keywords") || "").toLowerCase();
      li.hidden = Boolean(q) && !text.includes(q) && !keywords.includes(q);
    });
  });
}
