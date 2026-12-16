LEAN ?= $(or $(shell command -v lean),$(HOME)/.elan/bin/lean)
.PHONY: all check
all: target/release/spka-capture
	cargo build --release --locked

target/release/spka-capture: native/Capture.swift native/Info.plist
	mkdir -p target/release
	xcrun swiftc -O -parse-as-library -target $$(uname -m)-apple-macosx15.0 $< -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker native/Info.plist -o $@
	codesign -f -s - -i com.spilist.spkaloud.capture $@

check: all
	cargo fmt --check
	cargo clippy --locked -- -D warnings
	$(LEAN) --run proofs/Timeline.lean > target/timeline.rs
	diff -u src/timeline.rs target/timeline.rs
	mkdir -p target/test
	cp target/release/spka target/test/
	xcrun swiftc -parse-as-library -DFIXTURE -target $$(uname -m)-apple-macosx15.0 native/Capture.swift tests/Fixture.swift -o target/test/spka-capture
	bash tests/check.sh

.PHONY: model
model:
	java -cp "$(TLA_JAR)" tlc2.TLC -workers 1 -metadir target/tlc -config proofs/Recording.cfg proofs/Recording.tla
