.PHONY: all check
all: target/release/spka-capture
	cargo build --release --locked

target/release/spka-capture: native/Capture.swift native/Info.plist
	mkdir -p target/release
	xcrun swiftc -O -parse-as-library -target $$(uname -m)-apple-macosx15.0 $< -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker native/Info.plist -o $@
	codesign -f -s - -i com.spilist.spkaloud.capture $@
