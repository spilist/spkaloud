# spkaloud.stdy.blog

Static bilingual (EN/KO) landing page, interactive synthetic sample player, JTBD short videos, and agent-friendly `/docs` for [spkaloud](https://github.com/spilist/spkaloud).

Zero npm runtime dependencies. Builds in under 200 ms with Node.js and deploys as a Cloudflare Worker with Static Assets.

## Local preview & regression checks

```sh
# 1. Regenerate real spka outputs (Before/After comparison.html, cli.json, frames) and EN/KO JTBD videos on macOS
make site-assets

# 2. Build static HTML, Markdown mirrors, cli.json, llms.txt, llms-full.txt and SKILL.md
make site

# 3. Verify links, #anchors, CLI drift against built spka, falsifiability self-test,
#    Cloudflare Worker q-value negotiation, and real 1440px/390px WebKit layout
make site-check

# 4. Serve locally (uses the same negotiate.js module as site/worker/index.js)
make site-serve
# -> http://127.0.0.1:4173
```

## Agent-friendly endpoints

- `/llms.txt` and `/ko/llms.txt` — curated maps with explicit agent instructions and absolute URLs
- `/llms-full.txt` and `/ko/llms-full.txt` — single-shot concatenated documentation
- `/docs/cli.json` — structured `version`, `capabilities`, live `--help`, and sample JSON outputs
- `/SKILL.md` — verbatim copy of `skills/spkaloud/SKILL.md`
- `/docs/<slug>.md` and `/ko/docs/<slug>.md` — raw Markdown mirror for every page
- `Accept: text/markdown` on `/`, `/ko/`, `/docs/*`, `/ko/docs/*` — q-value aware edge content negotiation via `site/worker/index.js`

## Deploy to Cloudflare (`spkaloud.stdy.blog`)

Configured in `site/wrangler.jsonc` using Cloudflare Workers with Static Assets and the custom domain route `spkaloud.stdy.blog`:

```sh
# With CLOUDFLARE_API_TOKEN set (or logged in via wrangler):
make site-deploy
```
