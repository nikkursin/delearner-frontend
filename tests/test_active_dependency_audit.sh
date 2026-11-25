#!/usr/bin/env bash

set -euo pipefail

source_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
audit="$source_root/scripts/audit-active-dependencies.sh"

"$audit" "$source_root"

fixture_root="$(mktemp -d "${TMPDIR:-/tmp}/delearner-dependency-audit.XXXXXX")"
trap 'rm -rf "$fixture_root"' EXIT

assert_rejected() {
    local relative_path="$1"
    local content="$2"
    local fixture_path="$fixture_root/$relative_path"
    local status=0
    local output

    mkdir -p "$(dirname "$fixture_path")"
    printf '%s\n' "$content" > "$fixture_path"
    output="$("$audit" "$fixture_root" 2>&1)" || status=$?
    if [[ "$status" != 1 || "$output" != *"$fixture_path:"* ]]; then
        printf 'Expected the audit to reject %s, got status %s\n%s\n' \
            "$relative_path" "$status" "$output" >&2
        exit 1
    fi
    rm "$fixture_path"
}

printf '%s\n' 'find_package(Qt6 REQUIRED)' > "$fixture_root/CMakeLists.txt"
mkdir "$fixture_root/issues"
printf '%s\n' 'Previously built with Felgo.' > "$fixture_root/issues/completed.md"
"$audit" "$fixture_root"

assert_rejected CMakeLists.txt $'target_link_libraries(delearner PRIVATE\n    Felgo::Felgo)'
printf '%s\n' 'find_package(Qt6 REQUIRED)' > "$fixture_root/CMakeLists.txt"
assert_rejected main.cpp '#include <FelgoApplication>'
assert_rejected qml/Main.qml 'import Felgo 4.0'
assert_rejected android/build.gradle 'maven { url "https://maven.felgo.com" }'
assert_rejected android/AndroidManifest.xml '<application android:name="com.felgo.helper.FelgoApplication" />'

echo "Dependency audit regression fixtures passed."
