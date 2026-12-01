#!/usr/bin/env bash
set -euo pipefail

resources="$1"
minimum_os="$2"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
icon_info="$(mktemp "${TMPDIR:-/tmp}/fizzdeck-icon.XXXXXX")"
trap 'rm -f "$icon_info"' EXIT

cp "$root/Resources/FizzDeck_logo_light.svg" "$root/Resources/FizzDeck_logo_dark.svg" "$resources/"
cp "$root/Resources/DiscoveryScanLogo.usdz" "$resources/"
cp -R "$root/Resources/Icons" "$resources/Icons"
xcrun actool --compile "$resources" --platform macosx --target-device mac \
  --minimum-deployment-target "$minimum_os" --app-icon FizzDeck \
  --output-partial-info-plist "$icon_info" "$root/Resources/FizzDeck.icon"
[[ -s "$resources/Assets.car" && -s "$resources/FizzDeck.icns" ]]
