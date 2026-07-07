# install-skill-safe

Safely install external [Grok](https://github.com/xai-org/grok) agent skills from GitHub using [NVIDIA SkillSpector](https://github.com/NVIDIA/SkillSpector) as a security gate.

Scans for vulnerabilities, prompt injection, data exfiltration, and other malicious patterns **before** copying skills to disk.

## What it does

1. Clones a GitHub repo (or scans a local path / zip)
2. Discovers all `SKILL.md` files
3. Runs SkillSpector static analysis on each skill
4. Applies a security gate:
   - **SAFE** (score 0–20) → installs automatically
   - **CAUTION** (21–50) → shows findings, asks for confirmation
   - **DO NOT INSTALL** (51+) → blocks installation
5. Copies approved skills to `~/.grok/skills/` or `<project>/.grok/skills/`

## Requirements

- [Grok Build](https://github.com/xai-org/grok) (or any agent that supports skills)
- `git`, `jq`, `python3`, `uv`
- [SkillSpector](https://github.com/NVIDIA/SkillSpector) (Python 3.12+)

```bash
uv tool install --python 3.12 'skillspector[mcp] @ git+https://github.com/NVIDIA/skillspector.git'
```

## Installation

Copy this repo into your Grok skills directory:

```bash
git clone https://github.com/FrancoEscob/install-skill-safe.git ~/.grok/skills/install-skill-safe
chmod +x ~/.grok/skills/install-skill-safe/scripts/*.sh
```

The skill appears in Grok's slash menu within a few seconds.

## Usage

```
/install-skill-safe https://github.com/user/repo/tree/main/my-skill
```

Or in natural language:

> "Install the skill from https://github.com/user/repo"

### Options (in your prompt)

| Option | Values | Default |
|--------|--------|---------|
| Scope | `user` (global) or `project` (repo-local) | `user` |
| LLM scan | ask for deeper analysis | static only |

Examples:

```
/install-skill-safe https://github.com/user/skills/deploy-k8s user
/install-skill-safe https://github.com/user/skills/deploy-k8s project
```

## Security policy

| Verdict | Score | Action |
|---------|-------|--------|
| SAFE | 0–20 | Install |
| CAUTION | 21–50 | Warn + require explicit confirmation |
| DO NOT INSTALL | 51+ | Block |

SkillSpector never executes the scanned skill — analysis is static (regex, AST, YARA) plus optional LLM evaluation.

## Structure

```
install-skill-safe/
├── SKILL.md                  # Agent instructions
├── scripts/
│   ├── gate-scan.sh          # SkillSpector wrapper → JSON verdict
│   ├── discover-skills.sh    # Find SKILL.md in cloned repos
│   └── install-skill.sh      # Copy skill to destination
└── README.md
```

## Optional: SkillSpector MCP

Register SkillSpector as an MCP server in `~/.grok/config.toml`:

```toml
[mcp_servers.skillspector]
command = "skillspector"
args = ["mcp"]
enabled = true
```

## License

Apache-2.0 (same as SkillSpector)

## Credits

- Security scanning by [NVIDIA SkillSpector](https://github.com/NVIDIA/SkillSpector)
- Built for [Grok Build](https://github.com/xai-org/grok) skills system