# Changelog

## 0.2.0 - 2026-10-09

- Added `zed` as a first-class agent target, installing to `~/.agents/skills` (global) and `.agents/skills` (project).
- Updated `orion-error-engineering` for the orion-error 0.9 logging model: the `OperationContext` (pure `Clone` data, no `Drop`) vs `AutoLogGuard` (non-`Clone` drop guard) split, the recommended `scope()` + `mark_success()` pattern, and attaching context to errors via `&guard`/`into_context()`.
- Added `orion-error-engineering/references/logging.md` with copyable operation-logging templates and 0.8→0.9 migration notes.

## 0.1.0

- Added the initial Orion skills collection.
- Added `version.txt` for explicit skill collection versioning.
- Updated the installer so copy mode is the default; symlink mode remains available with `--symlink`.
- Updated `orion-error-engineering` guidance for `to_err`, `source_err`, `source_raw_err`, and `conv_err`.
- Added migration guidance for existing error systems, including legacy API replacement, `anyhow::Result` boundaries, `map_err` cleanup, and unit-enum reason convergence.
