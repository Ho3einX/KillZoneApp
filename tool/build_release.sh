#!/usr/bin/env bash
# Obfuscated release builds for KILLZONE. See docs/BUILD_RELEASE.md.
#
#   tool/build_release.sh appbundle      # Play Store .aab
#   tool/build_release.sh apk            # per-ABI APKs
#   tool/build_release.sh ipa            # iOS (needs an ios/ runner + macOS)
#
# Required env:  API_BASE_URL   e.g. https://api.killzone.ir/api/v1
# Optional env:  APP_VERSION, API_PINS, API_PINNED_HOSTS, PINNING_ENABLED (default
#                true when API_PINS is set), BLOCK_PROXY (default true)
set -euo pipefail

target="${1:-appbundle}"
: "${API_BASE_URL:?set API_BASE_URL, e.g. https://api.killzone.ir/api/v1}"
symbols_dir="build/symbols/${target}"

defines=(--dart-define=API_BASE_URL="${API_BASE_URL}")
[[ -n "${APP_VERSION:-}" ]] && defines+=(--dart-define=APP_VERSION="${APP_VERSION}")
if [[ -n "${API_PINS:-}" ]]; then
  defines+=(--dart-define=PINNING_ENABLED="${PINNING_ENABLED:-true}" --dart-define=API_PINS="${API_PINS}")
  [[ -n "${API_PINNED_HOSTS:-}" ]] && defines+=(--dart-define=API_PINNED_HOSTS="${API_PINNED_HOSTS}")
  [[ -n "${BLOCK_PROXY:-}" ]] && defines+=(--dart-define=BLOCK_PROXY="${BLOCK_PROXY}")
else
  echo "warning: API_PINS not set - building WITHOUT certificate pinning" >&2
fi

extra=()
[[ "${target}" == "apk" ]] && extra+=(--split-per-abi)

flutter build "${target}" --release \
  --obfuscate --split-debug-info="${symbols_dir}" \
  ${extra[@]+"${extra[@]}"} "${defines[@]}"

echo "Symbols for de-obfuscating stack traces: ${symbols_dir} (archive them per release; never ship them)"
