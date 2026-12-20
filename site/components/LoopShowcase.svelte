<script lang="ts">
  import { UI, type Locale } from "../content/i18n.ts";

  let { lang }: { lang: Locale } = $props();
  const t = $derived(UI[lang]);
  const steps = $derived(t.journey.steps);

  let activeIdx = $state(0);
  let copied = $state(false);
  let videoEl = $state<HTMLVideoElement | undefined>(undefined);

  const current = $derived(steps[activeIdx] ?? steps[0]);

  function activate(idx: number) {
    if (idx === activeIdx) return;
    activeIdx = idx;
    queueMicrotask(() => {
      if (!videoEl) return;
      videoEl.load();
      if (!window.matchMedia("(prefers-reduced-motion: reduce)").matches) {
        videoEl.play().catch(() => {});
      }
    });
  }

  function handleRowClick(event: MouseEvent, idx: number) {
    if (window.innerWidth > 960 && idx !== activeIdx) {
      event.preventDefault();
      activate(idx);
    }
  }

  async function copyCommand() {
    try {
      await navigator.clipboard.writeText(current.cmd);
      copied = true;
      setTimeout(() => {
        copied = false;
      }, 1400);
    } catch {
      window.prompt("Copy:", current.cmd);
    }
  }
</script>

<div class="loop-grid" data-loop-showcase>
  <div class="loop-list">
    {#each steps as step, idx}
      <a
        class={["loop-row", idx === activeIdx && "is-active"]}
        href={step.docHref}
        data-loop-row
        onmouseenter={() => activate(idx)}
        onfocus={() => activate(idx)}
        onclick={(e) => handleRowClick(e, idx)}
      >
        <span class="loop-num">{step.num}</span>
        <span class="loop-name">{step.name}</span>
        <span class="loop-artifact">{step.artifact}</span>
        <span class="loop-go" aria-hidden="true">→</span>
      </a>
    {/each}
  </div>

  <div class="loop-stage">
    <div class="loop-cinema">
      <video
        bind:this={videoEl}
        data-journey-video
        data-loop-video-el
        muted
        loop
        playsinline
        controls
        preload="metadata"
        poster={current.poster}
      >
        <source src={current.video} type="video/mp4" />
      </video>
      <div class="loop-caption">
        <strong>{current.title}</strong>
        <span class="mono">{current.io}</span>
      </div>
      <div class="loop-bar">
        <div class="step-cmd">
          <code>$ {current.cmd}</code>
          <button type="button" class="copy-btn" onclick={copyCommand}>
            {copied ? t.copied : t.copy}
          </button>
        </div>
        <div class="step-actions">
          {#if current.liveDemoHref}
            <a class="btn btn-primary" href={current.liveDemoHref} target="_blank" rel="noopener">
              {current.liveDemoLabel}
            </a>
          {/if}
          <a class="btn" href={current.docHref}>{current.docLabel}</a>
        </div>
      </div>
    </div>
  </div>
</div>

<style>
  .loop-grid {
    display: grid;
    grid-template-columns: minmax(0, 0.92fr) minmax(0, 1.32fr);
    gap: 1.5rem 2.25rem;
    align-items: start;
  }
  .loop-list { display: flex; flex-direction: column; border-top: 1px solid var(--border-strong); }
  .loop-row {
    display: grid;
    grid-template-columns: 2.1rem minmax(0, 1fr) auto auto;
    align-items: baseline;
    gap: 0.65rem;
    padding: 0.95rem 0.7rem;
    border-bottom: 1px solid var(--border);
    border-left: 3px solid transparent;
    color: var(--ink);
    text-decoration: none;
  }
  .loop-row:hover,
  .loop-row.is-active {
    background-color: var(--surface);
    border-left-color: var(--red);
    text-decoration: none;
  }
  .loop-num { font-family: var(--font-mono); font-size: 0.78rem; font-weight: 700; color: var(--ink-muted); }
  .loop-row.is-active .loop-num { color: var(--red); }
  .loop-name { font-size: 0.98rem; font-weight: 640; color: var(--ink); }
  .loop-artifact { font-family: var(--font-mono); font-size: 0.76rem; color: var(--ink-muted); }
  .loop-go { color: var(--ink-muted); }
  .loop-row.is-active .loop-go { color: var(--ink); }
  .loop-cinema {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius-lg);
    padding: 1rem 1.1rem;
    box-shadow: var(--shadow-sm);
  }
  .loop-cinema video { width: 100%; border-radius: 10px; border: 1px solid var(--border); background: var(--chrome); }
  .loop-caption { display: flex; flex-direction: column; gap: 0.25rem; margin-top: 0.85rem; }
  .loop-caption strong { font-size: 0.96rem; color: var(--ink); }
  .loop-caption span { font-size: 0.79rem; color: var(--ink-muted); }
  .loop-bar {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 0.65rem;
    margin-top: 0.85rem;
    padding-top: 0.75rem;
    border-top: 1px solid var(--border);
  }
  @media (max-width: 1040px) {
    .loop-grid { grid-template-columns: minmax(0, 1fr); }
    .loop-stage { display: none; }
  }
  @media (max-width: 540px) {
    .loop-row { grid-template-columns: 2rem minmax(0, 1fr) auto; }
    .loop-artifact { display: none; }
  }
</style>
