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
