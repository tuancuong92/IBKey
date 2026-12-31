# Sourced by the other scripts.
set -e
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=13.0
rust_target=aarch64-apple-darwin
cargo build -q --release --manifest-path ../core/Cargo.toml -p ibkey-ffi --target $rust_target
library=../core/target/$rust_target/release/libibkey_ffi.a
mkdir -p build
compile() {
    swiftc -O -swift-version 5 -target arm64-apple-macos$MACOSX_DEPLOYMENT_TARGET \
        -import-objc-header ../core/ibkey-ffi/include/ibkey.h "$@" "$library"
}
