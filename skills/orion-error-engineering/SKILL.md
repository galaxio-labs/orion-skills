---
name: orion-error-engineering
description: "Use when working with the Rust crate orion-error: adopting it in services, defining DomainReason error enums, choosing UvsReason categories, adding StructError context, using ErrorOweSource/ErrorConv/ErrorWrap correctly, integrating log/tracing/serde features, fixing stale orion-error API examples, or reviewing orion-error code and tests."
---

# Orion Error Engineering

Use this skill for efficient, source-accurate work with the `orion-error` Rust crate.

## First Checks

1. Locate the crate root. In this workspace it is usually `orion-error/`.
2. Treat `src/` and compiling examples/tests as source of truth. Some docs have stale APIs.
3. Prefer `use orion_error::prelude::*;` for app code unless the file already imports names explicitly.
4. Verify with `cargo test --all-features -- --test-threads=1` from the crate root when behavior changes.

## Current API Facts

- Package version observed: `0.6.1`, Rust 2021.
- Main type: `StructError<R>` where `R: DomainReason`.
- `DomainReason` is implemented automatically for suitable reason types; normally define an enum with `thiserror::Error`, `PartialEq`, `Clone`, and `From<UvsReason>`.
- `ErrorCode` defaults to `500`; implement it explicitly for service-facing enums.
- `UvsReason::*_error()` constructors take no message argument. Put original messages in `StructError::with_detail(...)`, builder `.detail(...)`, `.owe_*_source()`, or `.with_source(...)`.
- Use `OperationContext`/`WithContext` plus `ContextRecord::record` for structured key/value context. Avoid new code using deprecated `ctx.with(...)` and `ctx.with_path(...)`.
- Use `op_context!("target")` when automatic call-site `module_path!()` is useful for logging.
- `OperationContext::want("...")` means the outermost goal for this call. Chained `.want("...")` on an error appends an inner path segment.
- Recommended readers are `target_main()` for the outer goal and `target_path()` for the full path. `target()` is only a compatibility alias.
- Real source preservation is supported through `with_source(...)`, `owe_source(...)`, `owe_*_source()`, `wrap(...)`, and `err_wrap(...)`.
- For observability, prefer `source_frames()` over compatibility summaries like `source_chain()` / `source_message`.

## Common Workflow

1. Define a domain enum with a `Uvs(UvsReason)` variant and custom variants for meaningful business cases.
2. Implement `ErrorCode` so custom variants get stable service codes and `Uvs` delegates to `uvs.error_code()`.
3. Use `StructError::builder(reason).detail(...).context_ref(&ctx).finish()` for locally created errors with rich detail.
4. When converting a normal `Result<T, E>`, prefer `.owe_*_source()?` if `E: std::error::Error`; use legacy `.owe_*()?` only for `Display`-only values.
5. Use `.err_conv()?` to convert `Result<T, StructError<R1>>` into `Result<T, StructError<R2>>` when `R2: From<R1>`.
6. Use `.err_wrap(reason)?` when the upper layer wants a new reason boundary but still needs the lower `StructError` preserved as `source`.
7. Add `.want("operation").with(&ctx)` at layer boundaries to preserve the outer goal plus the full inner path and request identifiers.
8. At service boundaries, inspect `error_code()`, `category_name()`, `is_retryable()`, and `is_high_severity()` when the reason is `UvsReason` or delegates to it.

## Recommended Decision Tree

- Upstream is `Result<T, E>` and `E: std::error::Error`: prefer `owe_*_source()` or `owe_source(...)`.
- Upstream is `Result<T, E>` and `E` is only `Display`: use `owe_*()` or `owe(...)` as a compatibility path.
- Upstream is `Result<T, StructError<R1>>` and the upper layer only remaps reason type: prefer `err_conv()`.
- Upstream is `Result<T, StructError<R1>>` and the upper layer wants a new semantic boundary: prefer `err_wrap(...)`.
- Avoid routing `StructError<_>` back through `.owe_*()` or `.owe_*_source()`.

## Category Selection

- `owe_validation_source` / `ValidationError` / `100`: invalid input, parsing, schema, format, constraint checks.
- `owe_biz_source` / `BusinessError` / `101`: expected domain rule violations and state conflicts.
- `UvsReason::not_found_error()` / `102`: missing record, file, object, or identity.
- `UvsReason::permission_error()` / `103`: authn/authz failures.
- `owe_logic_source` / `LogicError` / `104`: internal invariant bugs, not user mistakes.
- `owe_rule_source` / `RunRuleError` / `105`: rule engine or runtime rule failure.
- `owe_data_source` / `DataError` / `200`: data corruption, serialization, DB data processing.
- `owe_sys_source` / `SystemError` / `201`: OS, filesystem, mutex poisoning, process-level failure.
- `owe_net_source` / `NetworkError` / `202`: connectivity, DNS, HTTP transport failure.
- `owe_res_source` / `ResourceError` / `203`: capacity, memory, disk, pool exhaustion.
- `owe_timeout_source` / `TimeoutError` / `204`: deadline exceeded.
- `owe_conf_source` / `ConfigError(Core)` / `300`: missing or invalid config.
- `UvsReason::external_error()` / `301`: third-party dependency or remote service failure.

## Logging And Features

- Default feature includes `log`; optional features are `log`, `tracing`, and `serde`.
- Use `with_auto_log()` on `OperationContext` to emit a Drop-time result log. Default result is failure; call `mark_suc()` or use `scoped_success()` on success paths.
- Use `ctx.info/debug/warn/error/trace(...)` or `ctx.log_*` aliases for explicit logs. These are no-ops without a logging feature.
- Do not enable both `log` and `tracing` casually; the code prefers tracing when enabled.

## Stale-Doc Guardrails

- Do not copy examples that call `UvsReason::validation_error("message")` or similar; constructors take no arguments.
- Do not introduce new code using deprecated `with_exit_log`, `with`, or `with_path`; use `with_auto_log` and `record`.
- Do not recommend `operation_want()`; it has been removed.
- Do not teach `target()` as the preferred getter; prefer `target_main()` and `target_path()`.
- Do not default to `.owe_*()` for normal Rust errors; default to `.owe_*_source()`.
- Do not recommend consuming only `source_chain()` for governance. Prefer `source_frames()`.
- If README/tutorial examples disagree with `src/core/*.rs` or tests, follow the source and tests.

## References

Read `references/patterns.md` when you need copyable Rust templates or a compact API map.
