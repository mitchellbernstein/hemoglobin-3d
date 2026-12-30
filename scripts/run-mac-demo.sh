#!/usr/bin/env bash
set -euo pipefail

# Build and launch the native macOS Metal Hemoglobin-3D onboarding demo in one command.
# Usage: ./scripts/run-mac-demo.sh

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "error: run-mac-demo.sh requires macOS (Darwin) with Xcode 16+ and Metal." >&2
    echo "On Linux, run 'make all' or serve web/ for the WASM + WebGPU/WebGL2 demo." >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

BLOOD_VERSION="0.0.28"
BLOOD_MACOS_ARM64_SHA256="67037f4b13d6e8eacfd9f320dac2a02f9f6fe393263bed06d02ba281db2d9ee1"

if ! command -v blood >/dev/null 2>&1 && [[ ! -x "${HOME}/.local/blood/blood" ]]; then
    if [[ "$(uname -m)" != "arm64" ]]; then
        echo "error: blood v${BLOOD_VERSION} auto-install only covers macOS arm64 (Apple Silicon)." >&2
        echo "Install Blood manually from https://github.com/anomalyco/blood/releases/tag/v${BLOOD_VERSION}" >&2
        exit 1
    fi
    echo "==> Installing Blood v${BLOOD_VERSION} (macOS arm64, SHA-256 verified)"
    archive="blood-${BLOOD_VERSION}-macos-arm64.tar.gz"
    url="https://github.com/anomalyco/blood/releases/download/v${BLOOD_VERSION}/${archive}"
    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    curl -fsSL --retry 3 -o "${tmpdir}/${archive}" "${url}"
    echo "${BLOOD_MACOS_ARM64_SHA256}  ${tmpdir}/${archive}" | shasum -a 256 -c -
    mkdir -p "${HOME}/.local/blood"
    tar -xzf "${tmpdir}/${archive}" -C "${HOME}/.local/blood"
    chmod +x "${HOME}/.local/blood/blood"
fi

export PATH="${HOME}/.local/blood:${PATH}"

cd "${REPO_ROOT}"
echo "==> Building HemoglobinCore.xcframework (macOS arm64)"
./apple/scripts/build_xcframework.sh --macos-only

echo "==> Launching MeadowDemo (SwiftUI + Metal 3.x)"
cd "${REPO_ROOT}/apple"
exec swift run -c release MeadowDemo
