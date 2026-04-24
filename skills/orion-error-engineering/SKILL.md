---
name: orion-error-engineering
description: "Use when working with the Rust crate orion-error: adopting it in services, defining OrionError enums, choosing UvsReason categories, adding StructError context, using IntoAs/ErrorWrapAs/ErrorConv correctly, integrating report/snapshot/bridge APIs, or fixing stale 0.6-era orion-error examples."
---

# Orion Error Engineering

Use this skill for source-accurate work with the `orion-error` Rust crate.

## First Checks

1. Locate the crate root. In this workspace it is usually `orion-error/`.
2. Treat `src/`, `tests/`, and compiling examples as source of truth.
3. For `0.7.x`, prefer `orion_error::prelude::*` plus small layered imports.
4. When behavior changes, verify with `cargo test --all-features -- --test-threads=1` from the crate root.

## Current API Facts

- Package line is `0.7.x`, Rust 2021.
- Main runtime carrier: `StructError<R>`.
- New domain reason enums should usually derive `OrionError` instead of manually assembling `Display`, `ErrorCode`, `ErrorIdentityProvider`, and `DomainReason`.
- Stable external identity is `ErrorIdentity.code`, not the legacy numeric `ErrorCode`.
- Public protocol naming is now `Exposure*`, not `ErrorPolicy*`.
- `StructError<R>` no longer directly implements `std::error::Error`.
- Standard-error ecosystem boundaries go through explicit bridge APIs such as `as_std()`, `into_std()`, `into_boxed_std()`, and `into_dyn_std()`.
- Prefer layered imports when the module benefits from explicit boundaries:
  - `runtime::*`
  - `conversion::*`
  - `report::*`
  - `snapshot::*`
  - `bridge::*`
  - `reason::*`
  - `testcase::*`
- `compat_prelude::*` and `compat_traits::*` only exist for legacy `owe(...)` / `err_wrap(...)` maintenance.

## Recommended 0.7 Workflow

1. Define a domain enum with `#[derive(OrionError)]`.
2. Give business variants stable `#[orion_error(identity = "...")]` identities.
3. Keep a transparent `Uvs(UvsReason)` variant for shared infrastructure categories.
4. Use `OperationContext::doing(...)` plus `record_field(...)` / `record_meta(...)` for structured context.
5. For a normal `Result<T, E>` entering the structured system the first time, prefer `into_as(reason, detail)`.
6. For an upstream `Result<T, StructError<R1>>` that only changes reason type, use `err_conv()`.
7. For an upstream `Result<T, StructError<R1>>` where the upper layer wants a new semantic boundary, use `wrap_as(reason, detail)`.
8. For real underlying errors, prefer explicit source APIs:
   - `with_std_source(...)`
   - `with_struct_source(...)`
   - `source_std(...)`
   - `source_struct(...)`
9. For stable machine export, prefer `snapshot().stable_export()`.
10. For human diagnostics and redaction, prefer `report()`, `render(...)`, `render_redacted(...)`, `exposure_snapshot(...)`, and `http_response(...)`.

## Decision Tree

- Upstream is `Result<T, E>` and `E` is a supported non-structured error entering the system the first time: use `into_as(...)`.
- Upstream is `Result<T, StructError<R1>>` and the upper layer only remaps reason type: use `err_conv()`.
- Upstream is `Result<T, StructError<R1>>` and the upper layer wants a new semantic boundary with preserved lower structured source: use `wrap_as(...)`.
- You are attaching a plain standard error directly while building a `StructError`: use `with_std_source(...)` or `builder.source_std(...)`.
- You are attaching a lower `StructError<_>` as structured source: use `with_struct_source(...)` or `builder.source_struct(...)`.
- A boundary requires `std::error::Error`: use `as_std()`, `into_std()`, `into_boxed_std()`, or `into_dyn_std()` instead of assuming `StructError<R>` itself is a standard error.
- Use legacy `owe(...)`, `owe_*()`, `err_wrap(...)`, `with_source(...)`, `want(...)`, or `with(...)` only when maintaining old code.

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
- `advanced_prelude::*` is for protocol/schema tests and migration verification, not normal business modules.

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
  - `http_response(...)`
  - `rpc_response(...)`
  - `cli_response(...)`
  - `log_response(...)`

## Logging And Features

- Default features include `log` and `derive`.
- Optional features include `tracing`, `serde`, `serde_json`, `anyhow`, and `toml`.
- `OperationContext` still carries logging helpers.
- Prefer current context APIs such as `doing(...)`, `record_field(...)`, `record_meta(...)`, and `with_context(...)` in examples and migration advice.

## Stale-Doc Guardrails

- Do not teach `thiserror`-only reason enums as the preferred `0.7` style; prefer `#[derive(OrionError)]`.
- Do not present `ErrorPolicy*` or `policy_*` as current public APIs.
- Do not assume `StructError<R>` implements `std::error::Error` directly.
- Do not recommend `owe_*()` as the default path for new code.
- Do not route a `StructError<_>` back through `into_as(...)`.
- Do not treat `ErrorCode` as the primary external identity; use stable identity / `ErrorIdentity.code`.
- Do not recommend public field-name constants for report/snapshot JSON shapes; these are not part of the stable public API.
- If docs disagree with `src/`, tests, or examples in `orion-error`, follow the source and tests.

## References

Read `references/patterns.md` when you need copyable Rust templates for `0.7.x`.
