#!/usr/bin/env bash
set -euo pipefail

# Build Hemoglobin-3D Blood staticlibs for Apple platforms and package HemoglobinCore.xcframework.
#
# Usage:
#   ./apple/scripts/build_xcframework.sh              # macos-arm64 + ios-arm64 + ios-sim-arm64
#   ./apple/scripts/build_xcframework.sh --macos-only # fast dev iteration on macOS only
#
# Environment overrides:
#   BLOOD_BIN                 Path to `blood` compiler (default: `blood` in PATH)
#   BLOOD_IOS_SDK             iOS device SDK path (default: `xcrun --sdk iphoneos --show-sdk-path`)
#   BLOOD_IOS_SIMULATOR_SDK   iOS simulator SDK path (default: `xcrun --sdk iphonesimulator --show-sdk-path`)
#   BLOOD_MACOS_SDK           macOS SDK path (default: `xcrun --sdk macosx --show-sdk-path`)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPLE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${APPLE_DIR}/.." && pwd)"
GENERATED_DIR="${REPO_ROOT}/generated"
INCLUDE_DIR="${APPLE_DIR}/Sources/CHemoglobin/include"
FRAMEWORKS_DIR="${APPLE_DIR}/Frameworks"
STAGE_DIR="${FRAMEWORKS_DIR}/_build"
XCFRAMEWORK_PATH="${FRAMEWORKS_DIR}/HemoglobinCore.xcframework"
HEADER_STAGE="${STAGE_DIR}/headers"

BLOOD_BIN="${BLOOD_BIN:-blood}"
MACOS_ONLY=0

for arg in "$@"; do
    case "$arg" in
        --macos-only)
            MACOS_ONLY=1
            ;;
        -h|--help)
            sed -n '3,14p' "${BASH_SOURCE[0]}"
            exit 0
            ;;
        *)
            echo "error: unknown option '$arg'" >&2
            exit 1
            ;;
    esac
done

if ! command -v "${BLOOD_BIN}" >/dev/null 2>&1; then
    if [[ -x "${HOME}/.local/blood/blood" ]]; then
        BLOOD_BIN="${HOME}/.local/blood/blood"
    else
        echo "error: blood compiler not found in PATH or ~/.local/blood/blood" >&2
        exit 1
    fi
fi

if ! command -v xcrun >/dev/null 2>&1 || ! command -v xcodebuild >/dev/null 2>&1; then
    echo "error: xcrun and xcodebuild are required (run on macOS with Xcode installed)" >&2
    exit 1
fi

for required_file in \
    "${GENERATED_DIR}/hemo.h" \
    "${GENERATED_DIR}/hemo_types.h" \
    "${GENERATED_DIR}/hemo_types.metal"; do
    if [[ ! -f "${required_file}" ]]; then
        echo "error: missing generated ABI file: ${required_file}" >&2
        exit 1
    fi
done

echo "==> Preparing staging directories under ${FRAMEWORKS_DIR}"
rm -rf "${STAGE_DIR}" "${XCFRAMEWORK_PATH}"
mkdir -p "${STAGE_DIR}/macos-arm64" "${HEADER_STAGE}" "${INCLUDE_DIR}"

pushd "${REPO_ROOT}" >/dev/null

# 1. Build macOS arm64 staticlib and emit header for ABI verification.
MACOS_LIB="${STAGE_DIR}/macos-arm64/libhemoglobin.a"
EMITTED_HEADER="${STAGE_DIR}/hemo_emitted.h"

MACOS_TARGET_ARGS=()
if [[ -n "${BLOOD_MACOS_TARGET:-}" ]]; then
    MACOS_TARGET_ARGS=(--target "${BLOOD_MACOS_TARGET}")
fi

MACOS_SDK_PATH="${BLOOD_MACOS_SDK:-$(xcrun --sdk macosx --show-sdk-path)}"
export BLOOD_MACOS_SDK="${MACOS_SDK_PATH}"
export BLOOD_MACOSX_SDK="${MACOS_SDK_PATH}"
echo "==> Building macos-arm64 staticlib (SDK: ${BLOOD_MACOS_SDK})"
"${BLOOD_BIN}" build \
    --release \
    --emit staticlib \
    --emit-header "${EMITTED_HEADER}" \
    ${MACOS_TARGET_ARGS[@]+"${MACOS_TARGET_ARGS[@]}"} \
    -o "${MACOS_LIB}"

# 2. Verify emitted C header matches generated/hemo.h verbatim.
echo "==> Verifying generated/hemo.h matches emitted header"
if ! diff -u "${GENERATED_DIR}/hemo.h" "${EMITTED_HEADER}"; then
    echo "error: emitted hemo.h differs from generated/hemo.h — regenerate ABI files before packaging" >&2
    exit 1
fi

# 3. Verify HemoglobinShaders.metal structs & static_asserts stay in lockstep with generated/hemo_types.metal.
echo "==> Verifying generated/hemo_types.metal sync"
SHADER_METAL="${APPLE_DIR}/Sources/HemoglobinMetal/Shaders/HemoglobinShaders.metal"
if [[ -f "${SHADER_METAL}" ]]; then
    TYPES_LINES="$(wc -l < "${GENERATED_DIR}/hemo_types.metal" | tr -d ' ')"
    if ! diff -u "${GENERATED_DIR}/hemo_types.metal" <(head -n "${TYPES_LINES}" "${SHADER_METAL}"); then
        echo "error: HemoglobinShaders.metal header block differs from generated/hemo_types.metal" >&2
        exit 1
    fi
else
    echo "error: missing shader file: ${SHADER_METAL}" >&2
    exit 1
fi

# 4. Copy canonical C headers into CHemoglobin include directory and XCFramework Headers directory.
cp "${GENERATED_DIR}/hemo.h" "${INCLUDE_DIR}/hemo.h"
cp "${GENERATED_DIR}/hemo_types.h" "${INCLUDE_DIR}/hemo_types.h"
cp "${GENERATED_DIR}/hemo.h" "${HEADER_STAGE}/hemo.h"
cp "${GENERATED_DIR}/hemo_types.h" "${HEADER_STAGE}/hemo_types.h"
cp "${INCLUDE_DIR}/module.modulemap" "${HEADER_STAGE}/module.modulemap"

# Verify C11 _Static_assert checks pass cleanly with Apple Clang.
xcrun clang -std=c11 -fsyntax-only -I"${INCLUDE_DIR}" -x c - <<'EOF'
#include "hemo.h"
#include "hemo_types.h"
EOF

XCF_ARGS=(
    -library "${MACOS_LIB}"
    -headers "${HEADER_STAGE}"
)

if [[ "${MACOS_ONLY}" -eq 0 ]]; then
    mkdir -p "${STAGE_DIR}/ios-arm64" "${STAGE_DIR}/ios-sim-arm64"

    IOS_LIB="${STAGE_DIR}/ios-arm64/libhemoglobin.a"
    IOS_SIM_LIB="${STAGE_DIR}/ios-sim-arm64/libhemoglobin.a"

    export BLOOD_IOS_SDK="${BLOOD_IOS_SDK:-$(xcrun --sdk iphoneos --show-sdk-path)}"
    export BLOOD_IOS_SIMULATOR_SDK="${BLOOD_IOS_SIMULATOR_SDK:-$(xcrun --sdk iphonesimulator --show-sdk-path)}"

    echo "==> Building ios-arm64 staticlib (SDK: ${BLOOD_IOS_SDK})"
    "${BLOOD_BIN}" build \
        --release \
        --emit staticlib \
        --emit-header "${STAGE_DIR}/hemo_ios_emitted.h" \
        --target ios-arm64 \
        -o "${IOS_LIB}"

    if ! diff -u "${GENERATED_DIR}/hemo.h" "${STAGE_DIR}/hemo_ios_emitted.h"; then
        echo "error: ios-arm64 emitted hemo.h differs from generated/hemo.h" >&2
        exit 1
    fi

    echo "==> Building ios-sim-arm64 staticlib (SDK: ${BLOOD_IOS_SIMULATOR_SDK})"
    "${BLOOD_BIN}" build \
        --release \
        --emit staticlib \
        --emit-header "${STAGE_DIR}/hemo_ios_sim_emitted.h" \
        --target ios-sim-arm64 \
        -o "${IOS_SIM_LIB}"

    if ! diff -u "${GENERATED_DIR}/hemo.h" "${STAGE_DIR}/hemo_ios_sim_emitted.h"; then
        echo "error: ios-sim-arm64 emitted hemo.h differs from generated/hemo.h" >&2
        exit 1
    fi

    XCF_ARGS+=(
        -library "${IOS_LIB}"
        -headers "${HEADER_STAGE}"
        -library "${IOS_SIM_LIB}"
        -headers "${HEADER_STAGE}"
    )
fi

echo "==> Packaging ${XCFRAMEWORK_PATH}"
xcodebuild -create-xcframework "${XCF_ARGS[@]}" -output "${XCFRAMEWORK_PATH}"

popd >/dev/null

echo "==> Cleaning temporary staging files"
rm -rf "${STAGE_DIR}"

echo "==> Done! Packaged ${XCFRAMEWORK_PATH}"
