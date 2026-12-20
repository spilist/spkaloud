<script lang="ts">
  import type { Locale } from "../content/i18n.ts";

  type Progress = "Missing" | "Pending" | "Applied" | "Confirmed" | "Duplicate";
  type EventKind = "sent" | "reply" | "apply-v2" | "confirm-v1" | "confirm-v2" | "fail";

  const STATE_LABEL: Record<Progress, string> = {
    Missing: "missing",
    Pending: "unverified",
    Applied: "applied",
    Confirmed: "confirmed",
    Duplicate: "ambiguous",
  };

  let { lang }: { lang: Locale } = $props();
  const ko = $derived(lang === "ko");

  const defaultNote = $derived(
    ko
      ? "이벤트를 순서대로 눌러 보세요. 답글만 받으면 unverified에 머물고, 리비전이 다른 확인은 무시됩니다."
      : "Click events in order. A reply alone stays unverified, and a mismatched revision never confirms."
  );

  let progress = $state<Progress>("Missing");
  let appliedRev = $state<string | null>(null);
  let history = $state<string[]>([]);
  let noteOverride = $state<string | null>(null);

  const label = $derived(STATE_LABEL[progress]);
  const statusDisplay = $derived(appliedRev && progress === "Applied" ? `${label} (${appliedRev})` : label);
  const note = $derived(noteOverride ?? defaultNote);

  function dispatch(kind: EventKind) {
    const prev = progress;
    if (kind === "sent") {
      if (progress === "Missing") {
        progress = "Pending";
        noteOverride = ko
          ? "요청이 기록되었습니다. 실제 변경이 확인되기 전까지 unverified입니다."
          : "Request logged. Status stays unverified until a change is applied and confirmed.";
      } else if (progress === "Pending" || progress === "Applied" || progress === "Confirmed") {
        progress = "Duplicate";
        appliedRev = null;
        noteOverride = ko
          ? "같은 request ID가 중복 전송되어 ambiguous로 잠겼습니다."
          : "Duplicate request ID detected — locked to ambiguous.";
      } else {
        noteOverride = ko ? "이미 ambiguous 상태입니다." : "Already ambiguous.";
      }
    } else if (kind === "reply") {
      noteOverride = ko
        ? "답글(reply.received)만으로는 수정이 확인되지 않습니다. 상태 유지."
        : "reply.received never proves a change happened. State unchanged.";
    } else if (kind === "apply-v2") {
      if (progress === "Pending" || progress === "Confirmed") {
        progress = "Applied";
        appliedRev = "v2";
        noteOverride = ko
          ? "revision v2 적용됨. 같은 v2의 change.confirmed를 기다립니다."
          : "Applied revision v2. Waiting for matching change.confirmed (v2).";
      } else {
        noteOverride = ko
          ? "현재 상태에서는 change.applied가 전이되지 않습니다."
          : "No transition from current state on change.applied.";
      }
    } else if (kind === "confirm-v1") {
      noteOverride = ko
        ? "리비전 불일치 (v1 ≠ v2) — Lean 4 규칙상 확인(Match)으로 인정하지 않습니다."
        : "Revision mismatch (v1 ≠ v2) — rejected by Lean 4 policy::advance.";
    } else if (kind === "confirm-v2") {
      if (progress === "Applied" && appliedRev === "v2") {
        progress = "Confirmed";
        noteOverride = ko
          ? "리비전 v2 일치 → confirmed! (여전히 픽셀 확인이 최종 근거입니다.)"
          : "Revision v2 matched → confirmed! (Pixels remain the final proof.)";
      } else {
        noteOverride = ko
          ? "먼저 change.applied (v2) 상태여야 confirmed로 전이됩니다."
          : "Must be in applied (v2) state before change.confirmed (v2) confirms.";
      }
    } else if (kind === "fail") {
      if (progress === "Applied" || progress === "Confirmed") {
        progress = "Pending";
        appliedRev = null;
        noteOverride = ko
          ? "change.failed 수신 → 미확인(unverified)으로 되돌립니다."
          : "change.failed received → cleared back to unverified.";
      } else {
        noteOverride = ko ? "되돌릴 적용/확인 상태가 없습니다." : "No applied/confirmed state to clear.";
      }
    }
    history = [...history, `${history.length + 1}. ${kind} : ${STATE_LABEL[prev]} → ${STATE_LABEL[progress]}`];
  }

  function reset() {
    progress = "Missing";
    appliedRev = null;
    history = [];
    noteOverride = null;
  }
</script>

<section class="explorable" data-explorable-host aria-label={ko ? "호스트 요청 상태 머신 시뮬레이터" : "Interactive host request state machine"}>
  <div class="explorable-head">
    <strong>{ko ? "직접 눌러 보기 · Lean 4 호스트 요청 상태 전이 (policy::advance)" : "Try it live · Lean 4 host request state machine (policy::advance)"}</strong>
    <span class="host-status-pill mono" data-eh-status data-state={label}>{statusDisplay}</span>
  </div>
  <div class="eh-buttons">
    <button type="button" class="seek-btn" data-eh-event="sent" onclick={() => dispatch("sent")}>request.sent</button>
    <button type="button" class="seek-btn" data-eh-event="reply" onclick={() => dispatch("reply")}>reply.received</button>
    <button type="button" class="seek-btn" data-eh-event="apply-v2" onclick={() => dispatch("apply-v2")}>change.applied (v2)</button>
    <button type="button" class="seek-btn" data-eh-event="confirm-v1" onclick={() => dispatch("confirm-v1")}>change.confirmed (v1 ≠ v2)</button>
    <button type="button" class="seek-btn" data-eh-event="confirm-v2" onclick={() => dispatch("confirm-v2")}>change.confirmed (v2)</button>
    <button type="button" class="seek-btn" data-eh-event="fail" onclick={() => dispatch("fail")}>change.failed</button>
    <button type="button" class="copy-btn-light" onclick={reset}>{ko ? "초기화" : "Reset"}</button>
  </div>
  <div class="eh-note">{note}</div>
  <div class="eh-log mono">{history.length ? history.join("\n") : ko ? "(아직 이벤트 없음)" : "(no events yet)"}</div>
</section>

<style>
  .host-status-pill {
    padding: 0.22rem 0.6rem;
    border-radius: 999px;
    font-size: 0.78rem;
    font-weight: 700;
    border: 1px solid var(--border-strong);
    background: var(--surface);
    color: var(--ink);
  }
  .host-status-pill[data-state="unverified"] { background: var(--amber-soft); border-color: var(--amber); color: var(--amber); }
  .host-status-pill[data-state="applied"] { background: var(--blue-soft); border-color: var(--blue); color: var(--blue); }
  .host-status-pill[data-state="confirmed"] { background: var(--green-soft); border-color: var(--green); color: var(--green); }
  .host-status-pill[data-state="ambiguous"] { background: var(--red-soft); border-color: var(--red); color: var(--red); }
  .eh-buttons { display: flex; flex-wrap: wrap; gap: 0.4rem; margin-bottom: 0.7rem; }
  .eh-note { font-size: 0.86rem; color: var(--ink-secondary); margin-bottom: 0.6rem; }
  .eh-log {
    font-size: 0.77rem;
    line-height: 1.5;
    padding: 0.55rem 0.75rem;
    border-radius: 8px;
    background: var(--surface);
    border: 1px solid var(--border);
    color: var(--ink-secondary);
    max-height: 120px;
    overflow-y: auto;
    white-space: pre-wrap;
  }
</style>
