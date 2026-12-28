set shell := ["bash", "-euo", "pipefail", "-c"]
set positional-arguments := true

# Run every static check, test, and guardrail.
ci: scripts

# Blood checks, tests, and repository guardrails.
scripts: blood-check blood-test blood-guards

# Type-check and lint all 14 Capillary Blood workspace packages.
blood-check:
    cd blood && blood check && blood lint capillary_caps capillary_core capillary_platform capillary_kitty capillary_media capillary_source_twitch capillary_source_kick capillary_source_youtube capillary_source_x capillary_hub capillary_tui capillary_headless capillary_wasm capillary_tool

# Report dead definitions across Blood workspace packages (advisory).
blood-dead:
    cd blood && blood lint --dead --entry capillary_tui.main --entry capillary_headless.main --entry capillary_tool.main capillary_caps capillary_core capillary_platform capillary_kitty capillary_media capillary_source_twitch capillary_source_kick capillary_source_youtube capillary_source_x capillary_hub capillary_tui capillary_headless capillary_wasm capillary_tool

# Run all Blood workspace tests.
blood-test:
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood test

# Build and run repository guardrails and dependency budget.
blood-guards:
    mkdir -p blood/target
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood build capillary_tool.main -o target/capillary-tool
    ./blood/target/capillary-tool guards .

# Build the native Capillary TUI and headless binaries.
build:
    mkdir -p blood/target
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood build capillary_tui.main -o target/capillary
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood build capillary_headless.main -o target/capillary-headless

# Build the WebAssembly core module.
build-wasm:
    mkdir -p blood/target
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood build capillary_wasm.cdylib_root --target wasm32-unknown-unknown --emit cdylib -o target/capillary.wasm

# Build the native shared library and C header for desktop/mobile/iOS embedding.
build-cdylib:
    mkdir -p blood/target
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood build capillary_wasm.cdylib_root --emit cdylib --emit-header target/capillary.h -o target/libcapillary.so

# Build and run Capillary TUI.
run *args: build
    ./blood/target/capillary {{args}}

# Build and launch Capillary TUI in multi-platform offline demo mode.
demo: build
    ./blood/target/capillary --demo

# Build and launch the OBS Browser Source HTTP/SSE overlay server in demo mode.
overlay-demo: build
    ./blood/target/capillary-headless --overlay-http 8787 --demo

# Build and launch the headless AI/script NDJSON stdio bridge in demo mode.
headless-demo: build
    ./blood/target/capillary-headless --stdio --demo
