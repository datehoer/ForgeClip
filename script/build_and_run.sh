#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
if [[ "$MODE" == "--debug" || "$MODE" == "debug" ]]; then
    export CONFIGURATION=debug
fi
APP_NAME="ForgeClip"
PROCESS_NAME="ForgeClipApp"
BUNDLE_ID="dev.forgeclip.ForgeClip"
if [[ -z "${INSTALL_DIR:-}" ]]; then
    if [[ -d "/Applications/$APP_NAME.app" || ( -w /Applications && ! -d "$HOME/Applications/$APP_NAME.app" ) ]]; then
        INSTALL_DIR="/Applications"
    else
        INSTALL_DIR="$HOME/Applications"
    fi
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="${OUTPUT_DIR:-$ROOT_DIR/.build/app}/$APP_NAME.app"
APP_BINARY="$APP_BUNDLE/Contents/MacOS/$PROCESS_NAME"
INSTALLED_APP="$INSTALL_DIR/$APP_NAME.app"

cd "$ROOT_DIR"

stop_running_app() {
    pkill -x "$PROCESS_NAME" >/dev/null 2>&1 || true
}

build_bundle() {
    FORGECLIP_QUEUE_UPDATE=0 scripts/build-app-bundle.sh
}

open_app() {
    /usr/bin/open -n "$APP_BUNDLE"
}

install_app() {
    mkdir -p "$INSTALL_DIR"
    local stage previous candidate
    stage="$(mktemp -d "$INSTALL_DIR/.forgeclip-install.XXXXXXXX")"
    previous="$stage/previous.app"
    candidate="$stage/$APP_NAME.app"
    ditto "$APP_BUNDLE" "$candidate"
    /usr/bin/codesign --verify --deep --strict "$candidate"
    if [[ -e "$INSTALLED_APP" ]]; then
        if [[ "$(/usr/bin/plutil -extract CFBundleIdentifier raw "$INSTALLED_APP/Contents/Info.plist")" != "$BUNDLE_ID" ]]; then
            echo "Unexpected app at $INSTALLED_APP" >&2
            rm -r -- "$stage"
            return 1
        fi
        if ! /usr/bin/codesign -dv "$INSTALLED_APP" 2>&1 | grep -q 'Signature=adhoc'; then
            local requirement
            requirement="$(/usr/bin/codesign -d -r- "$INSTALLED_APP" 2>&1 | sed -n 's/^designated => //p')"
            if [[ -z "$requirement" ]] || ! /usr/bin/codesign --verify -R "=$requirement" "$candidate"; then
                echo "Refusing to replace an app signed by another identity." >&2
                rm -r -- "$stage"
                return 1
            fi
        fi
        mv "$INSTALLED_APP" "$previous"
    fi
    if ! mv "$candidate" "$INSTALLED_APP"; then
        if [[ -d "$previous" ]]; then mv "$previous" "$INSTALLED_APP"; fi
        return 1
    fi
    rm -r -- "$stage"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$INSTALLED_APP"
    echo "Installed $INSTALLED_APP"
}

usage() {
    echo "usage: $0 [run|--install|install|--debug|debug|--logs|logs|--telemetry|telemetry|--verify|verify]" >&2
}

build_bundle
if [[ "$MODE" != "install" && "$MODE" != "--install" ]]; then
    stop_running_app
fi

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
