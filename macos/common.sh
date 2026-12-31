# Sourced by the other scripts.
set -e
cd "$(dirname "$0")"
. ../core/rust-target.sh
export MACOSX_DEPLOYMENT_TARGET=13.0
mkdir -p build

# compile_for ARCH SWIFTC_ARGUMENTS...: builds the Rust library for ARCH, then links against it.
compile_for() {
    arch=$1
    shift
    rust_target_for "$arch"
    cargo build -q --release --manifest-path ../core/Cargo.toml -p ibkey-ffi --target $rust_target
    swiftc -O -swift-version 5 -target "$arch-apple-macos$MACOSX_DEPLOYMENT_TARGET" \
        -import-objc-header ../core/ibkey-ffi/include/ibkey.h "$@" \
        ../core/target/$rust_target/release/libibkey_ffi.a
}

# For this computer's architecture.
compile() {
    compile_for "$(uname -m)" "$@"
}
