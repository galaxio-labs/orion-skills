#!/usr/bin/env bash

set -euo pipefail

usage() {
  cat <<'EOF'
Install the orion-skills collection into agent skills directories.

Usage:
  ./install.sh [--global]
  ./install.sh --project /path/to/project
  ./install.sh --dest /path/to/skills-dir

Options:
  --global            Install into user-level agent skills dirs (default).
  --project DIR       Install into project-level agent skills dirs under DIR.
  --dest DIR          Install into an explicit skills directory.
  --agent NAME        Target agent: codex, claude, zed, or all.
                      Default: all
  --all               Shorthand for --agent all (codex, claude, and zed).
  --name NAME         Destination directory name under the skills dir.
                      Default: orion-skills
  --copy              Copy files into the destination (default).
  --symlink           Create a symlink to the current checkout.
  --force             Replace an existing destination.
  -h, --help          Show this help message.

Examples:
  ./install.sh --global
  ./install.sh --all
  ./install.sh --global --agent claude
  ./install.sh --global --agent zed
  ./install.sh --project /path/to/repo
  ./install.sh --project /path/to/repo --symlink
EOF
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$SCRIPT_DIR"

INSTALL_MODE="copy"
INSTALL_SCOPE="global"
PROJECT_DIR=""
DEST_SKILLS_DIR=""
DEST_NAME="orion-skills"
AGENT_MODE="all"
FORCE=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --global)
      INSTALL_SCOPE="global"
      PROJECT_DIR=""
      shift
      ;;
    --project)
      [[ $# -ge 2 ]] || { echo "error: --project requires a directory" >&2; exit 1; }
      INSTALL_SCOPE="project"
      PROJECT_DIR="$2"
      shift 2
      ;;
    --dest)
      [[ $# -ge 2 ]] || { echo "error: --dest requires a directory" >&2; exit 1; }
      INSTALL_SCOPE="dest"
      DEST_SKILLS_DIR="$2"
      shift 2
      ;;
    --agent)
      [[ $# -ge 2 ]] || { echo "error: --agent requires a value" >&2; exit 1; }
      AGENT_MODE="$2"
      shift 2
      ;;
    --all)
      AGENT_MODE="all"
      shift
      ;;
    --name)
      [[ $# -ge 2 ]] || { echo "error: --name requires a value" >&2; exit 1; }
      DEST_NAME="$2"
      shift 2
      ;;
    --copy)
      INSTALL_MODE="copy"
      shift
      ;;
    --symlink)
      INSTALL_MODE="symlink"
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown argument: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

declare -a DESTS=()

resolve_agent_dir() {
  local agent="$1"
  local scope="$2"

  case "$scope" in
    global)
      case "$agent" in
        codex) echo "${HOME}/.codex/skills" ;;
        claude) echo "${HOME}/.claude/skills" ;;
        zed) echo "${HOME}/.agents/skills" ;;
        *) return 1 ;;
      esac
      ;;
    project)
      case "$agent" in
        codex) echo "${PROJECT_DIR%/}/.codex/skills" ;;
        claude) echo "${PROJECT_DIR%/}/.claude/skills" ;;
        zed) echo "${PROJECT_DIR%/}/.agents/skills" ;;
        *) return 1 ;;
      esac
      ;;
    *)
      return 1
      ;;
  esac
}

case "$AGENT_MODE" in
  codex|claude|zed|all)
    ;;
  *)
    echo "error: --agent must be codex, claude, zed, or all" >&2
    exit 1
    ;;
esac

case "$INSTALL_SCOPE" in
  global|project)
    if [[ "$AGENT_MODE" == "codex" || "$AGENT_MODE" == "all" ]]; then
      DESTS+=("$(resolve_agent_dir codex "$INSTALL_SCOPE")")
    fi
    if [[ "$AGENT_MODE" == "claude" || "$AGENT_MODE" == "all" ]]; then
      DESTS+=("$(resolve_agent_dir claude "$INSTALL_SCOPE")")
    fi
    if [[ "$AGENT_MODE" == "zed" || "$AGENT_MODE" == "all" ]]; then
      DESTS+=("$(resolve_agent_dir zed "$INSTALL_SCOPE")")
    fi
    ;;
  dest)
    DESTS+=("$DEST_SKILLS_DIR")
    ;;
  *)
    echo "error: unexpected install scope: $INSTALL_SCOPE" >&2
    exit 1
    ;;
esac

for DEST_SKILLS_DIR in "${DESTS[@]}"; do
  DEST_PATH="${DEST_SKILLS_DIR%/}/${DEST_NAME}"

  mkdir -p "$DEST_SKILLS_DIR"

  if [[ -e "$DEST_PATH" || -L "$DEST_PATH" ]]; then
    if [[ "$INSTALL_MODE" == "symlink" && -L "$DEST_PATH" ]]; then
      CURRENT_TARGET="$(readlink "$DEST_PATH")"
      if [[ "$CURRENT_TARGET" == "$REPO_DIR" ]]; then
        echo "orion-skills is already installed at: $DEST_PATH"
        continue
      fi
    fi

    if [[ "$FORCE" -ne 1 ]]; then
      echo "error: destination already exists: $DEST_PATH" >&2
      echo "hint: rerun with --force to replace it" >&2
      exit 1
    fi

    rm -rf "$DEST_PATH"
  fi

  if [[ "$INSTALL_MODE" == "symlink" ]]; then
    ln -s "$REPO_DIR" "$DEST_PATH"
  else
    cp -R "$REPO_DIR" "$DEST_PATH"
  fi

  echo "Installed orion-skills to: $DEST_PATH"
done

echo "Agents: $AGENT_MODE"
echo "Scope: $INSTALL_SCOPE"
echo "Mode: $INSTALL_MODE"
echo "Restart your agent session to pick up new skills."
