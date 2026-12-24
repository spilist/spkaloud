LEAN ?= $(or $(shell command -v lean),$(HOME)/.elan/bin/lean)
TLA_JAR ?= $(wildcard target/tla2tools.jar)
.PHONY: all check hooks lint comments docs format site-lint rust-check
all: app

COMMON := native/Movie.swift native/Language.swift native/Failure.swift native/Focus.swift native/Target.swift
MENU := native/Playback.swift native/Track.swift native/RangePicker.swift native/Session.swift native/Menu.swift native/Mark.swift $(COMMON)
CAPTURE := native/Annotation.swift native/Visual.swift native/Capture.swift native/Media.swift native/Meter.swift native/Session.swift native/Start.swift native/Activity.swift native/InteractionSettings.swift native/Selection.swift native/Route.swift native/Crop.swift $(COMMON)
APP := target/build/spkaloud.app
SIGN_IDENTITY ?= $(if $(filter app install,$@),auto,-)
DEV_APP := target/local/spkaloud Dev.app
app: APP := $(DEV_APP)
app: ID := com.spilist.spkaloud.dev
install bundle hardened distribution: ID := com.spilist.spkaloud
hardened: APP := target/hardened/spkaloud.app
distribution: APP := target/distribution/spkaloud.app

.PHONY: app bundle hardened distribution run install
INSTALL_HOME ?= $(HOME)
INSTALLED := $(INSTALL_HOME)/Applications/spkaloud.app
CLI := $(INSTALL_HOME)/.local/bin/spka
install: binaries
	@set -eu; app="$(INSTALLED)"; cli="$(CLI)"; bin="$$app/Contents/MacOS/spka"; \
	if test -L "$$app" || { test -e "$$app" && ! test -x "$$app/Contents/MacOS/spkaloud"; }; then echo "Existing path at $$app. Move it first." >&2; exit 1; fi; \
	if { test -L "$$cli" || test -e "$$cli"; } && test "$$(readlink "$$cli" || true)" != "$$bin"; then echo "Existing command at $$cli. Move it first." >&2; exit 1; fi; \
	if ps -ax -o comm= | grep -Fxq -e "$$app/Contents/MacOS/spkaloud" -e "$$app/Contents/MacOS/spka-capture" -e "$$bin"; then echo "Finish recording and quit spkaloud first." >&2; exit 1; fi; \
	mkdir -p "$$(dirname "$$app")" "$$(dirname "$$cli")"; \
	target/release/examples/bundle "$$app" "$(ID)" "$(SIGN_IDENTITY)" 0 install; \
	test -L "$$cli" || ln -s "$$bin" "$$cli"; \
	printf 'Installed %s\nCLI %s\n' "$$app" "$$cli"

run: app
	@set -eu; app="$(CURDIR)/$(DEV_APP)"; bin="$$app/Contents/MacOS/spkaloud"; \
	open -n "$$app"; \
	for i in {1..50}; do \
		pid=$$(pgrep -x spkaloud || true); \
		if test -n "$$pid" && test "$$(ps -p "$$pid" -o comm=)" = "$$bin"; then \
			echo "$$bin · $$("$$app/Contents/MacOS/spka" --version) · PID $$pid · DEBUG=$(if $(filter 1,$(DEBUG)),1,0)"; exit 0; \
		fi; sleep .1; \
	done; echo "Could not verify $$bin. Check running copies of spkaloud." >&2; exit 1

.PHONY: binaries
binaries: target/release/spkaloud target/release/spka-capture target/spkaloud.icns
	cargo build --release --locked --bin spka --example bundle
	cp target/spkaloud.icns target/release/

app bundle hardened distribution: binaries
	@if test "$@" = app && { pgrep -x spkaloud >/dev/null || ps -ax -o comm= | grep -Fxq "$(CURDIR)/$(APP)/Contents/MacOS/spka-capture"; }; then echo "Finish recording and quit spkaloud before updating." >&2; exit 1; fi
	@target/release/examples/bundle "$(APP)" "$(ID)" "$(SIGN_IDENTITY)" "$(if $(filter app,$@),$(DEBUG),0)" "$@"

target/spkaloud.icns: native/Mark.swift tools/Icon.swift
	mkdir -p target/spkaloud.iconset
	xcrun swiftc -parse-as-library $^ -o target/icon
	target/icon target/spkaloud.iconset
	iconutil -c icns target/spkaloud.iconset -o $@

target/release/spkaloud: $(MENU)
	mkdir -p target/release
	xcrun swiftc -Osize -parse-as-library -target $$(uname -m)-apple-macosx15.0 $^ -o $@

target/release/spka-capture: $(CAPTURE) native/Info.plist
	mkdir -p target/release
	xcrun swiftc -Osize -parse-as-library -target $$(uname -m)-apple-macosx15.0 $(filter %.swift,$^) -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker native/Info.plist -o $@
	codesign -f -s - -i com.spilist.spkaloud.capture $@

check: SIGN_IDENTITY = -
check: lint rust-check check-generated check-focus check-model bundle
	cargo test --locked
	mkdir -p target/test
	cp target/release/spka target/spkaloud.icns target/test/
	xcrun swiftc -Osize -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(CAPTURE) tests/Fixture.swift -o target/test/spka-capture
	xcrun swiftc -Onone -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(MENU) tests/MenuFlow.swift tests/Listening.swift -o target/test/menu-flow
	$(MAKE) -j3 check-review check-export check-bundle
	node tests/Session.ts
	node tests/Cleanup.ts 'mic --display main' tests/Session.ts

.PHONY: check-review check-export check-bundle
check-review:
	node tests/Review.ts
check-export:
	node tests/Export.ts
check-bundle:
	node tests/Bundle.ts

.PHONY: check-generated
check-generated:
	mkdir -p target
	$(LEAN) --run proofs/Timeline.lean > target/timeline.rs
	diff -u src/timeline.rs target/timeline.rs
	$(LEAN) --run proofs/Crop.lean > target/Crop.swift
	diff -u native/Crop.swift target/Crop.swift
	$(LEAN) --run proofs/Route.lean > target/Route.swift
	diff -u native/Route.swift target/Route.swift
	$(LEAN) --run proofs/Session.lean swift > target/Session.swift
	diff -u native/Session.swift target/Session.swift
	$(LEAN) --run proofs/Session.lean rust > target/policy.rs
	diff -u src/policy.rs target/policy.rs
	$(LEAN) --run proofs/Route.lean map > target/Concepts.md
	diff -u docs/Concepts.md target/Concepts.md

.PHONY: check-focus
check-focus:
	@! grep -rnE '(NSApp|NSApplication[.]shared)[.]activate' native tests tools site/scripts --include='*.swift' --exclude=Focus.swift || { echo "Activate the app only through native/Focus.swift, so tests never take the keyboard." >&2; exit 1; }

hooks:
	git config core.hooksPath .githooks

lint: comments docs format site-lint

comments:
	site/node_modules/.bin/ast-grep scan
	node tools/Comments.ts

docs: target/tools/ready
	node tools/Docs.ts
	target/tools/bin/awiki lint -root . -recursive

format:
	cargo fmt --check

site-lint:
	site/node_modules/.bin/oxlint --config site/.oxlintrc.json --deny-warnings site tests tools
	site/node_modules/.bin/stylelint site/styles/main.css src/comparison.css --config site/.stylelintrc.json

rust-check: target/tools/ready
	cargo clippy --locked --all-targets -- -D warnings
	target/tools/bin/cargo-shear shear --locked --deny-warnings
	target/tools/bin/cargo-deny --locked --all-features --config deny.toml check advisories sources

target/tools/ready: Makefile
	cargo +1.100.1 install --quiet --locked --root target/tools --git https://github.com/corca-ai/awiki --rev 4e25d5347e1a88a15cb01a259b22ab6c1f621449 awiki
	cargo +1.100.1 install --quiet --locked --root target/tools cargo-shear@1.14.1 cargo-deny@0.22.3
	touch $@

.PHONY: model check-model
check-model:
	@if test -z "$(TLA_JAR)"; then echo "SKIPPED model check: put tla2tools.jar in target/ or set TLA_JAR."; \
	elif ! java -version >/dev/null 2>&1; then echo "SKIPPED model check: Java is unavailable."; \
	else $(MAKE) model; fi

model:
	@set -e; for model in Recording Playback Export; do \
		java -cp "$(TLA_JAR)" tlc2.TLC -workers 1 -metadir target/tlc-$$model -config proofs/$$model.cfg proofs/$$model.tla; \
	done

.PHONY: measure-review
measure-review: binaries
	xcrun swiftc -Osize -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(MENU) tools/Review.swift -o target/release/measure-review
	target/release/measure-review

.PHONY: measure
measure: check
	@find $(APP) -type f -exec stat -f '%z' {} + | awk '{n += $$1} END {print "App bytes", n}'
	cargo run --release --locked --example measure

nose.toml: Makefile
	@awk '$$1=="diff" && $$2=="-u" && $$4 ~ /^target\// { path[++n]=$$3 } END { print "[query]\nexclude = ["; for (i=1;i<=n;i++) printf "  \"%s\"%s\n",path[i],(i<n?",":""); print "]" }' $< > $@

.PHONY: release-check release
release-check:
	node tools/Release.ts
release:
	node tools/Release.ts "$(TITLE)" "$(NOTES)"

.PHONY: public-check
public-check:
	@set -eu; repo=$$(gh repo view --json nameWithOwner --jq .nameWithOwner); \
	head=$$(gh api "repos/$$repo/commits/main" --jq .sha); \
	test "$$head" = "$$(git rev-parse HEAD)" || { echo "Published main differs from HEAD"; exit 1; }; \
	about=$$(git show HEAD:README.md | sed -n '/^\*\*/{s/^\*\*//;s/\*\*$$//;p;q;}'); \
	description=$$(gh api "repos/$$repo" --jq .description); \
	test -n "$$about" && test "$$about" = "$$description" || { echo "GitHub About differs from README"; exit 1; }; \
	echo "$$repo $$head — $$description"

.PHONY: sandbox offline site-assets site site-check site-serve site-deploy
sandbox offline: bundle
sandbox:
	node tools/Sandbox.ts
offline:
	node tools/Offline.ts
target/render-controls: $(MENU) site/scripts/RenderControls.swift native/Info.plist
	mkdir -p target
	xcrun swiftc -Osize -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(filter %.swift,$^) -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker native/Info.plist -o $@

site-assets: bundle target/render-controls
	node site/scripts/generate-assets.ts
site:
	node site/build.ts
site-check:
	pnpm --dir site run typecheck
	node site/build.ts
	node site/scripts/check-site.ts
	@if test "$$(uname)" = Darwin; then node tests/Cleanup.ts 'site-geometry-probe http' site/scripts/check-site.ts; fi
site-serve: site
	node site/scripts/serve.ts
site-deploy: site-check
	@set -eu; cd site && pnpm dlx wrangler deploy
