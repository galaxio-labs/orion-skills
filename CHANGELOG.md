# Changelog

## Unreleased

- Added `zed` as a first-class agent target, installing to `~/.agents/skills` (global) and `.agents/skills` (project).

## 0.1.0

- Added the initial Orion skills collection.
- Added `version.txt` for explicit skill collection versioning.
- Updated the installer so copy mode is the default; symlink mode remains available with `--symlink`.
- Updated `orion-error-engineering` guidance for `to_err`, `source_err`, `source_raw_err`, and `conv_err`.
- Added migration guidance for existing error systems, including legacy API replacement, `anyhow::Result` boundaries, `map_err` cleanup, and unit-enum reason convergence.
