# spkaloud.stdy.blog

Static bilingual (EN/KO) landing page, interactive synthetic sample player, JTBD short videos, and agent-friendly `/docs` for [spkaloud](https://github.com/spilist/spkaloud).

Built with TypeScript + Svelte 5 (SSR + scoped `<style>` islands via esbuild) and deployed as a Cloudflare Worker with Static Assets. Zero runtime dependencies are added to the `spkaloud` macOS app or CLI.

## Local preview & regression checks

```sh
# 1. Regenerate real spka outputs (Before/After comparison.html, cli.json, frames) and EN/KO JTBD videos on macOS
make site-assets

# 2. Build static HTML, scoped islands.css, Markdown mirrors, cli.json, llms.txt, llms-full.txt and SKILL.md
make site

# 3. Run rev-dep + svelte-check (--fail-on-warnings) + tsc --noEmit, verify links, #anchors,
#    orphan assets, ffprobe H.264/zero-audio streams, CLI drift, falsifiability, Worker q-value
#    negotiation, Svelte 5 hydration, and No-JS/1440px/390px WebKit layout
make site-check

# 4. Serve locally (uses the same negotiate.ts module as site/worker/index.ts)
make site-serve
# -> http://127.0.0.1:4173
```

## Agent-friendly endpoints

- `/llms.txt` and `/ko/llms.txt` — curated maps with explicit agent instructions and absolute URLs
- `/llms-full.txt` and `/ko/llms-full.txt` — single-shot concatenated documentation
- `/docs/cli.json` — structured `version`, `capabilities`, live `--help`, and sample JSON outputs
- `/SKILL.md` — verbatim copy of `skills/spkaloud/SKILL.md`
- `/docs/<slug>.md` and `/ko/docs/<slug>.md` — raw Markdown mirror for every page
- `Accept: text/markdown` on `/`, `/ko/`, `/docs/*`, `/ko/docs/*` — q-value aware edge content negotiation via `site/worker/index.ts`

## Deploy to Cloudflare (`spkaloud.stdy.blog`)

Configured in `site/wrangler.jsonc` using Cloudflare Workers with Static Assets and the custom domain route `spkaloud.stdy.blog`:

```sh
# With CLOUDFLARE_API_TOKEN set (or logged in via wrangler):
make site-deploy
```
