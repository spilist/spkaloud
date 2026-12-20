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
      const targetLang = link.getAttribute("data-lang-link");
      if (targetLang) localStorage.setItem("spka-lang", targetLang);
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
      const text = btn.getAttribute("data-copy-text") || "";
      copyText(text, btn);
    });
  });

  document.querySelectorAll("[data-copy-url]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      const url = btn.getAttribute("data-copy-url");
      if (!url) return;
      try {
        const res = await fetch(url, { headers: { Accept: "text/markdown" } });
        if (!res.ok) throw new Error(String(res.status));
        const md = await res.text();
        await copyText(md, btn);
      } catch {
        window.location.href = url;
      }
    });
  });

  // Hero synced sample video + events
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
      item.addEventListener("click", () => {
        const ms = Number(item.getAttribute("data-seek-ms"));
        sampleVideo.currentTime = ms / 1000;
        sampleVideo.play().catch(() => {});
        syncActive();
      });
    });

    sampleVideo.addEventListener("timeupdate", syncActive);
    sampleVideo.addEventListener("seeked", syncActive);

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

  // Viewport-aware autoplay for silent JTBD videos (respects reduced motion)
  const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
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

  // Developer tabs
  document.querySelectorAll("[data-tabs]").forEach((container) => {
    const buttons = [...container.querySelectorAll('[role="tab"]')];
    const panels = [...container.querySelectorAll('[role="tabpanel"]')];
    const activate = (id) => {
      buttons.forEach((b) => {
        const active = b.getAttribute("aria-controls") === id;
        b.setAttribute("aria-selected", active ? "true" : "false");
      });
      panels.forEach((p) => {
        p.hidden = p.id !== id;
      });
    };
    buttons.forEach((b) => {
      b.addEventListener("click", () => activate(b.getAttribute("aria-controls")));
    });
  });

  // Docs sidebar filter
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
})();
