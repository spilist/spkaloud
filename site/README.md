The English and Korean pages for [spkaloud](https://github.com/spilist/spkaloud) are static HTML. Svelte and esbuild run at build time. The comparison uses native radio buttons and CSS. A small browser script handles video selection, theme, navigation and copying. Only the CLI and host examples request a second script.

## Preview and test

Run from the repository root after the [setup](../docs/Development.md#set-up) or `pnpm --dir site install --frozen-lockfile`.

| Command | Result |
|---|---|
| `make site-assets` | Rebuild synthetic media, both offline reports and CLI samples on macOS. |
| `make site` | Generate `site/dist` from the committed assets and source documents. |
| `make site-serve` | Preview the built Worker and its assets at [localhost](http://127.0.0.1:4173). |
| `make site-check` | Check types, links, example outputs, media and bilingual responses from that preview. Run the same browser scenarios from 320 to 1440 px. |

On macOS the check uses the system WebKit. On Linux, run `pnpm --dir site exec playwright-core install --with-deps --only-shell webkit chromium` once. CI uses both browsers on Linux.

The site check runs Oxlint and Stylelint, validates import boundaries and their patterns with rev-dep, then runs svelte-check with tsrs. The same TypeScript project covers the Svelte components, Worker, scripts and the repository’s TypeScript tests and tools.

The storage sections come from the two READMEs. Update the release measurements there and the expected values in `scripts/check-site.ts` together. `scripts/RenderControls.swift` renders the app's own controls offscreen with a synthetic timeline. The host example uses CLI results generated from synthetic event sequences. The web checks use a test clipboard.

## Machine-readable documents

- `/llms.txt` and `/ko/llms.txt` — curated maps with explicit agent instructions and absolute URLs
- `/llms-full.txt` and `/ko/llms-full.txt` — single-shot concatenated documentation
- `/docs/cli.json` — structured `version`, `capabilities`, live `--help`, and sample JSON outputs
- `/SKILL.md` — verbatim copy of `skills/spkaloud/SKILL.md`
- `/docs/<slug>.md` and `/ko/docs/<slug>.md` — raw Markdown mirror for every page

Use `Accept: text/markdown` on a guide or open its `.md` link directly. The zone can append `.md` whenever Markdown appears in `Accept`. If the same request prefers HTML, the Worker restores the page even on a path without a trailing slash.

## Deploy to Cloudflare (`spkaloud.stdy.blog`)

The domain and static assets are configured in `site/cloudflare.config.ts`. The local check includes a dry run and needs no login. For a requested deployment, authenticate with `site/node_modules/.bin/cf auth login` and run

```sh
make site-deploy
```

Commit the release inputs first. The command checks the built Worker and files, tags that build with the commit and verifies the version receiving traffic. It follows requests to the public domain, checks HTTPS redirects and compares files, negotiated guides and video ranges with the local build.

After upload the deployed check retries observed older-version responses under one shared one-minute deadline, including the home probe. Missing version headers, unexpected statuses and other failures stop immediately. If the version check still fails, inspect the live version before another deployment and repeat `node site/scripts/check-site.ts --deployed VERSION_ID` with the same build. Omitting the ID compares all responses with the version serving the home page.
