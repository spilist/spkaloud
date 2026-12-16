LEAN ?= $(or $(shell command -v lean),$(HOME)/.elan/bin/lean)
.PHONY: all check
all: app

COMMON := native/Language.swift native/Failure.swift native/Target.swift
MENU := native/Menu.swift native/Mark.swift $(COMMON)
CAPTURE := native/Capture.swift native/Session.swift native/Start.swift native/Activity.swift native/InteractionSettings.swift native/Selection.swift native/Route.swift native/Crop.swift $(COMMON)
APP := target/build/spkaloud.app
CONTENTS := $(APP)/Contents
SIGN_IDENTITY ?= Apple Development

.PHONY: app bundle run
app: bundle
	@if pgrep -fx "$(CURDIR)/target/spkaloud.app/Contents/MacOS/spkaloud" >/dev/null; then echo "Quit spkaloud before updating." >&2; exit 1; fi
	ditto $(APP) target/spkaloud.app
	codesign --verify --deep --strict target/spkaloud.app

run: app
	open target/spkaloud.app

bundle: target/release/spkaloud target/release/spka-capture target/spkaloud.icns
	cargo build --release --locked
	mkdir -p $(CONTENTS)/MacOS $(CONTENTS)/Resources
	cp target/spkaloud.icns $(CONTENTS)/Resources/
	cp target/spkaloud.icns target/release/
	cp target/release/spka target/release/spka-capture target/release/spkaloud $(CONTENTS)/MacOS
	cp native/App.plist $(CONTENTS)/Info.plist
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
	xcrun swiftc -O -parse-as-library -target $$(uname -m)-apple-macosx15.0 $^ -o $@

target/release/spka-capture: $(CAPTURE) native/Info.plist
	mkdir -p target/release
	xcrun swiftc -O -parse-as-library -target $$(uname -m)-apple-macosx15.0 $(filter %.swift,$^) -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker native/Info.plist -o $@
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
	xcrun swiftc -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(CAPTURE) tests/Fixture.swift -o target/test/spka-capture
	xcrun swiftc -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 $(MENU) tests/MenuFlow.swift -o target/test/menu-flow
	bash tests/check.sh

.PHONY: model
model:
	java -cp "$(TLA_JAR)" tlc2.TLC -workers 1 -metadir target/tlc -config proofs/Recording.cfg proofs/Recording.tla
