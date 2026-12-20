<script lang="ts">
  import { UI, type Locale } from "../content/i18n.ts";

  let { lang }: { lang: Locale } = $props();
  const steps = $derived(UI[lang].journey.steps);
</script>

<div class="guide" data-loop-showcase>
  <div class="chapters" role="group" aria-label={lang === "ko" ? "사용법 영상 선택" : "Choose a walkthrough"}>
    {#each steps as step, i}
      <a data-loop-row data-poster={step.poster} href={step.video} aria-current={i === 0 ? "step" : undefined}>{step.name}</a>
    {/each}
  </div>
  <div class="player">
    <video
      aria-label={steps[0].name}
      data-loop-video-el
      src={steps[0].video}
      poster={steps[0].poster}
      preload="none"
      muted playsinline controls
    ></video>
  </div>
  <div class="how" aria-live="polite">
    {#each steps as step, i}
      <div data-instructions hidden={i !== 0}>
        <p>{step.instruction}</p>
        <a href={step.docHref}>{step.docLabel} <span aria-hidden="true">→</span></a>
      </div>
    {/each}
  </div>
</div>

<style>
  .guide { display: grid; grid-template-columns: minmax(14rem, 1fr) minmax(0, 2fr); gap: 1rem 2.5rem; align-items: start; }
  .chapters { display: grid; align-self: end; border-top: 1px solid var(--border); }
  .chapters a {
    display: block;
    width: 100%;
    background: transparent;
    color: var(--ink-secondary);
    border: 0;
    border-bottom: 1px solid var(--border);
    font: inherit;
    font-weight: 550;
    text-align: left;
    padding: .72rem .8rem;
    cursor: pointer;
  }
  .chapters a:hover { background: var(--chrome); text-decoration: none; }
  .chapters [aria-current] { color: var(--ink); box-shadow: inset 3px 0 0 var(--ink); background: var(--surface); font-weight: 700; }
  .player { align-self: center; grid-column: 2; grid-row: 1/3; }
  video { display: block; width: 100%; aspect-ratio: 16/9; border: 1px solid var(--border); border-radius: var(--radius-md); background: var(--surface-subtle); }
  .how p { margin: 0 0 .5rem; }
  .how { font-size: .96rem; min-height: 7.6rem; }
  @media (max-width: 860px) {
    .guide { display: flex; flex-direction: column; gap: 1rem; }
    .chapters { display: flex; flex-wrap: wrap; gap: .4rem; align-self: start; border: 0; }
    .chapters a { width: auto; border-radius: .5rem; font-size: .87rem; padding: .58rem .7rem; border: 1px solid var(--border); }
    .chapters [aria-current] { background: var(--ink); color: var(--bg); box-shadow: none; }
    .player { width: 100%; }
    .how { min-height: 0; }
  }
</style>
