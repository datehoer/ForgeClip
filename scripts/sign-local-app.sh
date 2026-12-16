#!/usr/bin/env bash
# Stable development signing for local ForgeClip builds. Never fall back to ad hoc.
set -euo pipefail
app="${1:?Missing staged app}"
root="$(cd "$(dirname "$0")/.." && pwd)"
bundle_id="$(/usr/bin/plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")"
[[ "$bundle_id" =~ ^[A-Za-z0-9.-]+$ ]] || exit 2
policy="$root/.local/signing/$bundle_id.requirement"
identity="${FORGECLIP_SIGNING_IDENTITY:-}"
if [[ -z "$identity" ]]; then
    identities="$(/usr/bin/security find-identity -v -p codesigning |
        /usr/bin/awk '/"Apple Development: / {print $2}')"
    if [[ -z "$identities" || "$identities" == *$'\n'* ]]; then
        echo 'Select one valid Apple Development identity with FORGECLIP_SIGNING_IDENTITY. No ad hoc fallback.' >&2
        exit 2
    fi
    identity="$identities"
fi
if [[ "$identity" == "-" ]]; then
    echo "Refusing ad hoc signing for an update." >&2
    exit 2
fi

/usr/bin/codesign --force --sign "$identity" --timestamp=none "$app"
/usr/bin/codesign --verify --deep --strict "$app"
requirement="$(/usr/bin/codesign -d -r- "$app" 2>&1 | /usr/bin/sed -n 's/^designated => //p')"
if [[ -z "$requirement" || "$requirement" == *cdhash* ]]; then
    echo "No reusable designated requirement found." >&2
    exit 2
fi
/usr/bin/codesign --verify -R "=anchor apple generic and identifier \"$bundle_id\"" "$app"
# Code hashes change on each build. Pin Apple's designated requirement locally instead.
if [[ -f "$policy" ]]; then
    if [[ "$(<"$policy")" != "$requirement" ]]; then
        echo "Signing identity differs from $policy. Keeping the previous app." >&2
        exit 2
    fi
else
    mkdir -p "$(dirname "$policy")"
    (umask 077; set -C; printf '%s\n' "$requirement" > "$policy")
fi
/usr/bin/codesign --verify -R "=$(<"$policy")" "$app"
echo "Verified stable signing for $bundle_id."
