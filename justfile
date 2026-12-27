set shell := ["bash", "-euo", "pipefail", "-c"]
set positional-arguments := true

# Run every static check, test, and guardrail.
ci: scripts

# Blood checks, tests, and repository guardrails.
scripts: blood-check blood-test blood-guards

# Type-check and lint all Blood workspace packages.
blood-check:
    cd blood && blood check && blood lint bloodirino_core bloodirino_platform bloodirino_kitty bloodirino_net bloodirino_tui bloodirino_tool

# Report dead definitions across Blood workspace packages (advisory).
blood-dead:
    cd blood && blood lint --dead --entry bloodirino_tui.main --entry bloodirino_tool.main bloodirino_core bloodirino_platform bloodirino_kitty bloodirino_net bloodirino_tui bloodirino_tool

# Run all Blood workspace tests.
blood-test:
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood test

# Build and run repository guardrails and dependency budget.
blood-guards:
    mkdir -p blood/target
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood build bloodirino_tool.main -o target/bloodirino-tool
    ./blood/target/bloodirino-tool guards .

# Build the native Bloodirino TUI binary.
build:
    mkdir -p blood/target
    cd blood && BLOOD_HOST_CC="${BLOOD_HOST_CC:-${BLOOD_CC:-clang}}" BLOOD_CC="$PWD/cc.sh" blood build bloodirino_tui.main -o target/bloodirino

# Build and run Bloodirino.
run *args: build
    ./blood/target/bloodirino {{args}}

# Build and launch Bloodirino in offline demo mode.
demo: build
    ./blood/target/bloodirino --demo
