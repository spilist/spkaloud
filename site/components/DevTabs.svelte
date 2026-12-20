<script lang="ts">
  import { UI, type Locale } from "../content/i18n.ts";

  let { lang }: { lang: Locale } = $props();
  const t = $derived(UI[lang]);
  const tabs = $derived(t.developers.tabs);

  let activeIdx = $state(0);
  let copiedId = $state<string | null>(null);

  const current = $derived(tabs[activeIdx] ?? tabs[0]);

  async function copyCode() {
    try {
      await navigator.clipboard.writeText(current.code);
      copiedId = current.id;
      setTimeout(() => {
        copiedId = null;
      }, 1400);
    } catch {
      window.prompt("Copy:", current.code);
    }
  }
</script>

<div data-dev-tabs>
  <div class="tab-bar" role="tablist">
    {#each tabs as tab, idx}
      <button
        type="button"
        class="tab-btn"
        role="tab"
        id={`tab-${tab.id}`}
        aria-controls={`panel-${tab.id}`}
        aria-selected={idx === activeIdx}
        onclick={() => (activeIdx = idx)}
      >{tab.label}</button>
    {/each}
  </div>

  <div class="tab-panel" role="tabpanel" id={`panel-${current.id}`} aria-labelledby={`tab-${current.id}`}>
    <div class="code-block-wrap">
      <pre><code>{current.code}</code></pre>
      <button type="button" class="copy-btn" onclick={copyCode}>
        {copiedId === current.id ? t.copied : t.copy}
      </button>
    </div>
  </div>
</div>

<style>
  .tab-bar { display: flex; flex-wrap: wrap; gap: 0.45rem; margin-bottom: 1rem; }
  .tab-btn {
    padding: 0.5rem 0.9rem;
    border-radius: 8px;
    border: 1px solid var(--border);
    background: var(--surface);
    color: var(--ink-secondary);
    font-size: 0.88rem;
    font-weight: 600;
    cursor: pointer;
  }
  .tab-btn[aria-selected="true"] { background: var(--ink); color: var(--bg); border-color: var(--ink); }
  .tab-panel {
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius-md);
    padding: 0.9rem 1.1rem;
  }
  .tab-panel .code-block-wrap { margin: 0; }
</style>
