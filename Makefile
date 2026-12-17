LEAN ?= $(or $(shell command -v lean),$(HOME)/.elan/bin/lean)
.PHONY: all check
all: app

COMMON := native/Movie.swift native/Language.swift native/Failure.swift native/Target.swift
MENU := native/RangePicker.swift native/Session.swift native/Menu.swift native/Mark.swift $(COMMON)
CAPTURE := native/Annotation.swift native/Visual.swift native/Capture.swift native/Media.swift native/Meter.swift native/Session.swift native/Start.swift native/Activity.swift native/InteractionSettings.swift native/Selection.swift native/Route.swift native/Crop.swift $(COMMON)
APP := target/build/spkaloud.app
CONTENTS := $(APP)/Contents
SIGN_IDENTITY ?= -
DEV_APP := target/$(if $(filter -,$(SIGN_IDENTITY)),local/,)spkaloud.app

.PHONY: app bundle run install
INSTALL_HOME ?= $(HOME)
INSTALLED := $(INSTALL_HOME)/Applications/spkaloud.app
CLI := $(INSTALL_HOME)/.local/bin/spka
install: bundle
	@set -eu; app="$(INSTALLED)"; cli="$(CLI)"; bin="$$app/Contents/MacOS/spka"; \
	if test -L "$$app" || { test -e "$$app" && ! test -x "$$app/Contents/MacOS/spkaloud"; }; then echo "Existing path at $$app. Move it first." >&2; exit 1; fi; \
	if { test -L "$$cli" || test -e "$$cli"; } && test "$$(readlink "$$cli" || true)" != "$$bin"; then echo "Existing command at $$cli. Move it first." >&2; exit 1; fi; \
	if pgrep -x spkaloud >/dev/null || pgrep -x spka-capture >/dev/null; then echo "Finish recording and quit spkaloud first." >&2; exit 1; fi; \
	if test -d "$$app" && test "$(SIGN_IDENTITY)" = "-" && ! codesign -dv "$$app" 2>&1 | grep -q 'Signature=adhoc'; then echo "Use the original SIGN_IDENTITY to update this installation." >&2; exit 1; fi; \
	mkdir -p "$$(dirname "$$app")" "$$(dirname "$$cli")"; \
	ditto "$(APP)" "$$app"; codesign --verify --deep --strict "$$app"; \
	test -L "$$cli" || ln -s "$$bin" "$$cli"; \
	printf 'Installed %s\nCLI %s\n' "$$app" "$$cli"

app: bundle
	@if pgrep -fx "$(CURDIR)/$(DEV_APP)/Contents/MacOS/spkaloud" >/dev/null; then echo "Quit spkaloud before updating." >&2; exit 1; fi
	ditto $(APP) $(DEV_APP)
	codesign --verify --deep --strict $(DEV_APP)

run: app
	open $(if $(filter 1,$(DEBUG)),--env SPKA_DEBUG=1) $(DEV_APP)

bundle: target/release/spkaloud target/release/spka-capture target/spkaloud.icns
	cargo build --release --locked
	mkdir -p $(CONTENTS)/MacOS $(CONTENTS)/Resources
	cp target/spkaloud.icns $(CONTENTS)/Resources/
	cp target/spkaloud.icns target/release/
	cp target/release/spka target/release/spka-capture target/release/spkaloud $(CONTENTS)/MacOS
	cp native/App.plist $(CONTENTS)/Info.plist
	plutil -insert CFBundleShortVersionString -string "$$(target/release/spka --version | cut -d' ' -f2)" $(CONTENTS)/Info.plist
	@codesign --force --timestamp=none --sign "$(SIGN_IDENTITY)" -i com.spilist.spkaloud.cli $(CONTENTS)/MacOS/spka
	@codesign --force --timestamp=none --sign "$(SIGN_IDENTITY)" -i com.spilist.spkaloud.capture $(CONTENTS)/MacOS/spka-capture
	@codesign --force --timestamp=none --sign "$(SIGN_IDENTITY)" $(APP)
	codesign --verify --deep --strict $(APP)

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
check: bundle
	cargo fmt --check
	cargo test --locked
	cargo clippy --locked -- -D warnings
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
	mkdir -p target/test
	cp target/release/spka target/spkaloud.icns target/test/
	xcrun swiftc -Osize -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(CAPTURE) tests/Fixture.swift -o target/test/spka-capture
	xcrun swiftc -Osize -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(MENU) tests/MenuFlow.swift -o target/test/menu-flow
	bash tests/check.sh

.PHONY: model
model:
	java -cp "$(TLA_JAR)" tlc2.TLC -workers 1 -metadir target/tlc -config proofs/Recording.cfg proofs/Recording.tla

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

.PHONY: sandbox offline
sandbox offline: bundle
sandbox:
	bash tools/Sandbox.sh
offline:
	bash tools/Offline.sh
