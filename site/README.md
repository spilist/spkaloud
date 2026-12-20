# spkaloud.stdy.blog

Static bilingual (EN/KO) landing page, interactive synthetic sample player, JTBD short videos, and agent-friendly `/docs` for [spkaloud](https://github.com/spilist/spkaloud).

Zero npm runtime dependencies. Builds in under 200 ms with Node.js.

## Local preview & regression demos

```sh
# 1. Regenerate real spka outputs (comparison.html, frames, overview) and EN/KO JTBD videos on macOS
make site-assets

# 2. Build static HTML, Markdown mirrors, llms.txt, llms-full.txt and SKILL.md
make site

# 3. Verify all links, EN/KO parity, videos, and Accept: text/markdown negotiation
make site-check

# 4. Serve locally (supports Accept: text/markdown; great for dogfooding with spkaloud)
make site-serve
# -> http://127.0.0.1:4173
```

## Agent-friendly endpoints

- `/llms.txt` and `/ko/llms.txt` — curated maps with explicit agent instructions
- `/llms-full.txt` and `/ko/llms-full.txt` — single-shot concatenated documentation
- `/SKILL.md` — verbatim copy of `skills/spkaloud/SKILL.md`
- `/docs/<slug>.md` and `/ko/docs/<slug>.md` — raw Markdown mirror for every page
- `Accept: text/markdown` on `/`, `/ko/`, `/docs/*`, `/ko/docs/*` — edge content negotiation via `site/functions/_middleware.js`

## Deploy to Cloudflare Pages (`spkaloud.stdy.blog`)

### Option A: Git-connected Cloudflare Pages project
- **Root directory:** `site`
- **Build command:** `node build.mjs`
- **Build output directory:** `dist`
- **Custom domain:** `spkaloud.stdy.blog`
- `site/functions/_middleware.js` is picked up automatically for `Accept: text/markdown`.

### Option B: Direct CLI deploy with Wrangler
```sh
node site/build.mjs
cd site
npx wrangler pages deploy dist --project-name spkaloud
```
Then attach the custom domain `spkaloud.stdy.blog` in the Cloudflare Pages dashboard (or DNS CNAME to `spkaloud.pages.dev`).
