LEAN ?= $(or $(shell command -v lean),$(HOME)/.elan/bin/lean)
TLA_JAR ?= $(wildcard target/tla2tools.jar)
.PHONY: all check comments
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
install: binaries target/publish
	@set -eu; app="$(INSTALLED)"; cli="$(CLI)"; bin="$$app/Contents/MacOS/spka"; \
	if test -L "$$app" || { test -e "$$app" && ! test -x "$$app/Contents/MacOS/spkaloud"; }; then echo "Existing path at $$app. Move it first." >&2; exit 1; fi; \
	if { test -L "$$cli" || test -e "$$cli"; } && test "$$(readlink "$$cli" || true)" != "$$bin"; then echo "Existing command at $$cli. Move it first." >&2; exit 1; fi; \
	if ps -ax -o comm= | grep -Fxq -e "$$app/Contents/MacOS/spkaloud" -e "$$app/Contents/MacOS/spka-capture" -e "$$bin"; then echo "Finish recording and quit spkaloud first." >&2; exit 1; fi; \
	mkdir -p "$$(dirname "$$app")" "$$(dirname "$$cli")"; \
	bash tools/Bundle.sh "$$app" "$(ID)" "$(SIGN_IDENTITY)" 0 install; \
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
	cargo build --release --locked
	cp target/spkaloud.icns target/release/

target/publish: tools/Publish.swift
	mkdir -p target
	xcrun swiftc $< -o $@

app bundle hardened distribution: binaries target/publish
	@if test "$@" = app && { pgrep -x spkaloud >/dev/null || ps -ax -o comm= | grep -Fxq "$(CURDIR)/$(APP)/Contents/MacOS/spka-capture"; }; then echo "Finish recording and quit spkaloud before updating." >&2; exit 1; fi
	@bash tools/Bundle.sh "$(APP)" "$(ID)" "$(SIGN_IDENTITY)" "$(if $(filter app,$@),$(DEBUG),0)" "$@"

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
check: comments check-generated check-focus bundle
	cargo fmt --check
	cargo test --locked
	cargo clippy --locked -- -D warnings
	mkdir -p target/test
	cp target/release/spka target/spkaloud.icns target/test/
	xcrun swiftc -Osize -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(CAPTURE) tests/Fixture.swift -o target/test/spka-capture
	xcrun swiftc -Onone -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(MENU) tests/MenuFlow.swift tests/Listening.swift -o target/test/menu-flow
	bash tests/Review.sh
	bash tests/check.sh
	python3 tests/Export.py
	python3 tests/Cleanup.py 'test/spka start --display' bash tests/check.sh
	@$(MAKE) check-model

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

comments:
	python3 tools/Comments.py --self-test
	python3 tools/Comments.py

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
	rustc --edition=2024 -O tools/measure.rs -o target/measure
	target/measure

nose.toml: Makefile
	@awk '$$1=="diff" && $$2=="-u" && $$4 ~ /^target\// { path[++n]=$$3 } END { print "[query]\nexclude = ["; for (i=1;i<=n;i++) printf "  \"%s\"%s\n",path[i],(i<n?",":""); print "]" }' $< > $@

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
	bash tools/Sandbox.sh
offline:
	bash tools/Offline.sh
target/render-controls: $(MENU) site/scripts/RenderControls.swift native/Info.plist
	mkdir -p target
	xcrun swiftc -Osize -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(filter %.swift,$^) -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker native/Info.plist -o $@

site-assets: bundle target/render-controls
	bash site/scripts/generate-assets.sh
site:
	node site/build.ts
site-check:
	npm --prefix site run typecheck
	node site/build.ts
	node site/scripts/check-site.ts
	@if test "$$(uname)" = Darwin; then python3 tests/Cleanup.py 'site-geometry-probe http' node site/scripts/check-site.ts; fi
site-serve: site
	node site/scripts/serve.ts
site-deploy: site-check
	@set -eu; cd site && npx --yes wrangler deploy
