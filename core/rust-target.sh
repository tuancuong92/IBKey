# Sourced by the build scripts.

# rust_target_for ARCH: sets rust_target, or says how to install it.
rust_target_for() {
    case $1 in
        arm64) rust_target=aarch64-apple-darwin ;;
        x86_64) rust_target=x86_64-apple-darwin ;;
        *) echo "Không hỗ trợ kiến trúc $1." >&2; return 1 ;;
    esac
    if [ ! -d "$(rustc --print target-libdir --target $rust_target)" ]; then
        echo "Thiếu Rust target $rust_target. Chạy: rustup target add $rust_target" >&2
        return 1
    fi
}
