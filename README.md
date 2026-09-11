# Orion Skills

Focused skills for Orion crates, currently centered on:

- `orion-error`
- `orion-variate`

The repo is organized as a top-level router skill plus nested crate-specific skills under `skills/`.

## Compatibility

First-class target:

- OpenAI Codex
- Claude Code
- Zed

Tested discovery layouts:

- Project-local: `.codex/skills/`
- Global: `~/.codex/skills/`
- Project-local: `.claude/skills/`
- Global: `~/.claude/skills/`
- Project-local: `.agents/skills/`
- Global: `~/.agents/skills/`

Portable with adaptation:

- Any coding agent that can read Markdown skill bundles from a project-level or user-level instructions directory

Current scope:

- This repo ships `SKILL.md`-based skills and `agents/openai.yaml` metadata.
- It now ships a simple `install.sh` for whole-collection installs.
- It does not currently ship a richer installer/runtime bootstrap like `wp-skills`.
- The recommended installation path today is `install.sh` for the whole collection, or Codex skill-installer for individual nested skills.

## Available Skills

- `orion-skills`
  - top-level router for Orion crate tasks
- `orion-error-engineering`
  - recommended `orion-error` usage, conversions, source governance, logging, and review guidance
- `orion-variate-engineering`
  - recommended `orion-variate` usage, environment evaluation, and migration guidance

## Installation

`wp-skills` distinguishes between project-local and global installs. `orion-skills` follows the same install model.

### Option 1: project-local install

Install into a single repository so everyone on that codebase gets the same skill behavior:

```bash
git clone https://github.com/galaxio-labs/orion-skills.git
cd orion-skills
./install.sh --project /path/to/your-project
```

By default this installs into all three:

- `/path/to/your-project/.codex/skills/orion-skills`
- `/path/to/your-project/.claude/skills/orion-skills`
- `/path/to/your-project/.agents/skills/orion-skills`

If you only want one agent:

```bash
./install.sh --project /path/to/your-project --agent codex
./install.sh --project /path/to/your-project --agent claude
./install.sh --project /path/to/your-project --agent zed
```

### Option 2: global install

Install once for your local Codex environment:

```bash
git clone https://github.com/galaxio-labs/orion-skills.git
cd orion-skills
./install.sh --global
```

By default this installs into all three:

- `~/.codex/skills/orion-skills`
- `~/.claude/skills/orion-skills`
- `~/.agents/skills/orion-skills`

By default `install.sh` copies the current checkout into the target skills directory:

```bash
./install.sh --global
./install.sh --project /path/to/your-project
```

Use symlink mode only when you want the installed skills to track this checkout directly:

```bash
./install.sh --global --symlink
./install.sh --project /path/to/your-project --symlink
```

### Option 3: install individual nested skills

If you only want the crate-specific skills instead of the whole collection, use the built-in Codex GitHub installer:

```bash
python3 ~/.codex/skills/.system/skill-installer/scripts/install-skill-from-github.py \
  --repo galaxio-labs/orion-skills \
  --path skills/orion-error-engineering skills/orion-variate-engineering
```

This installs the nested skills into `~/.codex/skills/` as standalone skills.

For a whole-collection install, prefer `install.sh` because it keeps Codex and Claude layout in sync.

After installing new skills, restart the relevant agent session so it reloads skill discovery.

## Updating

Treat skills as versioned assets and review diffs before wide rollout.

Update a project-local install:

```bash
git -C /path/to/your-project/.codex/skills/orion-skills pull --ff-only
```

Update a global install:

```bash
git -C ~/.codex/skills/orion-skills pull --ff-only
```

If you installed nested skills individually with the GitHub installer, reinstall them after reviewing upstream changes.

For copied installs, rerun `install.sh --force` after reviewing changes. If you used symlink mode, updating the checkout updates the installed skill automatically.

## Layout

```text
orion-skills/
├── SKILL.md
├── agents/openai.yaml
└── skills/
    ├── orion-error-engineering/
    │   ├── SKILL.md
    │   ├── agents/openai.yaml
    │   └── references/
    └── orion-variate-engineering/
        └── SKILL.md
```

## Notes

- Prefer installing the whole collection when you want routing from `orion-skills` to nested skills.
- Prefer installing individual nested skills when you want a smaller global footprint.
- `install.sh` defaults to installing for Codex, Claude, and Zed; use `--agent` to narrow that.
- When crate docs conflict with the skill text, `src/` and tests in the target crate remain the source of truth.
