#!/usr/bin/env bash
# Usage: bash fetch_spine_runtime.sh <project root>
# Installs the Spine libGDX runtime SOURCE from the 2.x era (2.1.x) into the project.
# Spine 2.x bones use m00/m01/m10/m11; Spine 3.0+ renamed them a/b/c/d. We use that to find
# the newest 2.x snapshot of the runtime, because branch/tag names for old versions are unreliable.
set -euo pipefail
ROOT="$(cd "${1:-.}" && pwd)"
DEST="$ROOT/app/src/main/java/com/esotericsoftware"
REPO="${SPINE_REPO:-https://github.com/EsotericSoftware/spine-runtimes.git}"
TMP="$(mktemp -d)"

echo "Cloning $REPO ..."
git clone --quiet "$REPO" "$TMP/sr"
cd "$TMP/sr"

BONE=':(glob)**/spine-libgdx/**/spine/Bone.java'
is2x() { git grep -q "m00" "$1" -- "$BONE" 2>/dev/null; }

pick=""
for ref in 2.1.27 2.1 origin/2.1 spine-libgdx-2.1.27; do
  c="$(git rev-parse -q --verify "$ref^{commit}" 2>/dev/null || true)"
  if [ -n "$c" ] && is2x "$c"; then pick="$c"; echo "Using ref $ref"; break; fi
done
if [ -z "$pick" ]; then
  echo "No 2.1 tag/branch; searching history for the newest 2.x snapshot..."
  for c in $(git log --all --format=%H -- "$BONE"); do
    if is2x "$c"; then pick="$c"; break; fi
  done
fi
if [ -z "$pick" ]; then echo "ERROR: could not find a 2.x runtime in the history"; exit 1; fi

git checkout -q "$pick"
INFO="$(git log -1 --format='%H %ad %s' --date=short "$pick")"
echo "Revision: $INFO"

BONEF="$(find . -path './.git' -prune -o -path '*spine-libgdx*' -name Bone.java -print | head -n 1)"
[ -z "$BONEF" ] && { echo "ERROR: Bone.java not found at that revision"; exit 1; }
SRC="$(dirname "$BONEF")"
echo "Runtime sources: $SRC ($(find "$SRC" -name '*.java' | wc -l) files)"

rm -rf "$DEST/spine"
mkdir -p "$DEST"
cp -r "$SRC" "$DEST/spine"
echo "$INFO" > "$ROOT/spine_revision.txt"
rm -rf "$TMP"
echo "Installed."
