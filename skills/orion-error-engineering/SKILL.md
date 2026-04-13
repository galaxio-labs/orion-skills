---
name: orion-error-engineering
description: Use when working with the Rust crate orion-error: adopting it in services, defining DomainReason error enums, choosing UvsReason categories, adding StructError context, using ErrorOwe/ErrorConv conversions, integrating log/tracing/serde features, fixing stale orion-error API examples, or reviewing orion-error code and tests.
---

# Orion Error Engineering

Use this skill for efficient, source-accurate work with the `orion-error` Rust crate.

## First Checks

1. Locate the crate root. In this workspace it is usually `orion-error/`.
2. Treat `src/` and compiling examples/tests as source of truth. Some docs have stale APIs.
3. Prefer `use orion_error::prelude::*;` for app code unless the file already imports names explicitly.
4. Verify with `cargo test --all-features -- --test-threads=1` from the crate root when behavior changes.

## Current API Facts

- Package version observed: `0.6.0`, Rust 2021.
- Main type: `StructError<R>` where `R: DomainReason`.
- `DomainReason` is implemented automatically for suitable reason types; normally define an enum with `thiserror::Error`, `PartialEq`, `Clone`, and `From<UvsReason>`.
- `ErrorCode` defaults to `500`; implement it explicitly for service-facing enums.
- `UvsReason::*_error()` constructors take no message argument. Put original messages in `StructError::with_detail(...)`, builder `.detail(...)`, or `.owe_*()` conversion detail.
- Use `OperationContext`/`WithContext` plus `ContextRecord::record` for structured key/value context. Avoid new code using deprecated `ctx.with(...)` and `ctx.with_path(...)`.
- Use `op_context!("target")` when automatic call-site `module_path!()` is useful for logging.

## Common Workflow

1. Define a domain enum with a `Uvs(UvsReason)` variant and custom variants for meaningful business cases.
2. Implement `ErrorCode` so custom variants get stable service codes and `Uvs` delegates to `uvs.error_code()`.
3. Use `StructError::builder(reason).detail(...).context_ref(&ctx).finish()` for locally created errors with rich detail.
4. Use `.owe_*()?` to convert non-structured `Result<T, E: Display>` into `StructError<R>`.
5. Use `.err_conv()?` to convert `Result<T, StructError<R1>>` into `Result<T, StructError<R2>>` when `R2: From<R1>`.
6. Add `.want("operation").with(&ctx)` at layer boundaries to preserve the operation target and request identifiers.
7. At service boundaries, inspect `error_code()`, `category_name()`, `is_retryable()`, and `is_high_severity()` when the reason is `UvsReason` or delegates to it.

## Category Selection

- `owe_validation` / `ValidationError` / `100`: invalid input, parsing, schema, format, constraint checks.
- `owe_biz` / `BusinessError` / `101`: expected domain rule violations and state conflicts.
- `UvsReason::not_found_error()` / `102`: missing record, file, object, or identity.
- `UvsReason::permission_error()` / `103`: authn/authz failures.
- `owe_logic` / `LogicError` / `104`: internal invariant bugs, not user mistakes.
- `owe_rule` / `RunRuleError` / `105`: rule engine or runtime rule failure.
- `owe_data` / `DataError` / `200`: data corruption, serialization, DB data processing.
- `owe_sys` / `SystemError` / `201`: OS, filesystem, mutex poisoning, process-level failure.
- `owe_net` / `NetworkError` / `202`: connectivity, DNS, HTTP transport failure.
- `owe_res` / `ResourceError` / `203`: capacity, memory, disk, pool exhaustion.
- `owe_timeout` / `TimeoutError` / `204`: deadline exceeded.
- `owe_conf` / `ConfigError(Core)` / `300`: missing or invalid config.
- `UvsReason::external_error()` / `301`: third-party dependency or remote service failure.

## Logging And Features

- Default feature includes `log`; optional features are `log`, `tracing`, and `serde`.
- Use `with_auto_log()` on `OperationContext` to emit a Drop-time result log. Default result is failure; call `mark_suc()` or use `scoped_success()` on success paths.
- Use `ctx.info/debug/warn/error/trace(...)` or `ctx.log_*` aliases for explicit logs. These are no-ops without a logging feature.
- Do not enable both `log` and `tracing` casually; the code prefers tracing when enabled.

## Stale-Doc Guardrails

- Do not copy examples that call `UvsReason::validation_error("message")` or similar; constructors take no arguments.
- Do not introduce new code using deprecated `with_exit_log`, `with`, or `with_path`; use `with_auto_log` and `record`.
- If README/tutorial examples disagree with `src/core/*.rs` or tests, follow the source and tests.

## References

Read `references/patterns.md` when you need copyable Rust templates or a compact API map.
