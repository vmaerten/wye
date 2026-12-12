import { defineConfig } from "cf/config";

export default defineConfig((ctx) => ({
  // Pinned: a CLI logged into another account would deploy there.
  accountId: "96eee6d18a72198d347c73499445cc30",
  worker: {
    name: "wye",
    compatibilityDate: "2026-10-31",
    workersDev: false,
    previewUrls: true,
    assets: {
      notFoundHandling: "404-page",
    },
    // A preview keeps its own URL and never takes the production domain.
    domains: ctx.isPreview ? [] : ["wye.vmaerten.fr"],
  },
}));
