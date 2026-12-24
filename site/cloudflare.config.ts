import { bindings, defineConfig } from "cf/config";
import { domain } from "./worker/negotiate.ts";

export default defineConfig({
  worker: {
    name: "spkaloud",
    compatibilityDate: "2026-12-01",
    entrypoint: "./worker/index.ts",
    workersDev: false,
    previewUrls: false,
    domains: [domain],
    env: { ASSETS: bindings.assets(), VERSION: bindings.versionMetadata() },
    assets: {
      htmlHandling: "auto-trailing-slash",
      notFoundHandling: "404-page",
      runWorkerFirst: true,
    },
  },
});
