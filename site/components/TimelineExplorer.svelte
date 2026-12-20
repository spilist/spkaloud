<script lang="ts">
  import type { Locale } from "../content/i18n.ts";

  let { lang }: { lang: Locale } = $props();
  const ko = $derived(lang === "ko");

  const frames = $derived([
    { ms: 1708, file: "1708.png", note: ko ? "미리보기 18 / 24 (닫기 전)" : "preview 18 / 24 (before close)" },
    { ms: 1958, file: "1958.png", note: "closePreview" },
    { ms: 2000, file: "2000.png", note: ko ? "전환 경계 (18 / 24)" : "transition edge (18 / 24)" },
    { ms: 2300, file: "2300.png", note: ko ? "버그 결과 (01 / 24로 튕김)" : "bug outcome (jumped to 01 / 24)" },
  ]);

  let inspectMs = $state(1958);
  let clipStart = $state(1550);
  const clipEnd = 2000;

  const nearest = $derived.by(() => {
    let best = frames[0];
    for (const f of frames) {
      if (Math.abs(f.ms - inspectMs) < Math.abs(best.ms - inspectMs)) best = f;
    }
    return best;
  });

  const aroundLo = $derived(Math.max(0, inspectMs - 1500));
  const aroundHi = $derived(Math.min(5000, inspectMs + 1500));
  const rebased = $derived(1958 - clipStart);
  const rebaseLine = $derived(
    ko
      ? `closePreview: 1958 − ${clipStart} = ${rebased} ms · editor(2121 ms): 제외 (≥ 2000)`
      : `closePreview: 1958 − ${clipStart} = ${rebased} ms · editor(2121 ms): excluded (≥ 2000)`
  );
</script>

<section class="explorable" data-explorable-timeline aria-label={ko ? "인터랙티브 타임라인 탐색기" : "Explorable timeline inspector"}>
  <div class="explorable-head">
    <strong>{ko ? "직접 움직여 보기 · 타임라인, around 구간, clip 0ms 재정렬" : "Explore directly · Timeline, around window & clip rebasing"}</strong>
    <span class="mono explorable-sub">docs/sample · 5,000 ms</span>
  </div>

  <div class="explorable-grid">
    <div class="explorable-frame-col">
      <img
        class="explorable-img"
        src={`/demo/compare/before/${nearest.file}`}
        alt={ko ? "선택한 시점의 실제 추출 프레임" : "Extracted frame at selected timestamp"}
      />
      <div class="explorable-readout mono">
        <span>{inspectMs} ms · {nearest.note}</span>
        <span data-et-frame-tag>{nearest.file}</span>
      </div>
    </div>

    <div class="explorable-ctrl-col">
      <label class="slider-label" for="et-inspect-range">
        <span>{ko ? "관찰 시각 (around)" : "Inspect time (around)"}</span>
        <strong class="mono">{inspectMs} ms</strong>
      </label>
      <input id="et-inspect-range" type="range" min="0" max="4999" step="1" bind:value={inspectMs} data-et-slider />

      <div class="et-presets">
        <button type="button" class={["seek-btn", inspectMs === 1708 && "is-active"]} data-et-jump="1708" onclick={() => (inspectMs = 1708)}>1708 ms</button>
        <button type="button" class={["seek-btn", inspectMs === 1958 && "is-active"]} data-et-jump="1958" onclick={() => (inspectMs = 1958)}>1958 ms · closePreview</button>
        <button type="button" class={["seek-btn", inspectMs === 2000 && "is-active"]} data-et-jump="2000" onclick={() => (inspectMs = 2000)}>2000 ms</button>
        <button type="button" class={["seek-btn", inspectMs === 2300 && "is-active"]} data-et-jump="2300" onclick={() => (inspectMs = 2300)}>2300 ms · bug</button>
      </div>

      <svg class="et-svg" viewBox="0 0 500 62" role="img" aria-label={ko ? "5초 타임라인과 around·clip 구간" : "5-second timeline with around and clip intervals"}>
        <rect x="0" y="22" width="500" height="10" rx="5" fill="var(--chrome)" />
        <rect x={(aroundLo / 10).toFixed(1)} y="22" width={((aroundHi - aroundLo) / 10).toFixed(1)} height="10" rx="5" fill="var(--blue)" opacity="0.32" />
        <rect x={(clipStart / 10).toFixed(1)} y="36" width={((clipEnd - clipStart) / 10).toFixed(1)} height="6" rx="3" fill="var(--amber)" />
        <line x1="3" y1="16" x2="3" y2="38" stroke="var(--ink-muted)" stroke-width="1.5" />
        <line x1="196" y1="14" x2="196" y2="40" stroke="var(--red)" stroke-width="2" />
        <line x1="212" y1="16" x2="212" y2="38" stroke="var(--red)" stroke-width="1.5" stroke-dasharray="2 2" />
        <circle cx={(inspectMs / 10).toFixed(1)} cy="27" r="5.5" fill="var(--blue)" />
        <text x="0" y="11" font-size="10.5" fill="var(--ink-muted)" font-family="ui-monospace, monospace">0s</text>
        <text x="196" y="11" font-size="10.5" fill="var(--red)" font-family="ui-monospace, monospace" text-anchor="middle">1.958s</text>
        <text x="500" y="11" font-size="10.5" fill="var(--ink-muted)" font-family="ui-monospace, monospace" text-anchor="end">5.0s</text>
        <text x="0" y="57" font-size="10.5" fill="var(--blue)" font-family="ui-monospace, monospace" data-et-around-text>{`around [${aroundLo}, ${aroundHi})`}</text>
        <text x="500" y="57" font-size="10.5" fill="var(--amber)" font-family="ui-monospace, monospace" text-anchor="end">{`clip [${clipStart}, ${clipEnd})`}</text>
      </svg>

      <label class="slider-label" for="et-clip-range">
        <span>{ko ? "발췌 시작점 (spka clip START 2000)" : "Clip start (spka clip START 2000)"}</span>
        <strong class="mono">{clipStart} ms</strong>
      </label>
      <input id="et-clip-range" type="range" min="0" max="1950" step="10" bind:value={clipStart} data-et-clip-slider />
      <div class="et-output mono" data-et-rebase>{rebaseLine}</div>
    </div>
  </div>
</section>

<style>
  .explorable-sub { font-size: 0.78rem; color: var(--ink-muted); }
  .explorable-grid {
    display: grid;
    grid-template-columns: minmax(0, 1.05fr) minmax(0, 1.15fr);
    gap: 1.15rem;
    align-items: start;
  }
  .explorable-frame-col { display: flex; flex-direction: column; gap: 0.45rem; }
  .explorable-img { width: 100%; border-radius: 8px; border: 1px solid var(--border); background: #000; }
  .explorable-readout { display: flex; justify-content: space-between; gap: 0.5rem; font-size: 0.76rem; color: var(--ink-secondary); }
  .explorable-ctrl-col { display: flex; flex-direction: column; gap: 0.55rem; min-width: 0; }
  .slider-label { display: flex; justify-content: space-between; align-items: baseline; gap: 0.5rem; font-size: 0.82rem; color: var(--ink-secondary); }
  input[type="range"] { width: 100%; accent-color: var(--blue); cursor: pointer; }
  .et-presets { display: flex; flex-wrap: wrap; gap: 0.35rem; }
  .et-svg { width: 100%; height: auto; display: block; margin: 0.15rem 0; }
  .et-output {
    font-size: 0.78rem;
    padding: 0.5rem 0.65rem;
    border-radius: 7px;
    background: var(--surface);
    border: 1px solid var(--border);
    color: var(--ink);
    overflow-x: auto;
  }
  @media (max-width: 860px) {
    .explorable-grid { grid-template-columns: minmax(0, 1fr); }
  }
</style>
