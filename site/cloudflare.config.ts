import { bindings, defineConfig } from "cf/config";

export default defineConfig({
  worker: {
    name: "spkaloud",
    compatibilityDate: "2026-12-01",
    entrypoint: "./worker/index.ts",
    workersDev: false,
    previewUrls: false,
    domains: ["spkaloud.stdy.blog"],
    env: { ASSETS: bindings.assets() },
    assets: {
      htmlHandling: "auto-trailing-slash",
      notFoundHandling: "404-page",
      runWorkerFirst: ["/", "/.md", "/index.md", "/ko", "/ko/", "/ko.md", "/ko/.md", "/docs", "/docs/*", "/ko/docs", "/ko/docs/*"],
    },
  },
});
