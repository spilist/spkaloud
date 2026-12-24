The English and Korean pages for [spkaloud](https://github.com/spilist/spkaloud) are static HTML. Svelte and esbuild run at build time. The comparison uses native radio buttons and CSS. A small browser script handles video selection, theme, navigation and copying. Only the CLI and host examples request a second script.

## Preview and test

Run from the repository root after the [setup](../docs/Development.md#set-up) or `pnpm --dir site install --frozen-lockfile`.

| Command | Result |
|---|---|
| `make site-assets` | Rebuild synthetic media, both offline reports and CLI samples on macOS. |
| `make site` | Generate `site/dist` from the committed assets and source documents. |
| `make site-serve` | Build and serve at [localhost](http://127.0.0.1:4173) with the same negotiation code as the Worker. |
| `make site-check` | Check types, links, example outputs, media, language variants and Worker responses. On macOS this also drives WebKit at 320, 390, 860 and 1440 px. |

The site check runs Oxlint and Stylelint, validates import boundaries and their patterns with rev-dep, then runs svelte-check with tsrs. The same TypeScript project covers the Svelte components, Worker, scripts and the repository’s TypeScript tests and tools.

The storage sections come from the two READMEs. Update the release measurements there and the expected values in `scripts/check-site.ts` together. `scripts/RenderControls.swift` renders the app's own controls offscreen with a synthetic timeline. The host example uses CLI results generated from synthetic event sequences. The web checks use a test clipboard.

## Machine-readable documents

- `/llms.txt` and `/ko/llms.txt` — curated maps with explicit agent instructions and absolute URLs
- `/llms-full.txt` and `/ko/llms-full.txt` — single-shot concatenated documentation
- `/docs/cli.json` — structured `version`, `capabilities`, live `--help`, and sample JSON outputs
- `/SKILL.md` — verbatim copy of `skills/spkaloud/SKILL.md`
- `/docs/<slug>.md` and `/ko/docs/<slug>.md` — raw Markdown mirror for every page
- The local server and Worker negotiate `Accept: text/markdown`. Use the direct `.md` paths for links that must work independently of edge rewrites.

## Deploy to Cloudflare (`spkaloud.stdy.blog`)

The domain and static assets are configured in `site/cloudflare.config.ts`. `make site-check` ends with a dry run that needs no login. Run the following only for a requested deployment, after `site/node_modules/.bin/cf auth login`.

```sh
make site-deploy
```
