#!/bin/sh
# Builds the static library for Apple silicon and calls it from Swift.
set -e
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=13.0
target=aarch64-apple-darwin
cargo build -q --release -p ibkey-ffi --target $target
out=target/$target/release
swiftc -target arm64-apple-macos13.0 -import-objc-header ibkey-ffi/include/ibkey.h \
    ibkey-ffi/examples/smoke.swift "$out/libibkey_ffi.a" -o "$out/swift-smoke"
"$out/swift-smoke"
