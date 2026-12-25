<script lang="ts">
  import { UI, type Locale } from "../content/i18n.ts";

  let { lang }: { lang: Locale } = $props();
  const t = $derived(UI[lang]);
</script>

<div data-dev-tabs>
  {#each t.developers.tabs as tab, index}
    <details name="commands" open={index === 0}>
      <summary id={`tab-${tab.id}`}>{tab.label}</summary>
      <div class="code-block-wrap">
        <pre class="wrap-code"><code class="language-sh">{tab.code}</code></pre>
        <button type="button" class="copy-btn" data-copy-code aria-live="polite" data-copied={t.copied}>{t.copy}</button>
      </div>
    </details>
  {/each}
</div>

<style>
  details { border-bottom: 1px solid var(--border); }
  summary { font-weight: 550; padding: .7rem 0; }
  .code-block-wrap { margin-top: .25rem; }
  .wrap-code { white-space: pre-wrap; overflow-wrap: anywhere; overflow-x: visible; }
</style>
