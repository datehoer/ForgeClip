#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/.." && pwd)"

configuration="${CONFIGURATION:-release}"
product_name="${PRODUCT_NAME:-ForgeClipApp}"
app_name="${APP_NAME:-ForgeClip}"
bundle_identifier="${BUNDLE_IDENTIFIER:-dev.forgeclip.ForgeClip}"
icon_name="${ICON_NAME:-ForgeClip}"
version="${VERSION:-$(<"$repo_root/Packaging/VERSION")}"
# A release generated from main can be ahead of the manual version floor.
if [[ -z "${VERSION:-}" && -e "$repo_root/.git" ]]; then
    tag="$(git -C "$repo_root" tag --merged HEAD --list 'v*' --sort=-version:refname |
        /usr/bin/awk '/^v[0-9]+\.[0-9]+\.[0-9]+$/ && !seen++ { print substr($0, 2) }')"
    if [[ -n "$tag" ]]; then
        version="$(printf '%s\n' "$version" "$tag" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
    fi
fi
build_version="${BUILD_VERSION:-8}"
output_dir="${OUTPUT_DIR:-$repo_root/.build/app}"
template_plist="$repo_root/Packaging/ForgeClipAppInfo.plist"
icon_generator="$repo_root/scripts/generate-app-icon.swift"
skip_build="${SKIP_BUILD:-0}"
bin_path="${BIN_PATH:-}"
clang_module_cache="${CLANG_MODULE_CACHE_PATH:-$repo_root/.build/clang-module-cache}"

# A Rosetta shell otherwise makes SwiftPM silently produce an x86_64 app on Apple Silicon.
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app/Contents/Developer ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
swift_command=(/usr/bin/swift)
if [[ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null || true)" == "1" ]]; then
    swift_command=(/usr/bin/arch -arm64 /usr/bin/swift)
fi

if [[ -z "$output_dir" || "$output_dir" == "/" ]]; then
    echo "Refusing to use unsafe OUTPUT_DIR: $output_dir" >&2
    exit 2
fi

if [[ ! -f "$template_plist" ]]; then
    echo "Missing plist template: $template_plist" >&2
    exit 2
fi

if [[ ! -f "$icon_generator" ]]; then
    echo "Missing icon generator: $icon_generator" >&2
    exit 2
fi

cd "$repo_root"
if [[ "$skip_build" == "1" ]]; then
    if [[ -z "$bin_path" ]]; then
        echo "BIN_PATH is required when SKIP_BUILD=1" >&2
        exit 2
    fi
else
    mkdir -p "$clang_module_cache"
    export CLANG_MODULE_CACHE_PATH="$clang_module_cache"
    bin_path="$("${swift_command[@]}" build --configuration "$configuration" --show-bin-path)"
    # SwiftPM's command-line accessor looks in the bundle root, which is outside
    # Contents/Resources and must stay empty for a signed app. Supply package-only
    # accessors via the compiler's virtual file system. Leave dependencies untouched.
    overlay="$repo_root/.build/forgeclip-resources-$configuration.json"
    /usr/bin/python3 "$script_dir/bundle-resources.py" "$bin_path" "$overlay"
    "${swift_command[@]}" build --configuration "$configuration" --product "$product_name" \
        -Xswiftc -vfsoverlay -Xswiftc "$overlay"
fi
executable_path="$bin_path/$product_name"

if [[ ! -x "$executable_path" ]]; then
    echo "Built executable not found: $executable_path" >&2
    exit 2
fi

[[ "$app_name" != */* && -n "$app_name" ]] || exit 2
mkdir -p "$output_dir"
destination="$output_dir/$app_name.app"
stage="$(mktemp -d "$output_dir/.forgeclip-build.XXXXXXXX")"
trap 'if [[ ! -e "$stage/previous.app" ]]; then rm -r -- "$stage"; fi' EXIT
app_path="$stage/$app_name.app"
contents_dir="$app_path/Contents"
macos_dir="$contents_dir/MacOS"
resources_dir="$contents_dir/Resources"

mkdir -p "$macos_dir" "$resources_dir"

cp "$executable_path" "$macos_dir/$product_name"
cp "$template_plist" "$contents_dir/Info.plist"

find "$bin_path" -maxdepth 1 -type d -name "*.bundle" -exec cp -R {} "$resources_dir/" \;
"${swift_command[@]}" "$icon_generator" "$resources_dir/$icon_name.icns"

plist="$contents_dir/Info.plist"
plist_buddy="/usr/libexec/PlistBuddy"
"$plist_buddy" -c "Set :CFBundleExecutable $product_name" "$plist"
"$plist_buddy" -c "Set :CFBundleIconFile $icon_name" "$plist"
"$plist_buddy" -c "Set :CFBundleIdentifier $bundle_identifier" "$plist"
"$plist_buddy" -c "Set :CFBundleName $app_name" "$plist"
"$plist_buddy" -c "Set :CFBundleDisplayName $app_name" "$plist"
"$plist_buddy" -c "Set :CFBundleShortVersionString $version" "$plist"
"$plist_buddy" -c "Set :CFBundleVersion $build_version" "$plist"

printf "APPL????" > "$contents_dir/PkgInfo"
plutil -lint "$plist" >/dev/null

# The packaging test uses a shell fixture instead of a Mach-O executable.
if [[ "$skip_build" != 1 || "${FORGECLIP_PACKAGING_FIXTURE:-0}" != 1 ]]; then
    "$script_dir/sign-local-app.sh" "$app_path"
fi
if [[ -e "$destination" ]]; then
    mv "$destination" "$stage/previous.app"
fi
if ! mv "$app_path" "$destination"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$destination"; fi
    exit 1
fi
if [[ -d "$stage/previous.app" ]]; then rm -r -- "$stage/previous.app"; fi
echo "Built $destination"

# Enabled per checkout. Only ordinary signed Release builds are offered to this Mac.
if [[ -f "$repo_root/.local/automatic-updates" && "$skip_build" == 0 && "$configuration" == release &&
      "$bundle_identifier" == dev.forgeclip.ForgeClip && "$app_name" == ForgeClip &&
      "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "${FORGECLIP_QUEUE_UPDATE:-auto}" != 0 &&
      ( -z "${OUTPUT_DIR:-}" || "${FORGECLIP_QUEUE_UPDATE:-auto}" == 1 ) ]]; then
    inbox="$HOME/Library/Application Support/ForgeClip/Updates"
    arch_name="$(/usr/bin/lipo -archs "$destination/Contents/MacOS/$product_name")"
    mkdir -p "$inbox"
    archive="$(mktemp "$inbox/.incoming.XXXXXXXX")"
    if /usr/bin/ditto -c -k --keepParent "$destination" "$archive"; then
        mv -f "$archive" "$inbox/ForgeClip-$version-$arch_name.zip"
        echo "Queued $version for automatic update."
    else
        rm -- "$archive"
        exit 1
    fi
fi
