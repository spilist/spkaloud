function requirePage(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

function find<T extends HTMLElement = HTMLElement>(selector: string, root: ParentNode = document): T {
  const node = root.querySelector<T>(selector);
  requirePage(node, `Missing ${selector}`);
  return node;
}

const tick = () => new Promise((resolve) => setTimeout(resolve));

async function until(ready: () => boolean, message: string) {
  const deadline = performance.now() + 30_000;
  while (!ready()) {
    requirePage(performance.now() < deadline, message);
    await new Promise((resolve) => setTimeout(resolve, 10));
  }
}

function visible(selector: string): HTMLElement[] {
  return [...document.querySelectorAll<HTMLElement>(selector)].filter((element) =>
    element.getBoundingClientRect().width && getComputedStyle(element).visibility !== "hidden" && !element.closest("details:not([open])")
  );
}

async function checkLayout() {
  const overflow = document.documentElement.scrollWidth - window.innerWidth;
  requirePage(overflow <= 1, `Horizontal overflow of ${overflow}px`);
  for (const image of document.images) {
    if (image.loading === "lazy" || image.closest("details:not([open])")) continue;
    await until(() => image.complete, `Image did not load ${image.src}`);
    requirePage(image.naturalWidth, `Broken image ${image.src}`);
  }
  for (const code of document.querySelectorAll("pre > code")) {
    requirePage(getComputedStyle(code).color !== getComputedStyle(code.parentElement!).backgroundColor, "Hidden command");
  }
}

function checkComparison() {
  const pair = () => visible(".pair > figure").map((figure) => {
    const source = find<HTMLImageElement>("img", figure).getAttribute("src");
    const time = find("span", figure).textContent?.slice(-9);
    return `${source} ${time}`;
  }).join(" ");
  const later = "before/2338.png 00:02.338 after/1800.png 00:01.800";
  requirePage(pair() === later, "Wrong default comparison");
  for (const figure of visible(".pair > figure")) {
    requirePage(find("span", figure).textContent?.startsWith("+0.380"), "Wrong time since the event");
    const source = find<HTMLImageElement>("img", figure).src;
    const preview = find("button.preview", figure);
    preview.focus();
    preview.click();
    const viewer = find(".viewer:popover-open", figure);
    requirePage(find<HTMLImageElement>("img", viewer).src === source, "Enlarged a different frame");
    const pan = find(".pan", viewer);
    requirePage(document.activeElement === pan, "Enlarging the frame left keyboard focus behind");
    preview.focus();
    requirePage(document.activeElement === pan, "The covered comparison accepted keyboard focus");
    const root = document.documentElement;
    const size = root.style.fontSize;
    root.style.fontSize = "200%";
    const close = find("button", viewer).getBoundingClientRect();
    requirePage(close.right <= innerWidth && close.left >= 0 && viewer.scrollWidth <= viewer.clientWidth + 1, "Enlarged text pushed the controls outside the frame");
    root.style.fontSize = size;
    find("button", viewer).click();
    requirePage(!viewer.matches(":popover-open") && pair() === later, "Closing the frame lost the comparison");
    requirePage(document.activeElement === preview, "Closing the frame lost the selected thumbnail");
  }
  const root = document.documentElement;
  const size = root.style.fontSize;
  root.style.fontSize = "200%";
  const tops = () => visible(".pair > figure").map((figure) => find("img", figure).getBoundingClientRect().top + scrollY);
  const positions = tops();
  find("label:has(#at)").click();
  requirePage(pair() === "before/1958.png 00:01.958 after/1420.png 00:01.420", "Wrong action frames or positions");
  requirePage(tops().every((top, i) => Math.abs(top - positions[i]) < 1), "Switching times moved the frame");
  root.style.fontSize = size;
  find("label:has(#later)").click();
  requirePage(pair() === later, "Could not return to later frames");
}

function checkExample() {
  const example = find("[data-example]");
  const pair = () => visible("[data-example] img").map((frame) => frame.getAttribute("src")).join(" ");
  const later = "/demo/compare/before/2338.png /demo/compare/after/1800.png";
  requirePage(pair() === later, "Wrong opening example");
  const height = example.offsetHeight;
  find('label:has([value="action"])', example).click();
  requirePage(pair() === "/demo/compare/before/1958.png /demo/compare/after/1420.png", "Example switched just one recording");
  requirePage(height === example.offsetHeight, "Example moved the page when switching frames");
  find('label:has([value="result"])', example).click();
  requirePage(pair() === later, "Missing result frames");

  const selected = find("label:has(:checked)", example);
  const html = document.documentElement;
  html.dataset.theme = "light";
  const light = getComputedStyle(selected).backgroundColor;
  html.dataset.theme = "dark";
  const dark = getComputedStyle(selected);
  requirePage(light !== dark.backgroundColor && dark.backgroundColor !== dark.color, "Invisible selection in dark mode");
  delete html.dataset.theme;
  const details = find<HTMLDetailsElement>("#boundaries details:last-child");
  const summary = find("summary", details);
  summary.click();
  requirePage(details.open && find("p", details).offsetHeight > 0, "Cannot read sharing information");
  summary.click();
  requirePage(!details.open, "Sharing disclosure stuck open");
  if (window.innerWidth > 1040) {
    const [install, guide] = visible(".hero-actions a").map((link) => link.getBoundingClientRect());
    requirePage(Math.abs(install.top - guide.top) <= 2 && install.right <= guide.left, "Hero buttons wrap or overlap");
  }
}

async function checkVideo(video: HTMLVideoElement) {
  requirePage(video.paused && !video.autoplay && video.controls, "Unexpected playback on load");
  video.preload = "metadata";
  await until(() => video.readyState >= HTMLMediaElement.HAVE_METADATA, `Video did not load ${video.currentSrc || video.src}`);
  requirePage(video.videoWidth && video.duration > 0, "Video has no picture or length");
  const middle = video.duration / 2;
  video.currentTime = middle;
  await until(() => !video.seeking && video.readyState >= HTMLMediaElement.HAVE_CURRENT_DATA &&
    Math.abs(video.currentTime - middle) < 0.1, "Video did not seek to the middle");
}

async function checkCopy(lastLine: string, scope: ParentNode = document) {
  let copied = "";
  Object.defineProperty(navigator, "clipboard", {
    configurable: true,
    value: { writeText: async (value: string) => { copied = value; } },
  });
  const button = find<HTMLButtonElement>("[data-copy-code]", scope);
  requirePage(button.offsetWidth && !button.closest("details:not([open])"), "Hidden copy button");
  const command = button.closest(".code-block-wrap")?.querySelector("code")?.textContent;
  button.click();
  await tick();
  requirePage(copied === command && copied.trimEnd().endsWith(lastLine), "Copied a different command");
  requirePage(button.textContent === button.dataset.copied, "Missing copy feedback");
  Object.defineProperty(navigator, "clipboard", { value: undefined });
  button.click();
  await tick();
  requirePage(window.getSelection()?.toString() === command, "Manual copy lost a command or line break");
  requirePage(button.textContent !== button.dataset.copied, "False copy confirmation");
  window.getSelection()?.removeAllRanges();
}

async function checkWalkthrough(noJs: boolean) {
  const chapters = [...document.querySelectorAll<HTMLAnchorElement>("[data-loop-row]")];
  requirePage(chapters.length === 5 && chapters.every((link) => link.href.endsWith(".mp4")), "Missing walkthrough");
  const player = find<HTMLVideoElement>("[data-loop-video-el]");
  if (noJs) {
    requirePage(!visible("[data-copy-code], [data-theme-toggle]").length, "Unavailable actions visible");
    return;
  }
  await checkCopy("spka menu");
  const last = chapters.at(-1)!;
  last.dispatchEvent(new MouseEvent("mouseenter"));
  last.focus();
  await tick();
  requirePage(chapters[0].ariaCurrent === "step" && player.src === chapters[0].href, "Hover or focus switched the video");
  for (const chapter of chapters.slice(1)) {
    chapter.click();
    const instructions = visible("[data-instructions]");
    requirePage(instructions.length === 1 && chapter.ariaCurrent === "step", "Missing selected instructions");
    requirePage(player.src === chapter.href && player.poster.endsWith(chapter.dataset.poster!), "Stale video or poster");
  }
  await checkVideo(player);
}

function checkGuide(noJs: boolean) {
  const title = find(".docs-article h1");
  if (noJs) requirePage(!visible("[data-copy-code], [data-docs-filter], [data-theme-toggle]").length, "Unavailable actions visible");
  if (window.innerWidth < 860) {
    requirePage(title.getBoundingClientRect().top < 200, "Navigation displaced the guide");
    requirePage(find(".mobile-docs-link").getAttribute("href") === "#guide-nav", "Missing contents link");
  }
  const developers = find<HTMLDetailsElement>("#guide-nav details");
  requirePage(!developers.open && !document.querySelector(".rail-card"), "Developer data expanded on the user guide");
  if (noJs) return;
  const filter = find<HTMLInputElement>("[data-docs-filter]");
  filter.value = "cli";
  filter.dispatchEvent(new Event("input"));
  requirePage(developers.open && find("a", developers).offsetHeight, "Filter did not reveal CLI docs");
  filter.value = "no-such-guide";
  filter.dispatchEvent(new Event("input"));
  const empty = find("[data-no-matches]");
  requirePage(!empty.hidden && !visible("[data-docs-nav-item]").length, "Empty filter without feedback");
  filter.value = "";
  filter.dispatchEvent(new Event("input"));
  requirePage(!developers.open && empty.hidden, "Filter did not restore navigation");
}

async function checkCli(noJs: boolean) {
  const tabs = find("[data-dev-tabs]");
  const host = find("#tab-host", tabs);
  host.click();
  const panel = host.closest("details");
  requirePage(panel?.open && find("code", panel).textContent?.includes("--stop-on-stdin-eof"), "Wrong developer commands");
  if (noJs) return;
  await checkCopy("--stop-on-stdin-eof", panel);
  const timeline = find("[data-explorable-timeline]");
  requirePage(find("img", timeline).offsetWidth, "Hidden timeline");
  find('[data-et-jump="2300"]', timeline).click();
  await tick();
  requirePage(find<HTMLImageElement>("img", timeline).src.endsWith("/2300.png"), "Wrong sample frame");
  requirePage(find("[data-et-frame-tag]", timeline).textContent?.includes("00:02.300"), "Missing original position");
  const clip = find<HTMLInputElement>("[data-et-clip-slider]", timeline);
  const move = async (start: string) => {
    clip.value = start;
    clip.dispatchEvent(new Event("input", { bubbles: true }));
    await tick();
    return find("[data-et-rebase]", timeline).textContent;
  };
  requirePage((await move("1000"))?.includes("00:01.300"), "Wrong clip time");
  requirePage((await move("2300"))?.includes("00:00.000"), "Clip start omitted");
  requirePage(!(await move("2310"))?.includes("00:"), "Excluded frame appeared in the clip");
}

async function checkHost() {
  const host = find("[data-explorable-host]");
  const first = find<HTMLButtonElement>('[data-eh-event="sent"]', host);
  const apply = find<HTMLButtonElement>('[data-eh-event="apply-v2"]', host);
  requirePage(first.offsetWidth && !first.disabled && apply.disabled, "Missing starting request");
  const sequence = ["sent", "reply", "apply-v2", "confirm-v1", "confirm-v2", "fail", "sent"];
  const expected = ["unverified", "unverified", "applied (v2)", "applied (v2)", "confirmed", "unverified", "ambiguous"];
  for (const [index, event] of sequence.entries()) {
    find(`[data-eh-event="${event}"]`, host).click();
    await tick();
    requirePage(find("[data-eh-status]", host).textContent === expected[index], `Wrong state after ${event}`);
  }
  find("[data-undo]", host).click();
  requirePage(find("[data-eh-status]", host).textContent === "unverified", "Could not undo the duplicate request");
  find("[data-reset]", host).click();
  requirePage(apply.disabled && !host.querySelector("li"), "Could not reset request history");
}

export async function check(noJs: boolean) {
  if (!noJs) {
    await until(() => !document.querySelector("script[src]") || document.documentElement.classList.contains("interactive"), "Page script did not run");
    await until(() => !document.querySelector("[data-island]:not(.ready)"), "Interactive examples did not load");
  }
  await checkLayout();
  const path = location.pathname.replace(/^\/ko\//, "/");
  if (path === "/") {
    checkExample();
    await checkWalkthrough(noJs);
  } else if (path.startsWith("/demo/compare/")) {
    checkComparison();
  } else if (path === "/docs/cli/") {
    await checkCli(noJs);
  } else if (path === "/docs/host-events/") {
    await checkHost();
  } else if (!document.querySelector(".docs-developer")) {
    checkGuide(noJs);
    const video = document.querySelector<HTMLVideoElement>(".doc-video");
    if (video && !noJs) await checkVideo(video);
  }
  await checkLayout();
  return "ok";
}
