#!/usr/bin/env bash
# Run SkillSpector on a skill path and emit a compact JSON verdict.
# Exit codes: 0=SAFE/CAUTION, 1=DO_NOT_INSTALL, 2=error
set -euo pipefail

TARGET="${1:?Usage: gate-scan.sh <skill-path-or-url> [--llm]}"
USE_LLM=false
if [[ "${2:-}" == "--llm" ]]; then
  USE_LLM=true
fi

if ! command -v skillspector >/dev/null 2>&1; then
  echo '{"error":"skillspector not installed","hint":"uv tool install --python 3.12 '\''skillspector[mcp] @ git+https://github.com/NVIDIA/skillspector.git'\''"}' >&2
  exit 2
fi

SCAN_ARGS=(scan "$TARGET" --format json)
if [[ "$USE_LLM" == false ]]; then
  SCAN_ARGS+=(--no-llm)
fi

REPORT=$(mktemp)
trap 'rm -f "$REPORT"' EXIT

set +e
skillspector "${SCAN_ARGS[@]}" -o "$REPORT" >/dev/null 2>&1
SCAN_EXIT=$?
set -e

if [[ ! -s "$REPORT" ]]; then
  echo '{"error":"skillspector produced no output"}' >&2
  exit 2
fi

jq -c '{
  skill: .skill.name,
  source: .skill.source,
  scanned_at: .skill.scanned_at,
  risk_score: .risk_assessment.score,
  severity: .risk_assessment.severity,
  recommendation: .risk_assessment.recommendation,
  safe_to_install: (.risk_assessment.recommendation == "SAFE"),
  issue_count: (.issues | length),
  issues: [.issues[] | {
    id, category, severity, confidence,
    file: .location.file,
    line: .location.start_line,
    message: (.message // .explanation // "")
  }],
  metadata: {
    has_executable_scripts: .metadata.has_executable_scripts,
    llm_requested: .metadata.llm_requested,
    llm_available: .metadata.llm_available,
    scan_mode: (if .metadata.llm_available then "full" else "static-only" end)
  }
}' "$REPORT"

# SkillSpector exit 1 means DO_NOT_INSTALL (score > 50)
if [[ $SCAN_EXIT -eq 1 ]]; then
  exit 1
fi
exit 0