import { render } from "svelte/server";
import type { Component } from "svelte";
import type { Locale } from "./content/i18n.ts";
import Theater from "./components/Theater.svelte";
import LoopShowcase from "./components/LoopShowcase.svelte";
import TimelineExplorer from "./components/TimelineExplorer.svelte";
import HostStateSim from "./components/HostStateSim.svelte";
import DevTabs from "./components/DevTabs.svelte";

export type IslandName = "theater" | "loop" | "timeline" | "host" | "devtabs";

const ISLANDS: Record<IslandName, Component<{ lang: Locale }>> = {
  theater: Theater,
  loop: LoopShowcase,
  timeline: TimelineExplorer,
  host: HostStateSim,
  devtabs: DevTabs,
};

export function renderIsland(name: IslandName, lang: Locale): string {
  return render(ISLANDS[name], { props: { lang } }).body;
}
