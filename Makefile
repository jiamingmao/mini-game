.PHONY: web macos test check-wasm

web: check-wasm
	cargo build --release --target wasm32-unknown-unknown
	node apps/web/build.mjs

check-wasm:
	@rustup target list --installed | grep -qx wasm32-unknown-unknown || rustup target add wasm32-unknown-unknown

macos:
	cargo build --release
	bash apps/macos/build.sh

test: web
	cargo test
	node --test apps/web/engine.test.mjs

.PHONY: test-macos
test-macos: web
	cargo build --release
	xcrun --sdk macosx swiftc -O -I apps/macos -L target/release -lripple \
		apps/macos/Board.swift tests/NativeTrace.swift -o target/NativeTrace
	node tests/consistency.mjs

.PHONY: test-e2e
test-e2e: web tests/e2e/node_modules/.package-lock.json
	npm --prefix tests/e2e test

tests/e2e/node_modules/.package-lock.json: tests/e2e/package.json tests/e2e/package-lock.json
	npm --prefix tests/e2e ci --no-audit --no-fund

.PHONY: test-e2e-macos test-e2e-all
test-e2e-macos: macos
	xcrun --sdk macosx swiftc -target "$$(uname -m)-apple-macos14.0" \
		tests/macos/*.swift -o target/RippleE2E
	target/RippleE2E

test-e2e-all: test-e2e test-e2e-macos
