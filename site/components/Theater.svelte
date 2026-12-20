<script lang="ts">
  import { UI, type Locale } from "../content/i18n.ts";

  type StageMode = "preview" | "bug" | "mark" | "after";
  type InspectorTab = "agent" | "compare" | "local";

  let { lang }: { lang: Locale } = $props();
  const th = $derived(UI[lang].hero.theater);

  let mode = $state<StageMode>("preview");
  let activeTab = $state<InspectorTab>("agent");

  const hudText = $derived(
    mode === "mark" ? th.hudMarked : mode === "after" ? th.hudAfter : th.hudLive
  );
  const hudGreen = $derived(mode === "mark" || mode === "after");
  const simMode = $derived(
    mode === "preview" ? "Preview" : mode === "mark" ? "Preview · 1.80s" : "Editor"
  );
  const showSidebar = $derived(mode === "bug" || mode === "after");
  const thumbs = $derived(
    mode === "after"
      ? [
          { label: "17", active: false },
          { label: "18", active: true },
          { label: "19", active: false },
        ]
      : [
          { label: "1", active: true },
          { label: "2", active: false },
          { label: "3", active: false },
        ]
  );
  const slideTitle = $derived(mode === "bug" ? "Getting started" : "User feedback");
  const slideNum = $derived(mode === "bug" ? "01 / 24" : "18 / 24");
  const captionText = $derived(
    mode === "mark" ? th.quoteMark : mode === "after" ? th.quoteAfter : th.quoteBug
  );
  const badge = $derived(
    mode === "bug"
      ? { tone: "is-red", text: th.badgeBug }
      : mode === "mark"
        ? { tone: "is-amber", text: th.badgeMark }
        : mode === "after"
          ? { tone: "is-green", text: th.badgeAfter }
          : null
  );

  function selectStep(next: "bug" | "mark" | "after") {
    mode = next;
    if (next === "after") activeTab = "compare";
  }

  function clickClose() {
    mode = mode === "mark" ? "after" : "bug";
    if (mode === "after") activeTab = "compare";
  }
</script>

<div class="theater" data-spka-theater data-state={mode}>
  <div class="th-main">
    <div class="th-topbar">
      <span class="th-hud mono" data-th-hud>
        <span class={["live-dot", hudGreen && "is-green"]} aria-hidden="true"></span>
        {hudText}
      </span>
      <span class="th-hint">{th.hint}</span>
    </div>

    <div class="th-stage">
      <div class="sim-app">
        <div class="sim-win-bar">
          <span class="sim-mode">{simMode}</span>
          <span class="sim-brand mono">spkaloud / SAMPLE</span>
          {#if mode === "preview" || mode === "mark"}
            <button
              type="button"
              class="sim-close"
              data-th-close
              title="Close preview (×)"
              aria-label="Close preview"
              onclick={clickClose}
            >×</button>
          {:else}
            <span></span>
          {/if}
        </div>
        <div class="sim-body">
          {#if showSidebar}
            <div class="sim-sidebar">
              {#each thumbs as thumb}
                <div class={["sim-thumb", thumb.active && "is-active"]}>{thumb.label}</div>
              {/each}
            </div>
          {/if}
          <div class="sim-slide">
            <div class="sim-slide-title">{slideTitle}</div>
            <div class={["sim-slide-bar", mode === "bug" && "is-red"]}></div>
            <div class={["sim-slide-num mono", mode === "bug" && "is-red"]} data-sim-num>{slideNum}</div>
          </div>
        </div>
        {#if mode === "mark"}
          <div class="sim-mark-box" data-sim-mark>
            <span class="sim-mark-note">{th.markNote}</span>
          </div>
        {/if}
        {#if badge}
          <div class="sim-badge mono {badge.tone}">{badge.text}</div>
        {/if}
      </div>
      <div class="th-caption">{captionText}</div>
    </div>

    <div class="th-controls" role="group" aria-label="Interactive walkthrough">
      <button
        type="button"
        class={["th-step-btn", (mode === "preview" || mode === "bug") && "is-active"]}
        data-th-step="bug"
        aria-pressed={mode === "preview" || mode === "bug"}
        onclick={() => selectStep("bug")}
      >{th.btnBug}</button>
      <button
        type="button"
        class={["th-step-btn", mode === "mark" && "is-active"]}
        data-th-step="mark"
        aria-pressed={mode === "mark"}
        onclick={() => selectStep("mark")}
      >{th.btnMark}</button>
      <button
        type="button"
        class={["th-step-btn", mode === "after" && "is-active"]}
        data-th-step="after"
        aria-pressed={mode === "after"}
        onclick={() => selectStep("after")}
      >{th.btnAfter}</button>
    </div>
  </div>

  <div class="th-inspector">
    <div class="th-tabs" role="tablist">
      <button
        type="button"
        class={["th-tab", activeTab === "agent" && "is-active"]}
        role="tab"
        aria-selected={activeTab === "agent"}
        data-th-tab="agent"
        onclick={() => (activeTab = "agent")}
      >{th.tabAgent}</button>
      <button
        type="button"
        class={["th-tab", activeTab === "compare" && "is-active"]}
        role="tab"
        aria-selected={activeTab === "compare"}
        data-th-tab="compare"
        onclick={() => (activeTab = "compare")}
      >{th.tabCompare}</button>
      <button
        type="button"
        class={["th-tab", activeTab === "local" && "is-active"]}
        role="tab"
        aria-selected={activeTab === "local"}
        data-th-tab="local"
        onclick={() => (activeTab = "local")}
      >{th.tabLocal}</button>
    </div>

    <div class="th-pane" data-th-pane="agent" hidden={activeTab !== "agent"}>
      <div class="th-bubble">
        <span class="th-role mono">{th.agentUserLabel}</span>
        <p>{th.agentUserPrompt}</p>
      </div>
      <div class="th-bubble is-agent">
        <span class="th-role mono">{th.agentReplyLabel}</span>
        <code class="th-cmd">$ {th.agentCmd}</code>
        <p>{th.agentReply}</p>
      </div>
      <a class="th-link" href="/demo/compare/comparison.html" target="_blank" rel="noopener">{th.openCompare}</a>
    </div>

    <div class="th-pane" data-th-pane="compare" hidden={activeTab !== "compare"}>
      <figure class="th-cmp is-bug">
        <div class="th-cmp-head"><span>{th.beforeTag}</span><strong class="mono">{th.beforeBadge}</strong></div>
        <img src="/demo/compare/before/2300.png" alt={th.beforeTag} />
      </figure>
      <figure class="th-cmp is-fixed">
        <div class="th-cmp-head"><span>{th.afterTag}</span><strong class="mono">{th.afterBadge}</strong></div>
        <img src="/demo/compare/after/1800.png" alt={th.afterTag} />
      </figure>
      <a class="th-link" href="/demo/compare/comparison.html" target="_blank" rel="noopener">{th.openCompare}</a>
    </div>

    <div class="th-pane" data-th-pane="local" hidden={activeTab !== "local"}>
      <div class="th-local-pill mono">{th.localStatus}</div>
      <ul class="th-local-list">
        {#each th.localItems as item}
          <li>{item}</li>
        {/each}
      </ul>
      <a class="th-link" href="#boundaries">{th.boundariesLink}</a>
    </div>
  </div>
</div>

<style>
  .theater {
    display: grid;
    grid-template-columns: minmax(0, 1.48fr) minmax(300px, 1fr);
    background: #141820;
    color: #edf1f7;
    border-radius: var(--radius-lg);
    border: 1px solid #252c39;
    overflow: hidden;
    box-shadow: 0 18px 46px rgba(15, 20, 30, 0.16);
  }
  .th-main {
    display: flex;
    flex-direction: column;
    border-right: 1px solid rgba(255, 255, 255, 0.09);
    min-width: 0;
  }
  .th-topbar {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    justify-content: space-between;
    gap: 0.45rem 0.9rem;
    padding: 0.68rem 1rem;
    background: #0e1117;
    border-bottom: 1px solid rgba(255, 255, 255, 0.08);
    font-size: 0.78rem;
  }
  .th-hud {
    display: inline-flex;
    align-items: center;
    gap: 0.48rem;
    color: #f3f6fb;
    font-weight: 650;
  }
  .th-hint { color: #9ba5b8; font-size: 0.78rem; }
  .th-stage {
    padding: 1.15rem 1.2rem 1rem;
    display: flex;
    flex-direction: column;
    gap: 0.85rem;
    flex: 1;
    background: radial-gradient(110% 100% at 15% 10%, #1d2432 0%, #141820 65%, #0f1218 100%);
  }
  .sim-app {
    position: relative;
    background: #f5f7fb;
    color: #121418;
    border-radius: 11px;
    border: 1px solid rgba(255, 255, 255, 0.16);
    overflow: hidden;
    box-shadow: 0 10px 28px rgba(0, 0, 0, 0.32);
  }
  .sim-win-bar {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 0.55rem 0.85rem;
    background: #ffffff;
    border-bottom: 1px solid #dfe3ec;
    font-size: 0.82rem;
  }
  .sim-mode { font-weight: 700; color: #121418; }
  .sim-brand { font-size: 0.72rem; color: #757e8f; letter-spacing: 0.04em; }
  .sim-close {
    width: 28px;
    height: 24px;
    border-radius: 6px;
    border: 1.5px solid #c9362c;
    background: rgba(201, 54, 44, 0.12);
    color: #c9362c;
    font-size: 1rem;
    font-weight: 700;
    line-height: 1;
    cursor: pointer;
    display: inline-flex;
    align-items: center;
    justify-content: center;
  }
  .sim-close:hover { background: #c9362c; color: #ffffff; }
  .sim-body {
    display: flex;
    gap: 0.85rem;
    padding: 1rem 1.1rem 1.25rem;
    min-height: 205px;
    align-items: stretch;
  }
  .sim-sidebar {
    width: 82px;
    flex: none;
    display: flex;
    flex-direction: column;
    gap: 0.45rem;
  }
  .sim-thumb {
    flex: 1;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 7px;
    background: #ffffff;
    border: 1px solid #d9dee8;
    font-weight: 700;
    font-size: 0.88rem;
    color: #4a5260;
  }
  .sim-thumb.is-active { background: #1668e3; border-color: #1668e3; color: #ffffff; }
  .sim-slide {
    flex: 1;
    background: #ffffff;
    border: 1px solid #dfe3ec;
    border-radius: 10px;
    padding: 1.35rem 1.45rem;
    display: flex;
    flex-direction: column;
    justify-content: space-between;
  }
  .sim-slide-title { font-size: 1.45rem; font-weight: 750; letter-spacing: -0.025em; color: #121418; }
  .sim-slide-bar { width: 44px; height: 4px; border-radius: 2px; background: #1668e3; margin: 0.45rem 0 1rem; }
  .sim-slide-bar.is-red { background: #c9362c; }
  .sim-slide-num { font-size: 1.55rem; font-weight: 750; color: #1668e3; }
  .sim-slide-num.is-red { color: #c9362c; }
  .sim-mark-box {
    position: absolute;
    top: 4px;
    right: 6px;
    width: 118px;
    height: 52px;
    border: 2.5px solid #e08312;
    background: rgba(224, 131, 18, 0.16);
    border-radius: 8px;
    pointer-events: none;
  }
  .sim-mark-note {
    position: absolute;
    top: 56px;
    right: 0;
    white-space: nowrap;
    background: #141820;
    color: #f6d38b;
    border: 1px solid #e08312;
    border-radius: 6px;
    padding: 0.28rem 0.55rem;
    font-size: 0.74rem;
    font-weight: 600;
    box-shadow: 0 6px 16px rgba(0, 0, 0, 0.25);
  }
  .sim-badge {
    position: absolute;
    left: 12px;
    bottom: 10px;
    padding: 0.24rem 0.58rem;
    border-radius: 6px;
    font-size: 0.73rem;
    font-weight: 700;
  }
  .sim-badge.is-red { background: #c9362c; color: #fff; }
  .sim-badge.is-amber { background: #c76b06; color: #fff; }
  .sim-badge.is-green { background: #198245; color: #fff; }
  .th-caption {
    padding: 0.6rem 0.8rem;
    border-radius: 8px;
    background: rgba(255, 255, 255, 0.06);
    border-left: 3px solid #e5534b;
    font-size: 0.86rem;
    color: #eef2f8;
    line-height: 1.45;
  }
  .th-controls {
    display: flex;
    flex-wrap: wrap;
    gap: 0.45rem;
    padding: 0.72rem 1rem;
    background: #0e1117;
    border-top: 1px solid rgba(255, 255, 255, 0.08);
  }
  .th-step-btn {
    padding: 0.44rem 0.78rem;
    border-radius: 7px;
    border: 1px solid rgba(255, 255, 255, 0.16);
    background: transparent;
    color: #d3dbe8;
    font-size: 0.8rem;
    font-weight: 600;
    cursor: pointer;
  }
  .th-step-btn:hover { border-color: rgba(255, 255, 255, 0.4); color: #fff; }
  .th-step-btn.is-active { background: #edf1f7; border-color: #edf1f7; color: #121418; }
  .th-inspector { display: flex; flex-direction: column; background: #10141b; min-width: 0; }
  .th-tabs {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    border-bottom: 1px solid rgba(255, 255, 255, 0.09);
  }
  .th-tab {
    appearance: none;
    border: 0;
    border-bottom: 2px solid transparent;
    background: transparent;
    color: #9ba5b8;
    font-size: 0.8rem;
    font-weight: 600;
    padding: 0.78rem 0.4rem;
    cursor: pointer;
  }
  .th-tab:hover { color: #ffffff; }
  .th-tab.is-active { color: #ffffff; border-bottom-color: #e5534b; }
  .th-pane { padding: 1rem; display: flex; flex-direction: column; gap: 0.75rem; flex: 1; }
  .th-bubble {
    padding: 0.7rem 0.82rem;
    border-radius: 9px;
    background: rgba(255, 255, 255, 0.05);
    border: 1px solid rgba(255, 255, 255, 0.09);
    display: flex;
    flex-direction: column;
    gap: 0.35rem;
  }
  .th-bubble.is-agent { background: rgba(82, 148, 255, 0.11); border-color: rgba(82, 148, 255, 0.3); }
  .th-role { font-size: 0.7rem; font-weight: 700; color: #9ba5b8; }
  .th-bubble.is-agent .th-role { color: #7cb0ff; }
  .th-bubble p { margin: 0; font-size: 0.83rem; line-height: 1.48; color: #e8edf5; }
  .th-cmd {
    display: inline-block;
    width: fit-content;
    max-width: 100%;
    background: #090b0f;
    color: #eef2f8;
    padding: 0.24rem 0.5rem;
    border-radius: 5px;
    font-size: 0.75rem;
  }
  .th-cmp {
    margin: 0;
    border-radius: 9px;
    overflow: hidden;
    border: 1.5px solid rgba(255, 255, 255, 0.14);
    background: #171c25;
  }
  .th-cmp.is-bug { border-color: rgba(229, 83, 75, 0.65); }
  .th-cmp.is-fixed { border-color: rgba(56, 184, 109, 0.65); }
  .th-cmp-head { display: flex; justify-content: space-between; gap: 0.4rem; padding: 0.34rem 0.6rem; font-size: 0.74rem; }
  .th-cmp.is-bug .th-cmp-head { background: rgba(229, 83, 75, 0.16); color: #ff8a84; }
  .th-cmp.is-fixed .th-cmp-head { background: rgba(56, 184, 109, 0.16); color: #6ee09c; }
  .th-cmp img { width: 100%; aspect-ratio: 16 / 7.8; object-fit: contain; background: #ffffff; }
  .th-local-pill {
    padding: 0.52rem 0.72rem;
    border-radius: 7px;
    border: 1px solid rgba(56, 184, 109, 0.4);
    background: rgba(56, 184, 109, 0.12);
    color: #6ee09c;
    font-size: 0.76rem;
    font-weight: 700;
  }
  .th-local-list { margin: 0; padding-left: 1.15rem; display: flex; flex-direction: column; gap: 0.55rem; font-size: 0.84rem; color: #d6dde9; }
  .th-link { margin-top: auto; font-size: 0.82rem; font-weight: 650; color: #7cb0ff; }
  @media (max-width: 1040px) {
    .theater { grid-template-columns: minmax(0, 1fr); }
    .th-main { border-right: 0; border-bottom: 1px solid rgba(255, 255, 255, 0.09); }
  }
  @media (max-width: 540px) {
    .sim-mark-note { font-size: 0.68rem; }
  }
</style>
