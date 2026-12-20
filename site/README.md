# spkaloud.stdy.blog

Static bilingual (EN/KO) landing page, interactive synthetic sample player, JTBD short videos, and agent-friendly `/docs` for [spkaloud](https://github.com/spilist/spkaloud).

Zero npm runtime dependencies. Builds in under 200 ms with Node.js.

## Local preview & regression checks

```sh
# 1. Regenerate real spka outputs (Before/After comparison.html, cli.json, frames) and EN/KO JTBD videos on macOS
make site-assets

# 2. Build static HTML, Markdown mirrors, cli.json, llms.txt, llms-full.txt and SKILL.md
make site

# 3. Verify links, #anchors, CLI drift against built spka, falsifiability self-test,
#    Cloudflare _middleware.js q-value negotiation, and real 1440px/390px WebKit layout
make site-check

# 4. Serve locally (uses the same negotiate.js module as Cloudflare Pages Functions)
make site-serve
# -> http://127.0.0.1:4173
```

## Agent-friendly endpoints

- `/llms.txt` and `/ko/llms.txt` — curated maps with explicit agent instructions and absolute URLs
- `/llms-full.txt` and `/ko/llms-full.txt` — single-shot concatenated documentation
- `/docs/cli.json` — structured `version`, `capabilities`, live `--help`, and sample JSON outputs
- `/SKILL.md` — verbatim copy of `skills/spkaloud/SKILL.md`
- `/docs/<slug>.md` and `/ko/docs/<slug>.md` — raw Markdown mirror for every page
- `Accept: text/markdown` on `/`, `/ko/`, `/docs/*`, `/ko/docs/*` — q-value aware edge content negotiation via `site/functions/_middleware.js`

## Deploy to Cloudflare Pages (`spkaloud.stdy.blog`)

### Option A: Cloudflare CLI (`cf`, uses macOS Keychain in a GUI terminal)
```sh
# First time only (create project & attach custom domain):
cf pages create --name spkaloud --production-branch main \
  --build-config-root-dir site \
  --build-config-build-command "node build.mjs" \
  --build-config-destination-dir dist
cf pages domains create spkaloud --name spkaloud.stdy.blog

# Build, verify, and deploy:
make site-deploy
```

### Option B: Git-connected Cloudflare Pages project
- **Repository:** `spilist/spkaloud`
- **Root directory:** `site`
- **Build command:** `node build.mjs`
- **Build output directory:** `dist`
- **Custom domain:** `spkaloud.stdy.blog` (`site/functions/_middleware.js` is detected automatically)
