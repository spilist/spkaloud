LEAN ?= $(or $(shell command -v lean),$(HOME)/.elan/bin/lean)
.PHONY: all check
all: app

APP ?= target/spkaloud.app/Contents
.PHONY: app
app: target/release/spkaloud target/release/spka-capture target/spkaloud.icns
	cargo build --release --locked
	mkdir -p $(APP)/MacOS $(APP)/Resources
	cp target/spkaloud.icns $(APP)/Resources/
	cp target/spkaloud.icns target/release/
	cp target/release/spka target/release/spka-capture target/release/spkaloud $(APP)/MacOS
	cp native/App.plist $(APP)/Info.plist
	codesign --force --sign - $(APP)/..
	codesign --verify --deep --strict $(APP)/..

target/spkaloud.icns: native/Mark.swift tools/Icon.swift
	mkdir -p target/spkaloud.iconset
	xcrun swiftc -parse-as-library $^ -o target/icon
	target/icon target/spkaloud.iconset
	iconutil -c icns target/spkaloud.iconset -o $@

target/release/spkaloud: native/Menu.swift native/Mark.swift native/Language.swift native/Failure.swift
	mkdir -p target/release
	xcrun swiftc -O -parse-as-library -target $$(uname -m)-apple-macosx15.0 $^ -o $@

target/release/spka-capture: native/Capture.swift native/Activity.swift native/InteractionSettings.swift native/Language.swift native/Failure.swift native/Selection.swift native/Info.plist
	mkdir -p target/release
	xcrun swiftc -O -parse-as-library -target $$(uname -m)-apple-macosx15.0 $(filter %.swift,$^) -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker native/Info.plist -o $@
	codesign -f -s - -i com.spilist.spkaloud.capture $@

check: all
	cargo fmt --check
	cargo test --locked
	cargo clippy --locked -- -D warnings
	$(LEAN) --run proofs/Timeline.lean > target/timeline.rs
	diff -u src/timeline.rs target/timeline.rs
	mkdir -p target/test
	cp target/release/spka target/spkaloud.icns target/test/
	xcrun swiftc -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 native/Capture.swift native/Activity.swift native/InteractionSettings.swift native/Language.swift native/Failure.swift tests/Fixture.swift -o target/test/spka-capture
	xcrun swiftc -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 native/Menu.swift native/Mark.swift native/Language.swift native/Failure.swift tests/MenuFlow.swift -o target/test/menu-flow
	bash tests/check.sh

.PHONY: model
model:
	java -cp "$(TLA_JAR)" tlc2.TLC -workers 1 -metadir target/tlc -config proofs/Recording.cfg proofs/Recording.tla
