#!/bin/sh
# Runs every test: the engine, the C interface from Swift, and the app.
set -e
cd "$(dirname "$0")"
(cd core && cargo test -q)
core/ibkey-ffi/swift-smoke.sh
macos/test.sh
