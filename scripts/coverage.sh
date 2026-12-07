#!/bin/bash
# The suite command of tdeck.yml; run it through ./scripts/tdeck.sh, which shows progress and enforces the 90% line gate.
# Runs swift test with LLVM coverage of Sources/WinBar on Xcode's toolchain (same scratch path as scripts/test.sh) and
# writes .build/xcode/coverage.json for tdeck. HTML report: COVERAGE_HTML=1. Extra arguments go to `swift test`.
set -euo pipefail
trap 'exit 1' ERR # any failing step (tests, llvm-cov) exits 1
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
build=.build/xcode
marker='@@tdeck-progress'

report_phase() {
    echo "$marker {\"phase\":\"$1\"}"
}

count_tests() {
    LLVM_PROFILE_FILE="$build/test-list.profraw" swift test list --skip-build --scratch-path "$build" --enable-code-coverage | wc -l | tr -d ' '
}

report_finished_tests() {
    awk -v marker="$marker" -v total="$1" '
        BEGIN {
            runSummary = "^[^ ]+ Test run with "
            testPassedOrFailed = "^[^ ]+ Test .* (passed|failed) after "
            testSkipped = "^[^ ]+ Test .* skipped"
            terminalControlCharacters = "[\004\010\r]"
            printf "%s {\"done\":0,\"total\":%d}\n", marker, total
        }
        { gsub(terminalControlCharacters, ""); print; fflush() }
        $0 ~ runSummary { next }
        $0 ~ testPassedOrFailed || $0 ~ testSkipped {
            finished++
            printf "%s {\"done\":%d,\"total\":%d}\n", marker, finished, total
            fflush()
        }
    '
}

run_tests_unbuffered() {
    # swift test block-buffers its output into a pipe, so run it on a pseudo-terminal to get each line as it happens
    NO_COLOR=1 script -q /dev/null swift test --scratch-path "$build" --enable-code-coverage "$@" < /dev/null
}

report_phase building
swift build --build-tests --scratch-path "$build" --enable-code-coverage
total=$(count_tests)
run_tests_unbuffered "$@" | report_finished_tests "$total"

bin="$build/debug/WinBarTests.xctest/Contents/MacOS/WinBarTests" # Xcode 26's swift-build layout; WinBar is linked in
prof="$build/debug/codecov/default.profdata"
ignore='(\.build|Tests)/|SelfTest\.swift' # dependencies, tests, and test code living in Sources
xcrun llvm-cov export "$bin" -instr-profile="$prof" -ignore-filename-regex="$ignore" -summary-only > "$build/coverage.json"
if [[ -n "${COVERAGE_HTML:-}" ]]; then
    xcrun llvm-cov show "$bin" -instr-profile="$prof" -ignore-filename-regex="$ignore" -format=html -output-dir="$build/coverage"
    echo "HTML: $build/coverage/index.html"
fi
