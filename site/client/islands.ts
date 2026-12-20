import { position } from "../content/position.ts";

function hostExample(section: HTMLElement) {
  const results: Record<string, Record<string, string>> = JSON.parse(section.dataset.responses!);
  const status = section.querySelector<HTMLOutputElement>("[data-eh-status]")!;
  const history = section.querySelector<HTMLOListElement>("[data-events]")!;
  const buttons = section.querySelectorAll<HTMLButtonElement>("[data-eh-event]");
  const undo = section.querySelector<HTMLButtonElement>("[data-undo]")!;
  const reset = section.querySelector<HTMLButtonElement>("[data-reset]")!;
  let state = "start";
  function update() {
    state = history.firstElementChild?.getAttribute("data-status") ?? "start";
    status.value = state === "start" ? "—" : state === "applied" ? "applied (v2)" : state;
    undo.disabled = reset.disabled = !history.childElementCount;
    for (const button of buttons) button.disabled = !results[state][button.dataset.ehEvent!];
    history.scrollTop = 0;
  }
  update();
  for (const button of buttons) {
    button.onclick = () => {
      const row = document.createElement("li");
      row.dataset.status = results[state][button.dataset.ehEvent!];
      row.textContent = `${button.textContent} → ${row.dataset.status}`;
      history.prepend(row);
      update();
    };
  }
  undo.onclick = () => { history.firstElementChild?.remove(); update(); };
  reset.onclick = () => { history.replaceChildren(); update(); };
}

function timelineExample(section: HTMLElement) {
  const frames = section.querySelectorAll<HTMLButtonElement>("[data-et-jump]");
  const image = section.querySelector<HTMLImageElement>("img")!;
  const caption = section.querySelector<HTMLElement>("[data-et-frame-tag]")!;
  const slider = section.querySelector<HTMLInputElement>("[data-et-clip-slider]")!;
  const start = section.querySelector<HTMLElement>("[data-start]")!;
  const inside = section.querySelector<HTMLElement>("[data-inside]")!;
  const outside = section.querySelector<HTMLElement>("[data-outside]")!;
  const time = inside.querySelector("strong")!;
  let current = section.querySelector<HTMLButtonElement>('[aria-pressed="true"]')!;

  function update() {
    const origin = slider.valueAsNumber;
    const offset = Number(current.dataset.etJump) - origin;
    start.textContent = position(origin);
    slider.ariaValueText = start.textContent;
    inside.hidden = offset < 0;
    outside.hidden = !inside.hidden;
    time.textContent = offset < 0 ? "" : position(offset);
  }
  for (const button of frames) {
    button.onclick = () => {
      current.ariaPressed = "false";
      current = button;
      current.ariaPressed = "true";
      image.src = current.dataset.frame!;
      image.alt = current.dataset.note!;
      caption.textContent = `${current.textContent} · ${image.alt}`;
      update();
    };
  }
  slider.oninput = update;
  update();
}

for (const section of document.querySelectorAll<HTMLElement>("[data-island]")) {
  if (section.dataset.island === "timeline") timelineExample(section);
  if (section.dataset.island === "host") hostExample(section);
  section.classList.add("ready");
}
