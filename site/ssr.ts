import { render } from "svelte/server";
import type { Component } from "svelte";
import type { Locale } from "./content/i18n.ts";
import Theater from "./components/Theater.svelte";
import LoopShowcase from "./components/LoopShowcase.svelte";
import BoundarySwitchboard from "./components/BoundarySwitchboard.svelte";
import TimelineExplorer from "./components/TimelineExplorer.svelte";
import HostStateSim from "./components/HostStateSim.svelte";
import DevTabs from "./components/DevTabs.svelte";

export type IslandName = "theater" | "loop" | "switchboard" | "timeline" | "host" | "devtabs";

const ISLANDS: Record<IslandName, Component<{ lang: Locale }>> = {
  theater: Theater,
  loop: LoopShowcase,
  switchboard: BoundarySwitchboard,
  timeline: TimelineExplorer,
  host: HostStateSim,
  devtabs: DevTabs,
};

export function renderIsland(name: IslandName, lang: Locale): string {
  const { body } = render(ISLANDS[name], { props: { lang } });
  return `<div data-island="${name}" data-lang="${lang}">${body}</div>`;
}
