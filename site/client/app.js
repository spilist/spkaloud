(() => {
  const root = document.documentElement;
  const savedTheme = localStorage.getItem("spka-theme");
  if (savedTheme === "light" || savedTheme === "dark") {
    root.setAttribute("data-theme", savedTheme);
  }

  const themeBtn = document.querySelector("[data-theme-toggle]");
  if (themeBtn) {
    themeBtn.addEventListener("click", () => {
      const darkMedia = window.matchMedia("(prefers-color-scheme: dark)").matches;
      const current = root.getAttribute("data-theme") || (darkMedia ? "dark" : "light");
      const next = current === "dark" ? "light" : "dark";
      root.setAttribute("data-theme", next);
      localStorage.setItem("spka-theme", next);
    });
  }

  document.querySelectorAll("[data-lang-link]").forEach((link) => {
    link.addEventListener("click", () => {
      if (window.location.hash && !link.href.includes("#")) {
        link.href = link.getAttribute("href") + window.location.hash;
      }
    });
  });

  async function copyText(text, button) {
    try {
      await navigator.clipboard.writeText(text);
      const original = button.textContent;
      button.textContent = button.getAttribute("data-copied") || "Copied";
      setTimeout(() => {
        button.textContent = original;
      }, 1400);
    } catch {
      window.prompt("Copy:", text);
    }
  }

  document.querySelectorAll("[data-copy-text]").forEach((btn) => {
    btn.addEventListener("click", () => {
      copyText(btn.getAttribute("data-copy-text") || "", btn);
    });
  });

  document.querySelectorAll("[data-copy-url]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const url = btn.getAttribute("data-copy-url");
      if (!url) return;
      try {
        const res = await fetch(url, { headers: { Accept: "text/markdown" } });
        if (!res.ok) throw new Error(String(res.status));
        await copyText(await res.text(), btn);
      } catch {
        window.location.href = url;
      }
    });
  });

  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  const sampleVideo = document.querySelector("[data-sample-video]");
  if (sampleVideo) {
    const eventItems = [...document.querySelectorAll("[data-seek-ms]")];
    const muteBtn = document.querySelector("[data-mute-toggle]");

    const syncActive = () => {
      const currentMs = Math.round(sampleVideo.currentTime * 1000);
      let active = eventItems[0];
      for (const item of eventItems) {
        const ms = Number(item.getAttribute("data-seek-ms"));
        if (currentMs >= ms - 60) active = item;
      }
      eventItems.forEach((item) => {
        item.classList.toggle("is-active", item === active);
      });
    };

    eventItems.forEach((item) => {
      const seek = () => {
        const ms = Number(item.getAttribute("data-seek-ms"));
        sampleVideo.currentTime = ms / 1000;
        sampleVideo.play().catch(() => {});
        syncActive();
      };
      item.addEventListener("click", seek);
      item.addEventListener("keydown", (e) => {
        if (e.key === "Enter" || e.key === " ") {
          e.preventDefault();
          seek();
        }
      });
    });

    sampleVideo.addEventListener("timeupdate", syncActive);
    sampleVideo.addEventListener("seeked", syncActive);

    if (!reduceMotion) {
      sampleVideo.play().catch(() => {});
    }

    if (muteBtn) {
      const updateMuteLabel = () => {
        muteBtn.textContent = sampleVideo.muted
          ? muteBtn.getAttribute("data-label-unmute")
          : muteBtn.getAttribute("data-label-mute");
      };
      muteBtn.addEventListener("click", () => {
        sampleVideo.muted = !sampleVideo.muted;
        if (sampleVideo.paused) sampleVideo.play().catch(() => {});
        updateMuteLabel();
      });
      updateMuteLabel();
    }
  }

  const journeyVideos = [...document.querySelectorAll("[data-journey-video]")];
  if (journeyVideos.length && !reduceMotion && "IntersectionObserver" in window) {
    const observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          const video = entry.target;
          if (entry.isIntersecting && entry.intersectionRatio >= 0.35) {
            video.play().catch(() => {});
          } else {
            video.pause();
          }
        }
      },
      { threshold: [0, 0.35] }
    );
    journeyVideos.forEach((v) => observer.observe(v));
  }

  document.querySelectorAll("[data-chapter]").forEach((chapter) => {
    const modeBtns = [...chapter.querySelectorAll("[data-mode-video]")];
    const video = chapter.querySelector("[data-chapter-video]");
    const cmdEl = chapter.querySelector("[data-chapter-cmd]");
    const copyBtn = chapter.querySelector("[data-chapter-copy]");
    if (!modeBtns.length || !video) return;
    modeBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const src = btn.getAttribute("data-mode-video");
        const poster = btn.getAttribute("data-mode-poster");
        const cmd = btn.getAttribute("data-mode-cmd") || "";
        modeBtns.forEach((b) => {
          const active = b === btn;
          b.classList.toggle("is-active", active);
          b.setAttribute("aria-selected", active ? "true" : "false");
        });
        const sourceEl = video.querySelector("source");
        if (sourceEl && src && sourceEl.getAttribute("src") !== src) {
          sourceEl.setAttribute("src", src);
          if (poster) video.setAttribute("poster", poster);
          video.load();
          if (!reduceMotion) video.play().catch(() => {});
        }
        if (cmdEl) cmdEl.textContent = `$ ${cmd}`;
        if (copyBtn) copyBtn.setAttribute("data-copy-text", cmd);
      });
    });
  });

  document.querySelectorAll("[data-spka-theater]").forEach((theater) => {
    const isKo = root.lang === "ko";
    const hud = theater.querySelector("[data-th-hud]");
    const caption = theater.querySelector("[data-th-caption]");
    const closeBtn = theater.querySelector("[data-th-close]");
    const simMode = theater.querySelector("[data-sim-mode]");
    const simSidebar = theater.querySelector("[data-sim-sidebar]");
    const simTitle = theater.querySelector("[data-sim-title]");
    const simBar = theater.querySelector("[data-sim-bar]");
    const simNum = theater.querySelector("[data-sim-num]");
    const simMark = theater.querySelector("[data-sim-mark]");
    const simBadge = theater.querySelector("[data-sim-badge]");
    const thumbs = [...theater.querySelectorAll("[data-sim-thumb]")];
    const stepBtns = [...theater.querySelectorAll("[data-th-step]")];
    const tabs = [...theater.querySelectorAll("[data-th-tab]")];
    const panes = [...theater.querySelectorAll("[data-th-pane]")];

    const activateTab = (name) => {
      tabs.forEach((tb) => {
        const on = tb.getAttribute("data-th-tab") === name;
        tb.classList.toggle("is-active", on);
        tb.setAttribute("aria-selected", on ? "true" : "false");
      });
      panes.forEach((p) => {
        p.hidden = p.getAttribute("data-th-pane") !== name;
      });
    };
    tabs.forEach((tb) => tb.addEventListener("click", () => activateTab(tb.getAttribute("data-th-tab"))));

    let mode = "preview";
    const applyState = (next) => {
      mode = next;
      theater.setAttribute("data-state", next);
      stepBtns.forEach((b) => {
        const s = b.getAttribute("data-th-step");
        const on = (next === "bug" && s === "bug") || (next === "preview" && s === "bug") || s === next;
        b.classList.toggle("is-active", on);
        b.setAttribute("aria-pressed", on ? "true" : "false");
      });

      if (next === "preview") {
        hud.innerHTML = `<span class="live-dot" aria-hidden="true"></span>${theater.getAttribute("data-hud-live")}`;
        simMode.textContent = "Preview";
        simSidebar.hidden = true;
        simTitle.textContent = "User feedback";
        simNum.textContent = "18 / 24";
        simNum.className = "sim-slide-num mono";
        simBar.className = "sim-slide-bar";
        simMark.hidden = true;
        simBadge.hidden = true;
        closeBtn.hidden = false;
        caption.textContent = theater.getAttribute("data-quote-bug");
      } else if (next === "bug") {
        hud.innerHTML = `<span class="live-dot" aria-hidden="true"></span>${theater.getAttribute("data-hud-live")}`;
        simMode.textContent = "Editor";
        simSidebar.hidden = false;
        thumbs[0].textContent = "1"; thumbs[0].className = "sim-thumb is-active";
        thumbs[1].textContent = "2"; thumbs[1].className = "sim-thumb";
        thumbs[2].textContent = "3"; thumbs[2].className = "sim-thumb";
        simTitle.textContent = "Getting started";
        simNum.textContent = "01 / 24";
        simNum.className = "sim-slide-num mono is-red";
        simBar.className = "sim-slide-bar is-red";
        simMark.hidden = true;
        simBadge.hidden = false;
        simBadge.className = "sim-badge mono is-red";
        simBadge.textContent = isKo ? "버그: 18장 → 01/24로 튕김 (2.12초)" : "Bug: jumped from slide 18 → 01 / 24 (2.12s)";
        closeBtn.hidden = true;
        caption.textContent = theater.getAttribute("data-quote-bug");
      } else if (next === "mark") {
        hud.innerHTML = `<span class="live-dot is-green" aria-hidden="true"></span>${theater.getAttribute("data-hud-marked")}`;
        simMode.textContent = "Preview · 1.80s";
        simSidebar.hidden = true;
        simTitle.textContent = "User feedback";
        simNum.textContent = "18 / 24";
        simNum.className = "sim-slide-num mono";
        simBar.className = "sim-slide-bar";
        simMark.hidden = false;
        simBadge.hidden = false;
        simBadge.className = "sim-badge mono is-amber";
        simBadge.textContent = isKo ? "⌃⌥A · 5초 되돌림 + 영역 표시 저장됨" : "⌃⌥A · rewound 5s + marked region synced";
        closeBtn.hidden = false;
        caption.textContent = theater.getAttribute("data-quote-mark");
      } else if (next === "after") {
        hud.innerHTML = `<span class="live-dot is-green" aria-hidden="true"></span>${theater.getAttribute("data-hud-after")}`;
        simMode.textContent = "Editor";
        simSidebar.hidden = false;
        thumbs[0].textContent = "17"; thumbs[0].className = "sim-thumb";
        thumbs[1].textContent = "18"; thumbs[1].className = "sim-thumb is-active";
        thumbs[2].textContent = "19"; thumbs[2].className = "sim-thumb";
        simTitle.textContent = "User feedback";
        simNum.textContent = "18 / 24";
        simNum.className = "sim-slide-num mono";
        simBar.className = "sim-slide-bar";
        simMark.hidden = true;
        simBadge.hidden = false;
        simBadge.className = "sim-badge mono is-green";
        simBadge.textContent = isKo ? "수정 확인: 닫기 직후에도 18 / 24 유지" : "Verified: stays on slide 18 / 24 after closing";
        closeBtn.hidden = true;
        caption.textContent = theater.getAttribute("data-quote-after");
      }
    };

    closeBtn.addEventListener("click", () => {
      applyState(mode === "mark" ? "after" : "bug");
    });
    stepBtns.forEach((btn) => {
      btn.addEventListener("click", () => {
        const s = btn.getAttribute("data-th-step");
        applyState(s);
        if (s === "after") activateTab("compare");
      });
    });
  });

  document.querySelectorAll("[data-loop-showcase]").forEach((showcase) => {
    const rows = [...showcase.querySelectorAll("[data-loop-row]")];
    const video = showcase.querySelector("[data-loop-video-el]");
    const titleEl = showcase.querySelector("[data-loop-title-el]");
    const ioEl = showcase.querySelector("[data-loop-io-el]");
    const cmdEl = showcase.querySelector("[data-loop-cmd-el]");
    const copyBtn = showcase.querySelector("[data-loop-copy]");
    const docEl = showcase.querySelector("[data-loop-doc-el]");
    const demoEl = showcase.querySelector("[data-loop-demo-el]");
    if (!rows.length || !video) return;

    const activateRow = (row) => {
      rows.forEach((r) => r.classList.toggle("is-active", r === row));
      const src = row.getAttribute("data-loop-video");
      const poster = row.getAttribute("data-loop-poster");
      const title = row.getAttribute("data-loop-title") || "";
      const io = row.getAttribute("data-loop-io") || "";
      const cmd = row.getAttribute("data-loop-cmd") || "";
      const docHref = row.getAttribute("data-loop-doc-href") || "#";
      const docLabel = row.getAttribute("data-loop-doc-label") || "";
      const demoHref = row.getAttribute("data-loop-demo-href");
      const demoLabel = row.getAttribute("data-loop-demo-label");

      const sourceEl = video.querySelector("source");
      if (sourceEl && src && sourceEl.getAttribute("src") !== src) {
        sourceEl.setAttribute("src", src);
        if (poster) video.setAttribute("poster", poster);
        video.load();
        if (!reduceMotion) video.play().catch(() => {});
      }
      if (titleEl) titleEl.textContent = title;
      if (ioEl) ioEl.textContent = io;
      if (cmdEl) cmdEl.textContent = `$ ${cmd}`;
      if (copyBtn) copyBtn.setAttribute("data-copy-text", cmd);
      if (docEl) {
        docEl.setAttribute("href", docHref);
        docEl.textContent = docLabel;
      }
      if (demoEl) {
        if (demoHref) {
          demoEl.hidden = false;
          demoEl.setAttribute("href", demoHref);
          demoEl.textContent = demoLabel || demoEl.textContent;
        } else {
          demoEl.hidden = true;
        }
      }
    };

    rows.forEach((row) => {
      row.addEventListener("mouseenter", () => activateRow(row));
      row.addEventListener("focus", () => activateRow(row));
      row.addEventListener("click", (e) => {
        if (window.innerWidth > 960 && !row.classList.contains("is-active")) {
          e.preventDefault();
          activateRow(row);
        }
      });
    });
  });

  document.querySelectorAll("[data-switchboard]").forEach((board) => {
    const btns = [...board.querySelectorAll("[data-sw-action]")];
    const cols = [...board.querySelectorAll("[data-tz-zone]")];
    const gate = board.querySelector("[data-tz-gate]");
    const traceOut = board.querySelector("[data-sw-trace-out]");
    const staysOut = board.querySelector("[data-sw-stays-out]");
    const activate = (btn) => {
      const activeZones = new Set((btn.getAttribute("data-sw-zones") || "").split(","));
      const crossesGate = btn.getAttribute("data-sw-gate") === "1";
      btns.forEach((b) => {
        const on = b === btn;
        b.classList.toggle("is-active", on);
        b.setAttribute("aria-pressed", on ? "true" : "false");
      });
      cols.forEach((c) => {
        const lit = activeZones.has(c.getAttribute("data-tz-zone"));
        c.classList.toggle("is-lit", lit);
        c.classList.toggle("is-dim", !lit);
      });
      if (gate) gate.classList.toggle("is-lit", crossesGate);
      if (traceOut) traceOut.textContent = btn.getAttribute("data-sw-trace") || "";
      if (staysOut) staysOut.textContent = btn.getAttribute("data-sw-stays") || "";
    };
    btns.forEach((b) => b.addEventListener("click", () => activate(b)));
  });

  document.querySelectorAll("[data-tabs]").forEach((container) => {
    const buttons = [...container.querySelectorAll('[role="tab"]')];
    const panels = [...container.querySelectorAll('[role="tabpanel"]')];
    const activate = (id) => {
      buttons.forEach((b) => {
        b.setAttribute("aria-selected", b.getAttribute("aria-controls") === id ? "true" : "false");
      });
      panels.forEach((p) => {
        p.hidden = p.id !== id;
      });
    };
    buttons.forEach((b) => {
      b.addEventListener("click", () => activate(b.getAttribute("aria-controls")));
    });
  });

  const filterInput = document.querySelector("[data-docs-filter]");
  if (filterInput) {
    const items = [...document.querySelectorAll("[data-docs-nav-item]")];
    filterInput.addEventListener("input", () => {
      const q = filterInput.value.trim().toLowerCase();
      items.forEach((li) => {
        const text = (li.textContent || "").toLowerCase();
        const keywords = (li.getAttribute("data-keywords") || "").toLowerCase();
        li.hidden = Boolean(q) && !text.includes(q) && !keywords.includes(q);
      });
    });
  }

  const timeline = document.querySelector("[data-explorable-timeline]");
  if (timeline) {
    const isKo = root.lang === "ko";
    const img = timeline.querySelector("[data-et-img]");
    const label = timeline.querySelector("[data-et-label]");
    const frameTag = timeline.querySelector("[data-et-frame-tag]");
    const timeVal = timeline.querySelector("[data-et-time-val]");
    const slider = timeline.querySelector("[data-et-slider]");
    const jumpBtns = [...timeline.querySelectorAll("[data-et-jump]")];
    const aroundBar = timeline.querySelector("[data-et-around-bar]");
    const clipBar = timeline.querySelector("[data-et-clip-bar]");
    const cursor = timeline.querySelector("[data-et-cursor]");
    const aroundText = timeline.querySelector("[data-et-around-text]");
    const clipText = timeline.querySelector("[data-et-clip-text]");
    const clipVal = timeline.querySelector("[data-et-clip-val]");
    const clipSlider = timeline.querySelector("[data-et-clip-slider]");
    const rebaseOut = timeline.querySelector("[data-et-rebase]");

    const frames = [
      { ms: 1708, file: "1708.png", note: isKo ? "미리보기 18 / 24 (닫기 전)" : "preview 18 / 24 (before close)" },
      { ms: 1958, file: "1958.png", note: "closePreview" },
      { ms: 2000, file: "2000.png", note: isKo ? "전환 경계 (18 / 24)" : "transition edge (18 / 24)" },
      { ms: 2300, file: "2300.png", note: isKo ? "버그 결과 (01 / 24로 튕김)" : "bug outcome (jumped to 01 / 24)" },
    ];

    const nearestFrame = (ms) => {
      let best = frames[0];
      for (const f of frames) {
        if (Math.abs(f.ms - ms) < Math.abs(best.ms - ms)) best = f;
      }
      return best;
    };

    const renderTimeline = () => {
      const t = Number(slider.value);
      const clipStart = Number(clipSlider.value);
      const clipEnd = 2000;
      const aroundLo = Math.max(0, t - 1500);
      const aroundHi = Math.min(5000, t + 1500);
      const nearest = nearestFrame(t);

      img.src = `/demo/compare/before/${nearest.file}`;
      label.textContent = `${t} ms · ${nearest.note}`;
      frameTag.textContent = nearest.file;
      timeVal.textContent = `${t} ms`;

      aroundBar.setAttribute("x", String((aroundLo / 10).toFixed(1)));
      aroundBar.setAttribute("width", String(((aroundHi - aroundLo) / 10).toFixed(1)));
      cursor.setAttribute("cx", String((t / 10).toFixed(1)));
      aroundText.textContent = `around [${aroundLo}, ${aroundHi})`;

      clipVal.textContent = `${clipStart} ms`;
      clipBar.setAttribute("x", String((clipStart / 10).toFixed(1)));
      clipBar.setAttribute("width", String(((clipEnd - clipStart) / 10).toFixed(1)));
      const rebased = 1958 - clipStart;
      clipText.textContent = `clip [${clipStart}, ${clipEnd})`;
      rebaseOut.textContent = isKo
        ? `closePreview: 1958 − ${clipStart} = ${rebased} ms · editor(2121 ms): 제외 (≥ 2000)`
        : `closePreview: 1958 − ${clipStart} = ${rebased} ms · editor(2121 ms): excluded (≥ 2000)`;

      jumpBtns.forEach((b) => {
        b.classList.toggle("is-active", Number(b.getAttribute("data-et-jump")) === t);
      });
    };

    slider.addEventListener("input", renderTimeline);
    clipSlider.addEventListener("input", renderTimeline);
    jumpBtns.forEach((b) => {
      b.addEventListener("click", () => {
        slider.value = b.getAttribute("data-et-jump");
        renderTimeline();
      });
    });
    renderTimeline();
  }

  const hostSim = document.querySelector("[data-explorable-host]");
  if (hostSim) {
    const isKo = root.lang === "ko";
    const statusEl = hostSim.querySelector("[data-eh-status]");
    const noteEl = hostSim.querySelector("[data-eh-note]");
    const logEl = hostSim.querySelector("[data-eh-log]");
    const resetBtn = hostSim.querySelector("[data-eh-reset]");
    const eventBtns = [...hostSim.querySelectorAll("[data-eh-event]")];

    const stateLabel = {
      Missing: "missing",
      Pending: "unverified",
      Applied: "applied",
      Confirmed: "confirmed",
      Duplicate: "ambiguous",
    };

    let state = "Missing";
    let appliedRev = null;
    let history = [];

    const renderHost = (note) => {
      const label = stateLabel[state];
      statusEl.textContent = appliedRev && state === "Applied" ? `${label} (${appliedRev})` : label;
      statusEl.setAttribute("data-state", label);
      noteEl.textContent = note;
      logEl.textContent = history.length
        ? history.join("\n")
        : isKo
          ? "(아직 이벤트 없음)"
          : "(no events yet)";
    };

    const dispatch = (kind) => {
      const prev = state;
      let note = "";
      if (kind === "sent") {
        if (state === "Missing") {
          state = "Pending";
          note = isKo ? "요청이 기록되었습니다. 실제 변경이 확인되기 전까지 unverified입니다." : "Request logged. Status stays unverified until a change is applied and confirmed.";
        } else if (state === "Pending" || state === "Applied" || state === "Confirmed") {
          state = "Duplicate";
          appliedRev = null;
          note = isKo ? "같은 request ID가 중복 전송되어 ambiguous로 잠겼습니다." : "Duplicate request ID detected — locked to ambiguous.";
        } else {
          note = isKo ? "이미 ambiguous 상태입니다." : "Already ambiguous.";
        }
      } else if (kind === "reply") {
        note = isKo
          ? "답글(reply.received)만으로는 수정이 확인되지 않습니다. 상태 유지."
          : "reply.received never proves a change happened. State unchanged.";
      } else if (kind === "apply-v2") {
        if (state === "Pending" || state === "Confirmed") {
          state = "Applied";
          appliedRev = "v2";
          note = isKo ? "revision v2 적용됨. 같은 v2의 change.confirmed를 기다립니다." : "Applied revision v2. Waiting for matching change.confirmed (v2).";
        } else {
          note = isKo ? "현재 상태에서는 change.applied가 전이되지 않습니다." : "No transition from current state on change.applied.";
        }
      } else if (kind === "confirm-v1") {
        note = isKo
          ? "리비전 불일치 (v1 ≠ v2) — Lean 4 규칙상 확인(Match)으로 인정하지 않습니다."
          : "Revision mismatch (v1 ≠ v2) — rejected by Lean 4 policy::advance.";
      } else if (kind === "confirm-v2") {
        if (state === "Applied" && appliedRev === "v2") {
          state = "Confirmed";
          note = isKo ? "리비전 v2 일치 → confirmed! (여전히 픽셀 확인이 최종 근거입니다.)" : "Revision v2 matched → confirmed! (Pixels remain the final proof.)";
        } else {
          note = isKo ? "먼저 change.applied (v2) 상태여야 confirmed로 전이됩니다." : "Must be in applied (v2) state before change.confirmed (v2) confirms.";
        }
      } else if (kind === "fail") {
        if (state === "Applied" || state === "Confirmed") {
          state = "Pending";
          appliedRev = null;
          note = isKo ? "change.failed 수신 → 미확인(unverified)으로 되돌립니다." : "change.failed received → cleared back to unverified.";
        } else {
          note = isKo ? "되돌릴 적용/확인 상태가 없습니다." : "No applied/confirmed state to clear.";
        }
      }
      history.push(`${history.length + 1}. ${kind} : ${stateLabel[prev]} → ${stateLabel[state]}`);
      renderHost(note);
    };

    eventBtns.forEach((btn) => {
      btn.addEventListener("click", () => dispatch(btn.getAttribute("data-eh-event")));
    });
    resetBtn.addEventListener("click", () => {
      state = "Missing";
      appliedRev = null;
      history = [];
      renderHost(
        isKo
          ? "이벤트를 순서대로 눌러 보세요. 답글만 받으면 unverified에 머물고, 리비전이 다른 확인은 무시됩니다."
          : "Click events in order. A reply alone stays unverified, and a mismatched revision never confirms."
      );
    });
  }
})();
