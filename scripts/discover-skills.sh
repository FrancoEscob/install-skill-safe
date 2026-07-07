#!/usr/bin/env bash
# Discover skill directories (parent of SKILL.md) under a cloned repo root.
# Optional second arg: subdirectory filter (e.g. deploy-k8s from a tree/ URL).
set -euo pipefail

ROOT="${1:?Usage: discover-skills.sh <repo-root> [subpath-filter]}"
FILTER="${2:-}"

search_root="$ROOT"
if [[ -n "$FILTER" ]]; then
  candidate="$ROOT/$FILTER"
  if [[ -d "$candidate" ]]; then
    search_root="$candidate"
  fi
fi

mapfile -t SKILL_FILES < <(find "$search_root" -name 'SKILL.md' -not -path '*/.git/*' 2>/dev/null | sort)

if [[ ${#SKILL_FILES[@]} -eq 0 ]]; then
  echo "[]"
  exit 0
fi

# Emit JSON array of {path, name, description}
python3 - "$ROOT" "${SKILL_FILES[@]}" <<'PY'
import json, sys, re
from pathlib import Path

root = Path(sys.argv[1])
files = [Path(p) for p in sys.argv[2:]]
results = []

for skill_md in files:
    skill_dir = skill_md.parent
    rel = skill_dir.relative_to(root)
    text = skill_md.read_text(encoding="utf-8", errors="replace")

    name = skill_dir.name
    description = ""

    if text.startswith("---"):
        m = re.match(r"---\s*\n(.*?)\n---", text, re.DOTALL)
        if m:
            for line in m.group(1).splitlines():
                if line.startswith("name:"):
                    name = line.split(":", 1)[1].strip().strip('"').strip("'")
                elif line.startswith("description:"):
                    description = line.split(":", 1)[1].strip().strip('"').strip("'")
            if not description:
                desc_m = re.search(r"description:\s*>?\s*\n((?:\s+.+\n?)+)", m.group(1))
                if desc_m:
                    description = " ".join(
                        l.strip() for l in desc_m.group(1).splitlines()
                    )

    results.append({
        "path": str(skill_dir),
        "relative_path": str(rel),
        "name": name,
        "description": description[:200],
    })

print(json.dumps(results, ensure_ascii=False))
PY