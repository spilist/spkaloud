<script lang="ts">
  import { position } from "../content/position.ts";
  import type { Locale } from "../content/i18n.ts";

  let { lang }: { lang: Locale } = $props();
  const ko = $derived(lang === "ko");
  const frames = $derived([
    { ms: 1708, note: ko ? "미리보기 18장" : "Preview on slide 18" },
    { ms: 1958, note: ko ? "미리보기 닫기" : "Close preview" },
    { ms: 2000, note: ko ? "첫 장으로 이동" : "Jump to slide 1" },
    { ms: 2300, note: ko ? "편집기에서 1장 선택됨" : "Slide 1 selected in editor" },
  ]);

  const clipStart = 1550;
  const clipEnd = 2600;
  const current = $derived(frames[1]);
</script>

<section class="explorable" data-island="timeline" data-explorable-timeline aria-label={ko ? "구간을 저장하면 시각이 어떻게 바뀌나요?" : "Find the same frame in a clip"}>
  <div class="explorable-head">
    <strong>{ko ? "저장한 영상에서 같은 장면 찾기" : "Find the same moment in a clip"}</strong>
  </div>
  <div class="example-grid">
    <figure>
      <img src={`/demo/compare/before/${current.ms}.png`} alt={current.note} />
      <figcaption aria-live="polite" data-et-frame-tag>{position(current.ms)} · {current.note}</figcaption>
    </figure>
    <div>
      <fieldset>
        <legend>{ko ? "원본에서 볼 시점" : "Position in original"}</legend>
        {#each frames as frame}
          <button
            type="button"
            class="seek-btn"
            aria-pressed={current === frame}
            data-et-jump={frame.ms}
            data-frame={`/demo/compare/before/${frame.ms}.png`}
            data-note={frame.note}
          >{position(frame.ms)}</button>
        {/each}
      </fieldset>
      <label for="et-clip-range">
        {ko ? "저장할 구간" : "Clip range"}
        <span><span data-start>{position(clipStart)}</span> – {position(clipEnd)}</span>
      </label>
      <input
        id="et-clip-range" type="range" min="0" max="2500" step="10"
        value={clipStart} data-et-clip-slider
        aria-label={ko ? "저장할 구간 시작" : "Clip start"}
        aria-valuetext={position(clipStart)}
      />
      <output data-et-rebase for="et-clip-range">
        <span data-inside>{ko ? "저장한 영상의 시점" : "Position in clip"} <strong>{position(current.ms - clipStart)}</strong></span>
        <span data-outside hidden>{ko ? "이 장면은 선택 구간보다 앞에 있습니다." : "This moment is before the start of the clip."}</span>
      </output>
    </div>
  </div>
</section>

<style>
  .example-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 1rem; }
  figure, fieldset { margin: 0; }
  img { width: 100%; aspect-ratio: 16/9; border-radius: var(--radius-sm); border: 1px solid var(--border); }
  figcaption { padding-top: .45rem; color: var(--ink-secondary); font-size: .88rem; }
  fieldset { border: 0; padding: 0 0 .85rem; min-width: 0; }
  legend, label { font-weight: 550; padding: 0; }
  button { margin: .3rem .25rem 0 0; }
  button[aria-pressed="true"] { background: var(--ink); color: var(--bg); }
  label, output { display: block; }
  label > span { display: block; font-weight: 400; }
  input { width: 100%; margin: .5rem 0; accent-color: var(--ink); }
  section { font-variant-numeric: tabular-nums; font-size: .9rem; }
  @media (max-width: 1150px) {
    .example-grid { grid-template-columns: minmax(0, 1fr); }
  }
</style>
