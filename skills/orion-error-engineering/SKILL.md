---
name: orion-error-engineering
description: "Use when working with the Rust crate orion-error: adopting it in services, defining OrionError enums, choosing UvsReason categories, adding StructError context, using IntoAs/ErrorWrapAs/ErrorConv correctly, integrating report/snapshot/interop APIs, or fixing stale 0.6/0.7-era orion-error examples."
---

# Orion Error Engineering

Use this skill for source-accurate work with the `orion-error` Rust crate.

## First Checks

1. Locate the crate root. In this workspace it is usually `orion-error/`.
2. Treat `src/`, `tests/`, and compiling examples as source of truth.
3. For `0.8.x`, prefer `orion_error::prelude::*` plus small layered imports.
4. When behavior changes, verify with `cargo test --all-features -- --test-threads=1` from the crate root.

## Current API Facts

- Package line is `0.8.x`, Rust 2021.
- Main runtime carrier: `StructError<R>`.
- New domain reason enums should usually derive `OrionError` instead of manually assembling `Display`, `ErrorCode`, `ErrorIdentityProvider`, and `DomainReason`.
- Stable external identity is `ErrorIdentity.code`, not the legacy numeric `ErrorCode`.
- Public protocol naming is now `Exposure*`, not `ErrorPolicy*`.
- `StructError<R>` no longer directly implements `std::error::Error`.
- Standard-error ecosystem boundaries go through explicit interop APIs such as `as_std()`, `into_std()`, `into_boxed_std()`, and `into_dyn_std()`.
- Prefer layered imports when the module benefits from explicit boundaries:
  - `runtime::*`
  - `conversion::*`
  - `report::*`
  - `snapshot::*`
  - `protocol::*`
  - `interop::*`
  - `reason::*`
  - `dev::testing::*`
- Legacy `owe(...)`, `owe_*()`, `err_wrap(...)`, `want(...)`, and `with(...)` paths are removed from the current primary API.

## Recommended 0.8 Workflow

1. Define a domain enum with `#[derive(OrionError)]`.
2. Give business variants stable `#[orion_error(identity = "...")]` identities.
3. Keep a transparent `Uvs(UvsReason)` variant for shared infrastructure categories.
4. Use `OperationContext::doing(...)` plus `record_field(...)` / `record_meta(...)` for structured context.
5. For a normal `Result<T, E>` entering the structured system the first time, prefer `into_as(reason, detail)`.
6. For an upstream `Result<T, StructError<R1>>` that only changes reason type, use `err_conv()`.
7. For an upstream `Result<T, StructError<R1>>` where the upper layer wants a new semantic boundary, use `wrap_as(reason, detail)`.
8. For real underlying errors, prefer unified source APIs:
   - `with_source(...)`
   - `StructErrorBuilder::source(...)`
   These auto-route raw `StdError` and lower `StructError<_>` sources.
9. For stable machine export, prefer `snapshot().stable_export()`.
10. For human diagnostics and redaction, prefer `report()`, `render(...)`, `render_redacted(...)`, `exposure_snapshot(...)`, and `to_*_error_json()` when `serde_json` is enabled.

## Decision Tree

- Upstream is `Result<T, E>` and `E` is a supported non-structured error entering the system the first time: use `into_as(...)`.
- Upstream is `Result<T, StructError<R1>>` and the upper layer only remaps reason type: use `err_conv()`.
- Upstream is `Result<T, StructError<R1>>` and the upper layer wants a new semantic boundary with preserved lower structured source: use `wrap_as(...)`.
- You are attaching any source directly while building a `StructError`: use `with_source(...)` or `builder.source(...)`.
- You are intentionally testing or documenting source classification internals: `with_std_source(...)`, `with_struct_source(...)`, `builder.source_std(...)`, and `builder.source_struct(...)` remain explicit lower-level APIs.
- A boundary requires `std::error::Error`: use `as_std()`, `into_std()`, `into_boxed_std()`, or `into_dyn_std()` instead of assuming `StructError<R>` itself is a standard error.
- If you see legacy `owe(...)`, `owe_*()`, `err_wrap(...)`, `want(...)`, or `with(...)` in examples, treat that material as stale and migrate to the current workflow.

## Domain Enum Guidance

- Prefer `#[derive(OrionError)]` on enums or structs used as reasons.
- Use explicit stable identities for business-facing variants.
- Keep the `Uvs(UvsReason)` transparent variant to reuse shared category / retry / severity semantics.
- Root-visible `ErrorCode` remains valid, but treat it as a compatibility numeric code rather than the primary external identity.

## Import Guidance

- Default for new application code:
  - `use orion_error::prelude::*;`
  - then add small layered imports such as `reason::UvsReason` or `runtime::OperationContext`
- Prefer explicit layered imports when reviewing architecture boundaries.
- Avoid broad root imports except for the small primary-path names.
- `dev::prelude::*` is for protocol/schema tests and migration verification, not normal business modules.

## Exposure, Report, Snapshot

- Protocol/redaction APIs are centered on:
  - `DefaultExposurePolicy`
  - `ExposurePolicy`
  - `ExposureDecision`
  - `ExposureView`
- Stable export path:
  - `snapshot()`
  - `stable_export()`
  - `to_stable_snapshot_json()` when `serde_json` is enabled
- Human/report path:
  - `report()`
  - `render(...)`
  - `render_redacted(...)`
- Protocol projection path:
  - `identity_snapshot()`
  - `exposure_snapshot(...)`
  - `to_http_error_json()`
  - `to_rpc_error_json()`
  - `to_cli_error_json()`
  - `to_log_error_json()`

## Logging And Features

- Default features include `log` and `derive`.
- Optional features include `tracing`, `serde`, `serde_json`, `anyhow`, and `toml`.
- `OperationContext` still carries logging helpers.
- Prefer current context APIs such as `doing(...)`, `record_field(...)`, `record_meta(...)`, and `with_context(...)` in examples and migration advice.

## Stale-Doc Guardrails

- Do not teach `thiserror`-only reason enums as the preferred `0.8` style; prefer `#[derive(OrionError)]`.
- Do not present `ErrorPolicy*` or `policy_*` as current public APIs.
- Do not assume `StructError<R>` implements `std::error::Error` directly.
- Do not recommend `owe_*()` as the default path for new code.
- Do not recommend `with_std_source(...)` / `with_struct_source(...)` as the normal source attachment path; prefer `with_source(...)`.
- Do not route a `StructError<_>` back through `into_as(...)`.
- Do not treat `ErrorCode` as the primary external identity; use stable identity / `ErrorIdentity.code`.
- Do not recommend public field-name constants for report/snapshot JSON shapes; these are not part of the stable public API.
- If docs disagree with `src/`, tests, or examples in `orion-error`, follow the source and tests.

## References

Read `references/patterns.md` when you need copyable Rust templates for `0.8.x`.
