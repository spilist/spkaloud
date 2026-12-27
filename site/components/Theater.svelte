<script lang="ts">
  import { reportPath, type Locale } from "../content/i18n.ts";
  import pair from "../assets/demo/compare/comparison.json" with { type: "json" };

  let { lang }: { lang: Locale } = $props();
  const ko = $derived(lang === "ko");
</script>

<figure class="example" data-example>
  <figcaption>
    <span>{ko ? "녹화 예시" : "Example"}</span>
    <q>{ko ? "18장에서 미리보기를 닫았는데 왜 첫 장으로 돌아가죠?" : "I closed the preview on slide 18. Why am I back on slide one?"}</q>
  </figcaption>
  <fieldset aria-label={ko ? "두 녹화에서 볼 장면" : "Moment in both recordings"}>
    <label><input type="radio" name="example" value="action">{ko ? "닫는 순간" : "Closing preview"}</label>
    <label><input type="radio" name="example" value="result" checked>{ko ? "닫은 직후" : "Just after"}</label>
  </fieldset>
  <div class="frames">
    <figure>
      <figcaption>
        <strong>{ko ? "수정 전" : "Before"}</strong>
        <span class="result">{ko ? "첫 장으로 이동" : "Jumps to slide 1"}</span>
        <span class="action">{ko ? "18장" : "Slide 18"}</span>
      </figcaption>
      <img class="action" src={`/demo/compare/before/${pair.beforeMs}.png`} alt={ko ? "18장에서 미리보기 닫기" : "Closing the preview on slide 18"}>
      <img class="result" src={`/demo/compare/before/${pair.beforeMs + pair.laterOffsetMs}.png`} alt={ko ? "편집기에서 1장이 선택됨" : "The editor selects slide 1"}>
    </figure>
    <figure>
      <figcaption>
        <strong>{ko ? "수정 후" : "After"}</strong>
        <span class="result">{ko ? "18장 유지" : "Stays on slide 18"}</span>
        <span class="action">{ko ? "18장" : "Slide 18"}</span>
      </figcaption>
      <img class="action" src={`/demo/compare/after/${pair.afterMs}.png`} alt={ko ? "18장에서 미리보기 닫기" : "Closing the preview on slide 18"}>
      <img class="result" src={`/demo/compare/after/${pair.afterMs + pair.laterOffsetMs}.png`} alt={ko ? "편집기에서 18장이 선택됨" : "The editor keeps slide 18 selected"}>
    </figure>
  </div>
  <a href={reportPath(lang)}>{ko ? "비교 보고서 열기" : "Open comparison report"} <span aria-hidden="true">↗</span></a>
</figure>

<style>
  figure, fieldset { margin: 0; }
  .example {
    display: grid;
    grid-template-columns: minmax(0, 1fr) auto;
    align-items: center;
    gap: 1rem 1.5rem;
    background: var(--surface);
    border: 1px solid var(--border);
    border-radius: var(--radius-lg);
    padding: clamp(1rem, 2vw, 1.6rem);
    box-shadow: var(--shadow-sm);
  }
  .example > figcaption { display: grid; gap: .25rem; }
  figcaption span { font-size: .86rem; color: var(--ink-secondary); }
  q { font-size: clamp(1.05rem, 1.7vw, 1.28rem); font-weight: 600; letter-spacing: -.02em; line-height: 1.42; word-break: keep-all; }
  fieldset { display: flex; gap: .18rem; background: var(--chrome); border-radius: .65rem; border: 0; padding: .2rem; min-width: 0; }
  label { position: relative; flex: 1; padding: .58rem .84rem; border-radius: .5rem; font-size: .9rem; font-weight: 600; cursor: pointer; text-align: center; white-space: nowrap; }
  input { position: absolute; opacity: 0; width: 1px; height: 1px; }
  label:has(:checked) { background: var(--ink); color: var(--bg); }
  label:has(:focus-visible) { outline: 2px solid var(--blue); outline-offset: 2px; }
  .frames { grid-column: 1/-1; display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 1rem; }
  .frames figcaption { display: flex; justify-content: space-between; align-items: baseline; flex-wrap: wrap; margin-bottom: .4rem; }
  .example:has([value="action"]:checked) .result, .example:has([value="result"]:checked) .action { display: none; }
  img { display: block; width: 100%; aspect-ratio: 16/9; object-fit: contain; border: 1px solid var(--border); border-radius: .55rem; }
  a { grid-column: 1/-1; justify-self: start; font-size: .92rem; font-weight: 550; }
  @media (max-width: 760px) {
    .example, .frames { grid-template-columns: minmax(0, 1fr); }
    .example { gap: .8rem; }
    .frames { gap: .75rem; }
  }
</style>
