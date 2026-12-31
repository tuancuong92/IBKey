#!/bin/sh
# Builds the static library for this computer's architecture and calls it from Swift.
set -e
cd "$(dirname "$0")/.."
. ./rust-target.sh
export MACOSX_DEPLOYMENT_TARGET=13.0
arch=$(uname -m)
rust_target_for "$arch"
cargo build -q --release -p ibkey-ffi --target $rust_target
out=target/$rust_target/release
swiftc -target "$arch-apple-macos$MACOSX_DEPLOYMENT_TARGET" \
    -import-objc-header ibkey-ffi/include/ibkey.h \
    ibkey-ffi/examples/smoke.swift "$out/libibkey_ffi.a" -o "$out/swift-smoke"
"$out/swift-smoke"
