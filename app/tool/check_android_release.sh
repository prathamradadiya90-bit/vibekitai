#!/usr/bin/env bash
# Check the shipped DEX, since Flutter tests run after AndroidX startup.
set -euo pipefail
export LC_ALL=C

artifact=${1:?"Pass a release .aab or .apk"}
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-"$HOME/Library/Android/sdk"}}
if [[ -n "${DEXDUMP:-}" ]]; then
  dexdump=$DEXDUMP
elif [[ -d "$sdk/build-tools" ]]; then
  dexdump=$(find "$sdk/build-tools" -type f \( -name dexdump -o -name dexdump.exe \) 2>/dev/null | sort | tail -1 || true)
else
  dexdump=""
fi
if [[ -z "$dexdump" || ! -x "$dexdump" ]]; then
  echo "Set DEXDUMP to the Android SDK build-tools dexdump executable." >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -f "$work/classes.dex" && rmdir "$work"' EXIT
entries=$(unzip -Z1 "$artifact")
while IFS= read -r entry; do
  [[ $entry =~ ^(base/dex/)?classes[0-9]*\.dex$ ]] || continue
  unzip -p "$artifact" "$entry" > "$work/classes.dex"
  if "$dexdump" "$work/classes.dex" | awk '
    /Class descriptor/ { db = index($0, "Landroidx/work/impl/WorkDatabase_Impl;") }
    db && $1 == "name" { ctor = index($0, "<init>") }
    db && ctor && $1 == "type" { noargs = index($0, "()V") }
    db && ctor && noargs && $1 == "access" && /PUBLIC/ { found = 1 }
    END { exit !found }
  '; then
    echo "Verified public WorkDatabase_Impl() in $entry"
    exit 0
  fi
done <<< "$entries"

echo "Missing WorkDatabase_Impl(). WorkManager could crash before Flutter starts." >&2
exit 1
