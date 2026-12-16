#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
if [[ "$MODE" == "--debug" || "$MODE" == "debug" ]]; then
    export CONFIGURATION=debug
fi
APP_NAME="ForgeClip"
PROCESS_NAME="ForgeClipApp"
BUNDLE_ID="dev.forgeclip.ForgeClip"
INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="$ROOT_DIR/.build/app/$APP_NAME.app"
APP_BINARY="$APP_BUNDLE/Contents/MacOS/$PROCESS_NAME"
INSTALLED_APP="$INSTALL_DIR/$APP_NAME.app"

cd "$ROOT_DIR"

stop_running_app() {
    pkill -x "$PROCESS_NAME" >/dev/null 2>&1 || true
}

build_bundle() {
    scripts/build-app-bundle.sh
}

open_app() {
    /usr/bin/open -n "$APP_BUNDLE"
}

install_app() {
    mkdir -p "$INSTALL_DIR"
    rm -rf "$INSTALLED_APP"
    ditto "$APP_BUNDLE" "$INSTALLED_APP"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$INSTALLED_APP"
    xattr -d com.apple.quarantine "$INSTALLED_APP" >/dev/null 2>&1 || true
    echo "Installed $INSTALLED_APP"
}

usage() {
    echo "usage: $0 [run|--install|install|--debug|debug|--logs|logs|--telemetry|telemetry|--verify|verify]" >&2
}

stop_running_app
build_bundle

case "$MODE" in
    run)
        open_app
        ;;
    --install|install)
        install_app
        ;;
    --debug|debug)
        lldb -- "$APP_BINARY"
        ;;
    --logs|logs)
        open_app
        /usr/bin/log stream --info --style compact --predicate "process == \"$PROCESS_NAME\""
        ;;
    --telemetry|telemetry)
        open_app
        /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
        ;;
    --verify|verify)
        open_app
        sleep 1
        pgrep -x "$PROCESS_NAME" >/dev/null
        ;;
    *)
        usage
        exit 2
        ;;
esac
