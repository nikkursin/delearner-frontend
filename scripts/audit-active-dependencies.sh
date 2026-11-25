#!/usr/bin/env bash

set -euo pipefail

source_root="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

if ! command -v rg >/dev/null 2>&1; then
    echo "Required tool is unavailable: rg" >&2
    exit 2
fi

scan_paths=()
for candidate in CMakeLists.txt README.md main.cpp src qml assets android ios macx win scripts tests; do
    if [[ -e "$source_root/$candidate" ]]; then
        scan_paths+=("$source_root/$candidate")
    fi
done

if [[ ${#scan_paths[@]} -eq 0 ]]; then
    echo "No active application surfaces found under: $source_root" >&2
    exit 2
fi

# These checks deliberately name the framework in rejection patterns.
status=0
rg --no-config --with-filename --line-number --ignore-case --hidden --no-ignore \
      --glob '!audit-active-dependencies.sh' \
      --glob '!test_active_dependency_audit.sh' \
      --glob '!TestAndroidPackaging.cmake' \
      --glob '!TestIosPackaging.cmake' \
      --glob '!TestPlainQtRuntime.cmake' \
      'felgo' "${scan_paths[@]}" || status=$?

case "$status" in
    0) echo "Active framework dependency detected." >&2; exit 1 ;;
    1) echo "Active dependency audit passed." ;;
    *) echo "Active dependency audit could not scan the source tree." >&2; exit 2 ;;
esac
