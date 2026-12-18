#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
if [[ "$(uname -s)" == Darwin ]]; then
  export MACOSX_DEPLOYMENT_TARGET=14.0
  xcrun --sdk macosx swiftc -typecheck Sources/*.swift
  xcrun --sdk macosx swiftc -typecheck Tools/make-icon.swift
  xcrun --sdk macosx swiftc Sources/DocumentActions.swift Tests/main.swift -o "$work/tests"
else
  echo "Skipping the macOS app type check on this platform."
  swiftc Sources/DocumentActions.swift Tests/main.swift -o "$work/tests"
fi
"$work/tests"
