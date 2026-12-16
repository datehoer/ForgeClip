#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/.." && pwd)"

configuration="${CONFIGURATION:-release}"
product_name="${PRODUCT_NAME:-ForgeClipApp}"
app_name="${APP_NAME:-ForgeClip}"
bundle_identifier="${BUNDLE_IDENTIFIER:-dev.forgeclip.ForgeClip}"
icon_name="${ICON_NAME:-ForgeClip}"
version="${VERSION:-0.1}"
build_version="${BUILD_VERSION:-1}"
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

app_path="$output_dir/$app_name.app"
contents_dir="$app_path/Contents"
macos_dir="$contents_dir/MacOS"
resources_dir="$contents_dir/Resources"

rm -rf "$app_path"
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

echo "Built $app_path"
