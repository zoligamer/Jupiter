#!/usr/bin/env bash
# ==============================================================================
# Jupiter APK Renamer & SHA-256 Checksum Generator
#
# Renames built Flutter APKs into GitHub Release naming conventions:
#   - Jupiter_Universal_vX.X.X.apk
#   - Jupiter_ARM8_vX.X.X.apk (arm64-v8a)
#   - Jupiter_ARM7_vX.X.X.apk (armeabi-v7a)
#   - Jupiter_x86_64_vX.X.X.apk (x86_64)
#
# Also computes fresh SHA-256 checksum files for each APK:
#   - <filename>.apk.sha256
#   - <filename>.sha256
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_DIR="${SCRIPT_DIR}/build/app/outputs/flutter-apk"

# Parse CLI arguments
DO_COPY=false
VERSION=""

for arg in "$@"; do
    case "$arg" in
        --copy|-c)
            DO_COPY=true
            ;;
        --help|-h)
            echo "Usage: ./rename_apks.sh [VERSION] [--copy]"
            echo "  VERSION:    Optional semantic version (e.g. 2.3.0). Defaults to pubspec.yaml."
            echo "  --copy, -c: Copy files instead of renaming (moving) them."
            exit 0
            ;;
        *)
            if [[ -z "$VERSION" ]]; then
                VERSION="${arg#v}" # Strip leading 'v' if present
            fi
            ;;
    esac
done

# If no version was passed, read it from pubspec.yaml
if [[ -z "$VERSION" ]]; then
    if [[ ! -f "${SCRIPT_DIR}/pubspec.yaml" ]]; then
        echo "Error: pubspec.yaml not found at ${SCRIPT_DIR}/pubspec.yaml" >&2
        exit 1
    fi
    VERSION=$(grep -E '^version:' "${SCRIPT_DIR}/pubspec.yaml" | head -n1 | sed -E 's/version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+).*/\1/')
fi

if [[ -z "$VERSION" ]]; then
    echo "Error: Could not determine version from pubspec.yaml or arguments." >&2
    exit 1
fi

echo "=================================================="
echo " Jupiter APK Renamer (Target Version: v${VERSION})"
echo " Directory: ${APK_DIR}"
echo " Mode:      $([ "$DO_COPY" = true ] && echo "COPY" || echo "RENAME (MOVE)")"
echo "=================================================="

if [[ ! -d "$APK_DIR" ]]; then
    echo "Error: Directory ${APK_DIR} does not exist. Run 'flutter build apk' first!" >&2
    exit 1
fi

cd "$APK_DIR"

# Clean up interim unversioned sha files and non-apk sha files if present
rm -f Jupiter_Universal.apk.sha256 Jupiter_Universal.sha256 \
      Jupiter_ARM8.apk.sha256 Jupiter_ARM8.sha256 \
      Jupiter_ARM7.apk.sha256 Jupiter_ARM7.sha256 \
      Jupiter_x86_64.apk.sha256 Jupiter_x86_64.sha256 \
      Jupiter_*.sha256 2>/dev/null || true

# Target definitions
declare -A TARGETS=(
    ["Jupiter_Universal_v${VERSION}"]="app-release.apk Jupiter_Universal.apk app-universal-release.apk"
    ["Jupiter_ARM8_v${VERSION}"]="app-arm64-v8a-release.apk Jupiter_ARM8.apk"
    ["Jupiter_ARM7_v${VERSION}"]="app-armeabi-v7a-release.apk Jupiter_ARM7.apk"
    ["Jupiter_x86_64_v${VERSION}"]="app-x86_64-release.apk Jupiter_x86_64.apk"
)

TARGET_ORDER=(
    "Jupiter_Universal_v${VERSION}"
    "Jupiter_ARM8_v${VERSION}"
    "Jupiter_ARM7_v${VERSION}"
    "Jupiter_x86_64_v${VERSION}"
)

PROCESSED_COUNT=0

for target in "${TARGET_ORDER[@]}"; do
    candidates="${TARGETS[$target]}"
    target_apk="${target}.apk"
    found_src=""

    for src in $candidates; do
        if [[ -f "$src" && "$src" != "$target_apk" ]]; then
            found_src="$src"
            break
        fi
    done

    if [[ -n "$found_src" ]]; then
        if [ "$DO_COPY" = true ]; then
            echo -e "\n[+] Copying: ${found_src} -> ${target_apk}"
            cp "$found_src" "$target_apk"
        else
            echo -e "\n[+] Renaming: ${found_src} -> ${target_apk}"
            mv "$found_src" "$target_apk"
            # Remove stale hashes of the source file
            rm -f "${found_src}.sha1" "${found_src}.sha256" 2>/dev/null || true
        fi
    elif [[ -f "$target_apk" ]]; then
        echo -e "\n[*] Already present: ${target_apk}"
    else
        continue
    fi

    # Calculate SHA-256
    sha256_hash=$(sha256sum "$target_apk" | awk '{print $1}')
    file_size=$(ls -lh "$target_apk" | awk '{print $5}')

    # Write ONLY .apk.sha256 file
    echo "${sha256_hash}  ${target_apk}" > "${target_apk}.sha256"
    rm -f "${target}.sha256" 2>/dev/null || true

    echo "    Size:    ${file_size}"
    echo "    SHA-256: ${sha256_hash}"
    echo "    Created: ${target_apk}.sha256"

    PROCESSED_COUNT=$((PROCESSED_COUNT + 1))
done

if [[ $PROCESSED_COUNT -eq 0 ]]; then
    echo -e "\nNo APK files found to process in ${APK_DIR}."
    echo "Make sure you ran 'flutter build apk' or 'flutter build apk --split-per-abi'."
    exit 1
fi

echo -e "\n=================================================="
echo " Successfully processed ${PROCESSED_COUNT} APK(s) for v${VERSION}!"
echo " Release assets ready in: ${APK_DIR}"
echo "=================================================="
ls -lh Jupiter_*_v${VERSION}*
