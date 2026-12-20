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
})();
