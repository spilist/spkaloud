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
