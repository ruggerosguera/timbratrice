#!/usr/bin/env bash
set -euo pipefail

app="$1"
plist="$app/Info.plist"
executable="$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$plist")"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$plist")" = 'it.rsautomation.timbratrice.ios'
test "$(/usr/libexec/PlistBuddy -c 'Print ITSAppUsesNonExemptEncryption' "$plist")" = 'false'

if /usr/libexec/PlistBuddy -c 'Print GADApplicationIdentifier' "$plist" >/dev/null 2>&1; then
  echo 'The App Store build includes an ad configuration.' >&2
  exit 1
fi

if [[ -d "$app/Frameworks" ]]; then
  bundled_frameworks="$(find "$app/Frameworks" -mindepth 1 -maxdepth 1 -print)"
  if grep -Ev '/libswift[^/]+\.dylib$' <<< "$bundled_frameworks" | grep -q '[^[:space:]]'; then
    echo 'The App Store app includes an unexpected embedded dependency.' >&2
    exit 1
  fi
fi

linked_libraries="$(otool -L "$app/$executable" | tail -n +2)"
if grep -Ev '^[[:space:]]+(/System/Library/|/usr/lib/|@rpath/libswift)' <<< "$linked_libraries" | grep -q '[^[:space:]]'; then
  echo 'The App Store app links an unexpected non-system library.' >&2
  exit 1
fi

symbols="$(nm "$app/$executable")"
if grep -Ei 'BoringSSL|GoogleMobileAds|UserMessagingPlatform|_GADApplicationIdentifier|_SSL_CTX_new|_EVP_Encrypt' <<< "$symbols" >/dev/null; then
  echo 'The App Store app contains unexpected advertising or crypto symbols.' >&2
  exit 1
fi

echo 'App Store bundle and encryption declaration verified.'
