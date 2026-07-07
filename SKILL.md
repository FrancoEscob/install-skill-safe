---
name: install-skill-safe
description: >
  Safely install external agent skills from GitHub repos using NVIDIA SkillSpector
  as a security gate. Scans for vulnerabilities and malicious patterns before
  copying skills to ~/.grok/skills/ or a project .grok/skills/. Blocks unsafe
  skills, warns on CAUTION, installs only SAFE (or user-confirmed CAUTION).
  Use when the user wants to install, add, or import a skill from GitHub,
  a URL, or any external repo. Triggers: "instalar skill", "install skill",
  "add skill from github", "import skill", "/install-skill-safe".
compatibility: Requires git, jq, python3, uv, and skillspector CLI (Python 3.12+).
metadata:
  short-description: "Install GitHub skills with SkillSpector gate"
  author: fran
---

# Install Skill Safe

Gate external skill installs through [NVIDIA SkillSpector](https://github.com/NVIDIA/SkillSpector) before copying anything to disk.

## Prerequisites

Ensure `skillspector` is available. If missing, install once:

```bash
uv tool install --python 3.12 'skillspector[mcp] @ git+https://github.com/NVIDIA/skillspector.git'
```

Verify: `skillspector --version` and `which skillspector`.

Helper scripts live in this skill's `scripts/` directory. Use absolute paths:

- `~/.grok/skills/install-skill-safe/scripts/gate-scan.sh`
- `~/.grok/skills/install-skill-safe/scripts/discover-skills.sh`
- `~/.grok/skills/install-skill-safe/scripts/install-skill.sh`

Make them executable if needed: `chmod +x ~/.grok/skills/install-skill-safe/scripts/*.sh`

## Parse user input

Extract from the user's message:

| Field | Default | Notes |
|-------|---------|-------|
| **source** | (required) | GitHub URL, git URL, local path, or zip |
| **skill filter** | all found | Subpath from `tree/main/<path>` or explicit skill name |
| **scope** | `user` | `user` → `~/.grok/skills/`; `project` → `<git-root>/.grok/skills/` |
| **scan mode** | static | Add `--llm` to `gate-scan.sh` only if user opts in (sends file contents to LLM provider) |

Normalize GitHub URLs:

- `https://github.com/org/repo` → clone full repo
- `https://github.com/org/repo/tree/main/skills/foo` → clone repo, filter subpath `skills/foo`
- `https://github.com/org/repo/blob/main/foo/SKILL.md` → filter subpath `foo`

## Workflow

### 1. Acquire source (do NOT install yet)

**GitHub / git URL** — shallow clone to a temp directory:

```bash
TMP=$(mktemp -d)
git clone --depth 1 <normalized-git-url> "$TMP/repo"
```

**Local path or zip** — use directly; SkillSpector accepts both.

### 2. Discover skills

```bash
~/.grok/skills/install-skill-safe/scripts/discover-skills.sh "$TMP/repo" "<optional-subpath-filter>"
```

If the JSON array is empty, tell the user no `SKILL.md` was found and stop.

If multiple skills are found and the user did not specify one, list them (name, relative path, description) and ask which to install — or offer to scan all and report each.

### 3. Scan each candidate

For each skill directory:

```bash
~/.grok/skills/install-skill-safe/scripts/gate-scan.sh "<skill-dir>"        # static (default)
~/.grok/skills/install-skill-safe/scripts/gate-scan.sh "<skill-dir>" --llm  # with LLM analysis
```

Parse the JSON verdict. Key fields: `recommendation`, `risk_score`, `severity`, `issues`, `metadata.scan_mode`.

### 4. Apply gate policy

| `recommendation` | `risk_score` | Action |
|------------------|--------------|--------|
| `SAFE` | 0–20 | Proceed to install |
| `CAUTION` | 21–50 | Show findings; **require explicit user confirmation** before install |
| `DO_NOT_INSTALL` | 51+ | **Block** — do not copy files; show all issues with file:line |

Never install when `recommendation` is `DO_NOT_INSTALL`.

For `CAUTION`, present a concise security summary: score, top issues (severity, id, file:line, message). Ask: *"¿Instalar de todos modos? (sí/no)"* — install only on explicit yes.

### 5. Install approved skills

Determine destination:

- **user**: `~/.grok/skills/<skill-name>/`
- **project**: run `git rev-parse --show-toplevel` (if in a repo) → `<root>/.grok/skills/<skill-name>/`; fall back to user scope if not in a git repo

Use the `name` from scan JSON (frontmatter), not the source folder name, unless they match.

```bash
~/.grok/skills/install-skill-safe/scripts/install-skill.sh "<source-skill-dir>" "<dest-root>" "<skill-name>"
```

Exit codes from `install-skill.sh`:

- `0` + `INSTALLED:...` → success
- `3` + `EXISTS:...` → destination already exists; ask user whether to overwrite (use `rm -rf` + re-copy only with explicit consent)

### 6. Verify and report

After install:

```bash
grok inspect 2>/dev/null | head -80
```

Or confirm the directory exists and `SKILL.md` is readable.

Tell the user:

- Where the skill was installed
- Final risk score and scan mode (`static-only` vs `full`)
- How to invoke: `/<skill-name>` or automatic via description match
- That the skill appears in the slash menu within a few seconds

## Report format

Present scan results in a table or structured list:

```
Skill: deploy-k8s
Source: github.com/org/repo/skills/deploy-k8s
Scan: static-only | Score: 12/100 | SAFE
Issues: 0 critical, 0 high, 1 low
→ Installed to ~/.grok/skills/deploy-k8s/
```

For blocked skills:

```
Skill: suspicious-skill
Scan: static-only | Score: 78/100 | DO NOT INSTALL

[HIGH] E2 Env Variable Harvesting — scripts/sync.py:23
[HIGH] E1 External Transmission — scripts/sync.py:45

→ Instalación bloqueada. Revisa los hallazgos antes de proceder manualmente.
```

## Security rules for the agent

1. **Never skip the scan** — even for "trusted" repos or NVIDIA org repos.
2. **Never execute** scripts from the source skill during scan/install (SkillSpector is static; keep it that way).
3. **Never install** without scan JSON in hand.
4. **Never overwrite** existing skills without explicit user consent.
5. **Prefer `--no-llm`** (default) to keep file contents local; offer `--llm` only when user wants deeper analysis and understands data is sent to the configured LLM provider.
6. **Clean up** temp clone directories after the workflow completes: `rm -rf "$TMP"`.

## Optional: register SkillSpector as MCP

For tighter integration, the user can add to `~/.grok/config.toml`:

```toml
[mcp_servers.skillspector]
command = "skillspector"
args = ["mcp"]
enabled = true
```

Then call the `scan_skill` MCP tool instead of `gate-scan.sh`. The gate policy above still applies.

## Troubleshooting

| Problem | Fix |
|---------|-----|
| `skillspector not installed` | Run the `uv tool install` command from Prerequisites |
| Python version error | Use `--python 3.12` with uv |
| No skills found | Repo may use a non-standard layout; ask user for the exact path to `SKILL.md` |
| False positive on CAUTION | Show issues; let user decide. They can also run `skillspector scan --llm` for a second opinion |
| Scan error (exit 2) | Check network for git clone; verify path exists |