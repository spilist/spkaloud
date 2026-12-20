import { UI, type Locale } from "./i18n.ts";
import type { IslandName } from "../ssr.ts";

export type IslandRenderer = (name: IslandName, lang: Locale) => string;

export function renderVisual(name: string, lang: Locale, renderIsland: IslandRenderer): string {
  switch (name) {
    case "guide-video":
    case "annotate-video":
    case "share-video": {
      const file = name.slice(0, -"-video".length);
      const step = UI[lang].journey.steps.find((item) => item.video === `/media/${file}-${lang}.mp4`);
      if (!step) throw new Error(`Missing video: ${name}`);
      return `<video class="doc-video" muted playsinline controls preload="none" aria-label="${step.name}" poster="${step.poster}" src="${step.video}"></video>`;
    }
    case "developer-examples":
      return renderIsland("devtabs", lang);
    case "explorable-timeline":
      return renderIsland("timeline", lang);
    case "explorable-host-state":
      return renderIsland("host", lang);
    default:
      throw new Error(`Unknown document visual: ${name}`);
  }
}
