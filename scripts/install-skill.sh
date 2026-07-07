#!/usr/bin/env bash
# Copy a scanned skill directory into a Grok skills location.
set -euo pipefail

SOURCE_DIR="${1:?Usage: install-skill.sh <source-skill-dir> <dest-root> <skill-name>}"
DEST_ROOT="${2:?missing dest-root}"
SKILL_NAME="${3:?missing skill-name}"

DEST="$DEST_ROOT/$SKILL_NAME"

if [[ ! -f "$SOURCE_DIR/SKILL.md" ]]; then
  echo "ERROR: No SKILL.md in $SOURCE_DIR" >&2
  exit 2
fi

if [[ -e "$DEST" ]]; then
  echo "EXISTS:$DEST"
  exit 3
fi

mkdir -p "$DEST_ROOT"
cp -a "$SOURCE_DIR/." "$DEST/"
echo "INSTALLED:$DEST"