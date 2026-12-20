<script lang="ts">
  import type { Locale } from "../content/i18n.ts";
  import cli from "../assets/demo/cli.json" with { type: "json" };

  let { lang }: { lang: Locale } = $props();
  const ko = $derived(lang === "ko");
  const actions = [
    ["sent", "request.sent"], ["reply", "reply.received"],
    ["apply-v2", "change.applied (v2)"], ["confirm-v1", "change.confirmed (v1)"],
    ["confirm-v2", "change.confirmed (v2)"], ["fail", "change.failed"],
  ];
</script>

<section class="explorable" data-island="host" data-explorable-host data-responses={JSON.stringify(cli.sample.hostExamples)}>
  <div class="explorable-head">
    <strong>{ko ? "이벤트 순서에 따른 요청 상태" : "Request status by event order"}</strong>
    <output class="mono" data-eh-status aria-live="polite">—</output>
  </div>
  <p>{ko ? "request.sent로 시작해 보세요. v2를 적용한 뒤 v1과 v2를 차례로 확인해 보세요." : "Start with request.sent. After applying v2, try confirming v1, then v2."}</p>
  <div class="actions">
    {#each actions as [event, label]}
      <button type="button" class="seek-btn" data-eh-event={event} disabled={event !== "sent"}>{label}</button>
    {/each}
  </div>
  <ol class="mono" data-events reversed aria-label={ko ? "최근 이벤트" : "Recent events"}></ol>
  <div class="actions">
    <button type="button" class="copy-btn-light" data-undo disabled>{ko ? "실행 취소" : "Undo"}</button>
    <button type="button" class="copy-btn-light" data-reset disabled>{ko ? "처음부터" : "Reset"}</button>
  </div>
</section>

<style>
  output { font-size: .9rem; font-weight: 600; }
  .actions { display: flex; flex-wrap: wrap; gap: .45rem; }
  button:disabled { opacity: .55; cursor: default; }
  p, ol { color: var(--ink-secondary); font-size: .87rem; }
  ol { max-height: 8rem; overflow-y: auto; }
</style>
