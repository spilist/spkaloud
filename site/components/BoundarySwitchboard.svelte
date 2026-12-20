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
            trace: "선택한 창·앱·화면·영역과 켜 둔 마이크 소리를 내 Mac에 저장합니다. 화면에 보이는 글자도 영상에 남을 수 있습니다.",
            stays: "시스템 오디오는 녹음하지 않습니다. 자동 조작 기록에는 입력한 글자와 클립보드 내용이 남지 않습니다.",
          },
          {
            id: "mark",
            label: "⌃⌥A 되돌려 메모",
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
            trace: "복사한 요청에는 검토 지시와 선택한 자료의 경로가 들어갑니다. 영상이면 로컬 CLI 경로도 들어갑니다.",
            stays: "붙여넣기 전에 에이전트가 읽을 수 있는 파일과 데이터를 처리하는 위치를 확인하세요.",
          },
          {
            id: "export",
            label: "구간 발췌 · 비교 리포트 공유",
            zones: ["local", "gated"],
            crossesGate: true,
            trace: "spka clip은 선택 구간의 영상과 조작 기록, 녹음한 소리를 새 폴더에 저장합니다. 화면만 필요하면 spka silent를 쓰세요.",
            stays: "공유 전에는 화면에 보이는 글자와 메모, 연결 앱 데이터, 소리를 확인하세요. 비교 보고서에는 메모 원문과 로컬 절대 경로가 빠집니다.",
          },
        ]
      : [
          {
            id: "record",
            label: "Record screen & mic",
            zones: ["ram", "local"],
            crossesGate: false,
            trace: "The selected window, app, display or region and optional mic stay on your Mac. Text visible on screen can appear in the movie.",
            stays: "System audio is excluded. Automatic events omit typed characters and clipboard contents.",
          },
          {
            id: "mark",
            label: "⌃⌥A Rewind and mark",
            zones: ["ram", "local"],
            crossesGate: false,
            trace: "Up to 10 frames from the last 5 seconds stay in memory. Only confirmed marks sync to the local log.",
            stays: "Cancelled marks (Esc) leave nothing on disk, and raw note text stays out of shared comparison HTML.",
          },
          {
            id: "agent",
            label: "Paste request to agent",
            zones: ["local", "gated"],
            crossesGate: true,
            trace: "The copied request contains review instructions and the selected path. For video it also includes the local CLI path.",
            stays: "Before pasting, check which files the agent can read and where it processes data.",
          },
          {
            id: "export",
            label: "Export clip or compare report",
            zones: ["local", "gated"],
            crossesGate: true,
            trace: "spka clip saves the selected video, events and recorded audio to a new folder. Use spka silent for the picture alone.",
            stays: "Check visible text, notes, host data and sound before sharing. The comparison report omits raw note text and absolute local paths.",
          },
        ]
  );

  const zones = $derived<TrustZone[]>(
    ko
      ? [
          { id: "ram", title: "메모리 (RAM)", sub: "종료 시 소멸", items: ["최근 5초 되돌리기 프리뷰", "취소된 선택·메모", "실시간 음량 레벨"] },
          { id: "local", title: "내 Mac 로컬", sub: "~/Movies/spkaloud", items: ["원본 HEVC 영상 · 모노 AAC", "조작·메모 이벤트 로그", "1분 검토 화면판 · 캐시"] },
          { id: "gated", title: "직접 공유", sub: "공유 전 확인", items: ["검토 요청과 로컬 경로", "발췌한 영상·소리·이벤트", "비교 보고서와 미디어 파일"] },
        ]
      : [
          { id: "ram", title: "Memory (RAM)", sub: "Volatile", items: ["5-second rewind preview ring", "Cancelled picks & marks", "Live microphone meter"] },
          { id: "local", title: "Your Mac", sub: "~/Movies/spkaloud", items: ["Original HEVC + mono AAC", "Event & annotation log", "1-min review sheets & cache"] },
          { id: "gated", title: "Sharing", sub: "Check before sending", items: ["Review request and local paths", "Exported video, audio and events", "Comparison report and media"] },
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
