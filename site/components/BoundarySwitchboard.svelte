<script lang="ts">
  import type { Locale } from "../content/i18n.ts";

  type ZoneId = "ram" | "local" | "gated";

  interface BoundaryAction {
    id: string;
    label: string;
    zones: ZoneId[];
    crossesGate: boolean;
    trace: string;
    stays: string;
  }

  interface TrustZone {
    id: ZoneId;
    title: string;
    sub: string;
    items: string[];
  }

  let { lang }: { lang: Locale } = $props();
  const ko = $derived(lang === "ko");

  const actions = $derived<BoundaryAction[]>(
    ko
      ? [
          {
            id: "record",
            label: "화면 · 음성 녹화",
            zones: ["ram", "local"],
            crossesGate: false,
            trace: "선택한 창·영역 + 마이크만 ~/Movies/spkaloud에 로컬 저장됩니다.",
            stays: "차단: 시스템 오디오, 키보드 입력 글자, 클립보드, 선택 밖 화면, 클라우드 업로드 (0바이트).",
          },
          {
            id: "mark",
            label: "⌃⌥A 5초 되돌려 메모",
            zones: ["ram", "local"],
            crossesGate: false,
            trace: "직전 5초 프리뷰(최대 10장)는 RAM에만 유지되고, 확정된 메모만 로컬 로그에 동기화됩니다.",
            stays: "취소(Esc)한 메모는 디스크에 남지 않으며, 메모 원문은 공유 비교 리포트에 포함되지 않습니다.",
          },
          {
            id: "agent",
            label: "에이전트에 요청 붙여넣기",
            zones: ["local", "gated"],
            crossesGate: true,
            trace: "내가 클립보드에서 직접 붙여넣은 단일 녹화 경로만 에이전트가 조회합니다.",
            stays: "승인 없이 전체 녹화 보관함을 스캔하거나 백그라운드 데몬이 자동 전송하지 않습니다.",
          },
          {
            id: "export",
            label: "구간 발췌 · 비교 리포트 공유",
            zones: ["local", "gated"],
            crossesGate: true,
            trace: "spka clip은 필요한 구간만 0ms로 재정렬하고 세션 ID를 제거해 새 폴더로 만듭니다.",
            stays: "원본 녹화는 Mac에 그대로 남고, comparison.html에는 메모 원문과 로컬 절대 경로가 빠집니다.",
          },
        ]
      : [
          {
            id: "record",
            label: "Record screen & mic",
            zones: ["ram", "local"],
            crossesGate: false,
            trace: "Only the chosen window/region and optional mic write locally to ~/Movies/spkaloud.",
            stays: "Never captured: system audio, typed characters, clipboard, unselected screens, or cloud uploads (0 bytes).",
          },
          {
            id: "mark",
            label: "⌃⌥A 5s rewind mark",
            zones: ["ram", "local"],
            crossesGate: false,
            trace: "The last 5s preview ring (up to 10 frames) stays in RAM; only confirmed marks sync to the local log.",
            stays: "Cancelled marks (Esc) leave nothing on disk, and raw note text stays out of shared comparison HTML.",
          },
          {
            id: "agent",
            label: "Paste request to agent",
            zones: ["local", "gated"],
            crossesGate: true,
            trace: "Only the single recording path you explicitly paste crosses to your chosen coding agent.",
            stays: "No background daemon and no silent enumeration of the rest of your ~/Movies/spkaloud library.",
          },
          {
            id: "export",
            label: "Export clip or compare report",
            zones: ["local", "gated"],
            crossesGate: true,
            trace: "spka clip trims only the chosen seconds, rebases timestamps to 0 ms, and strips original session IDs.",
            stays: "The original recording stays local; comparison.html omits raw note text and local workspace paths.",
          },
        ]
  );

  const zones = $derived<TrustZone[]>(
    ko
      ? [
          { id: "ram", title: "메모리 (RAM)", sub: "종료 시 소멸", items: ["최근 5초 되돌리기 프리뷰", "취소된 선택·메모", "실시간 음량 레벨"] },
          { id: "local", title: "내 Mac 로컬", sub: "~/Movies/spkaloud", items: ["원본 HEVC 영상 · 모노 AAC", "조작·메모 이벤트 로그", "1분 검토 화면판 · 캐시"] },
          { id: "gated", title: "선택 반출", sub: "내가 직접 공유 시", items: ["붙여넣은 단일 녹화 경로", "구간 발췌(clip / silent / audio)", "경로·메모 제외 comparison.html"] },
        ]
      : [
          { id: "ram", title: "Memory (RAM)", sub: "Volatile", items: ["5-second rewind preview ring", "Cancelled picks & marks", "Live microphone meter"] },
          { id: "local", title: "Your Mac", sub: "~/Movies/spkaloud", items: ["Original HEVC + mono AAC", "Event & annotation log", "1-min review sheets & cache"] },
          { id: "gated", title: "Explicit handoff", sub: "Only when you share", items: ["Single pasted recording path", "Trimmed clip / silent / audio", "Path-free comparison.html"] },
        ]
  );

  let selectedId = $state("record");
  const current = $derived(actions.find((a) => a.id === selectedId) ?? actions[0]);
</script>

<section class="switchboard" data-switchboard aria-label={ko ? "데이터 경계 스위치보드" : "Data boundary switchboard"}>
  <div class="sw-bar" role="group">
    {#each actions as action}
      <button
        type="button"
        class={["sw-btn", action.id === current.id && "is-active"]}
        data-sw-action={action.id}
        aria-pressed={action.id === current.id}
        onclick={() => (selectedId = action.id)}
      >{action.label}</button>
    {/each}
  </div>

  <div class="sw-readout" aria-live="polite">
    <p class="sw-trace mono">{current.trace}</p>
    <p class="sw-stays">{current.stays}</p>
  </div>

  <div class="tz-grid">
    {#each zones as zone}
      {#if zone.id === "gated"}
        <div class={["tz-gate", current.crossesGate && "is-lit"]} data-tz-gate>
          <span class="mono tz-gate-label">{ko ? "사용자 승인" : "User approval"}</span>
          <span aria-hidden="true">→</span>
        </div>
      {/if}
      <div class={["tz-col", current.zones.includes(zone.id) ? "is-lit" : "is-dim"]} data-tz-zone={zone.id}>
        <div class="tz-head">
          <strong>{zone.title}</strong>
          <span class="mono tz-sub">{zone.sub}</span>
        </div>
        <ul>
          {#each zone.items as item}
            <li>{item}</li>
          {/each}
        </ul>
      </div>
    {/each}
  </div>
</section>

<style>
  .switchboard { margin: 0.5rem 0 1.4rem; }
  .sw-bar { display: flex; flex-wrap: wrap; gap: 0.45rem; margin-bottom: 0.95rem; }
  .sw-btn {
    padding: 0.5rem 0.88rem;
    border-radius: 8px;
    border: 1px solid var(--border-strong);
    background: var(--surface);
    color: var(--ink);
    font-size: 0.85rem;
    font-weight: 600;
    cursor: pointer;
  }
  .sw-btn:hover { border-color: var(--blue); }
  .sw-btn.is-active { background: var(--ink); border-color: var(--ink); color: var(--bg); }
  .sw-readout {
    padding: 0.85rem 1.05rem;
    border-radius: 10px;
    background: var(--code-bg);
    color: var(--code-ink);
    margin-bottom: 1.15rem;
    display: flex;
    flex-direction: column;
    gap: 0.25rem;
  }
  .sw-trace { margin: 0; font-size: 0.85rem; font-weight: 600; color: #7cb0ff; }
  .sw-stays { margin: 0; font-size: 0.83rem; color: #b7c1d1; }
  .tz-grid {
    display: grid;
    grid-template-columns: minmax(0, 1fr) minmax(0, 1.08fr) auto minmax(0, 1.05fr);
    gap: 1rem;
    align-items: stretch;
  }
  .tz-col {
    border-top: 2.5px solid var(--border-strong);
    background: var(--surface);
    border-radius: 0 0 10px 10px;
    padding: 0.9rem 0.95rem;
    border-left: 1px solid var(--border);
    border-right: 1px solid var(--border);
    border-bottom: 1px solid var(--border);
  }
  .tz-col.is-dim { opacity: 0.4; }
  .tz-col.is-lit { border-top-color: var(--red); opacity: 1; }
  .tz-head { display: flex; justify-content: space-between; align-items: baseline; gap: 0.45rem; margin-bottom: 0.55rem; flex-wrap: wrap; }
  .tz-sub { font-size: 0.74rem; color: var(--ink-muted); }
  .tz-col ul { margin: 0; padding-left: 1.05rem; display: flex; flex-direction: column; gap: 0.34rem; font-size: 0.85rem; color: var(--ink-secondary); }
  .tz-gate {
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 0.25rem;
    padding: 0 0.5rem;
    border-left: 1.5px dashed var(--border-strong);
    color: var(--ink-muted);
  }
  .tz-gate.is-lit { color: var(--green); border-left-color: var(--green); }
  .tz-gate-label { font-size: 0.72rem; font-weight: 700; white-space: nowrap; }
  @media (max-width: 1040px) {
    .tz-grid { grid-template-columns: minmax(0, 1fr); }
    .tz-gate { flex-direction: row; border-left: 0; border-top: 1.5px dashed var(--border-strong); padding: 0.6rem 0 0; }
  }
</style>
