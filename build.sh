#!/bin/bash
#
# ActionLingo 打包脚本。
#
# 用法：
#   ./build.sh roothide
#   ./build.sh rootless
#   ./build.sh rootful
#
# 可选环境变量：
#   THEOS=/path/to/theos
#

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

if [[ -z "${THEOS:-}" || ! -d "${THEOS:-}" ]]; then
    for candidate in "${HOME}/theos" /opt/theos "${HOME}/theos-roothide"; do
        if [[ -d "$candidate" ]]; then
            THEOS="$candidate"
            break
        fi
    done
fi
if [[ -z "${THEOS:-}" || ! -d "$THEOS" ]]; then
    echo "error: no Theos install found; set THEOS to your Theos path" >&2
    exit 1
fi
export THEOS

MAKE_BIN="$(command -v gmake || command -v make)"
PACKAGE_ID="$(awk -F': ' '/^Package:/{print $2; exit}' "$ROOT/control")"

cleanup_build_artifacts() {
    "$MAKE_BIN" clean >/dev/null 2>&1 || true
    find "$ROOT" -type d -name .theos -prune -exec rm -rf {} + 2>/dev/null || true
    find "$ROOT" -type f \( -name '.DS_Store' -o -name '*.o' -o -name '*.Td' -o -name '*.stamp' \) -delete 2>/dev/null || true
}

build_one() {
    local label="$1"
    local theos_scheme="$2"
    echo "==> Building ${label} package (THEOS=${THEOS})…"
    THEOS_PACKAGE_SCHEME="$theos_scheme" "$MAKE_BIN" clean >/dev/null 2>&1 || true
    THEOS_PACKAGE_SCHEME="$theos_scheme" "$MAKE_BIN" package FINALPACKAGE=1
}

scheme="${1:-}"
case "$scheme" in
    -h|--help|help)
        echo "Usage: ./build.sh [roothide|rootless|rootful]"
        exit 0
        ;;
    roothide|rootless|rootful) ;;
    *)
        echo "error: unknown scheme '$scheme'" >&2
        echo "Usage: ./build.sh [roothide|rootless|rootful]" >&2
        exit 1
        ;;
esac

trap cleanup_build_artifacts EXIT

case "$scheme" in
    roothide) build_one roothide roothide ;;
    rootless) build_one rootless rootless ;;
    rootful)  build_one rootful "" ;;
esac

echo "==> Done. Packages in ./packages/:"
ls -1 "$ROOT/packages/${PACKAGE_ID}_"*.deb 2>/dev/null || true
