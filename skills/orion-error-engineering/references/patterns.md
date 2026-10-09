# Orion Error Patterns

Copy these as 0.9.x-oriented templates. Prefer `prelude::*` for the main path and layered imports when a module needs to make boundaries explicit.

> Examples that use `#[derive(From)]` rely on `derive_more`; add
> `derive_more = { version = "2", features = ["from"] }` to `[dependencies]`.
> `to_err()` comes from `conversion::ToStructError` (not `prelude::*`), so import it where needed.

## Minimal Domain Error

```rust
use derive_more::From;
use orion_error::{
    conversion::ToStructError,
    prelude::*,
    runtime::OperationContext,
};

#[derive(Debug, Clone, PartialEq, From, OrionError)]
enum AppReason {
    #[orion_error(identity = "biz.invalid_request")]
    InvalidRequest,
    #[orion_error(identity = "biz.entity_not_found")]
    EntityNotFound,
    #[orion_error(transparent)]
    General(UnifiedReason),
}

pub type AppError = StructError<AppReason>;
```

New code should usually derive `OrionError` instead of hand-writing `Display`, `DomainReason`, `ErrorCode`, and `ErrorIdentityProvider`.

Reasons should normally be unit enum variants. Keep dynamic diagnostics on `StructError`, not inside the reason:

```rust
// Prefer this:
Reason::StorageFull
    .to_err()
    .with_detail(payload)

// Or when converting a source error:
result.source_err(Reason::StorageFull, payload)

// Avoid this for diagnostics:
Reason::StorageFull(payload)
```

## Local Error Construction

```rust
use orion_error::{
    conversion::ToStructError,
    prelude::*,
    runtime::OperationContext,
};

fn validate(id: &str) -> Result<(), AppError> {
    let ctx = OperationContext::doing("validate entity")
        .with_field("entity_id", id)
        .with_meta("component.name", "entity_service");

    if id.is_empty() {
        return Err(
            AppReason::InvalidRequest
                .to_err()
                .with_detail("entity_id is empty")
                .with_context(&ctx),
        );
    }

    Ok(())
}
```

For a single reason value, prefer `reason.to_err()` over `StructError::from(reason)` in new examples.

## Operation Logging

Lifecycle logging is **data + guard**, not a `Drop` on the context. Build pure data, then arm a non-`Clone` guard, and mark the result:

```rust
use orion_error::runtime::OperationContext;

fn renew(id: &str) -> Result<(), AppError> {
    let mut guard = OperationContext::doing("renew").with_auto_log();
    let mut scope = guard.scope(); // default: failure, safe with `?`
    do_renew(id)?;                 // early return -> fail! on drop
    scope.mark_success();          // success -> suc! on drop
    Ok(())
}

// Attach the operation to an error as data (no extra log):
let _ = build_error().with_context(&guard);
```

`with_auto_log()` returns `runtime::AutoLogGuard` (non-`Clone`); it logs `suc!`/`fail!`/`cancel!` exactly once on drop. Attaching via `&guard` copies data only; use `guard.into_context()` to disarm. Avoid `scoped_success()` in `?`-heavy code. See `references/logging.md` for the full set of patterns and 0.8→0.9 migration notes.

## Converting Foreign Errors Into The Structured System

```rust
use orion_error::prelude::*;

fn load_config() -> Result<String, StructError<UnifiedReason>> {
    std::fs::read_to_string("config.toml")
        .source_err(UnifiedReason::core_conf(), "read config failed")
        .doing("read config")
}
```

Default entry is `source_err(reason, detail)`, not old `into_as(...)` / `.owe_*()` paths.

For downstream custom raw `StdError` types, opt in with `interop::raw_source(...)` plus `RawStdError`.

For any `StdError` that doesn't implement `UnstructuredSource` (e.g. `git2::Error`, `reqwest::Error`), use `source_raw_err(reason, detail)`:

```rust
use orion_error::prelude::*;

fn clone_repo() -> Result<(), StructError<UnifiedReason>> {
    git2::Repository::open(".")
        .source_raw_err(UnifiedReason::data_error(), "open repo")
}
```

When the relevant feature is enabled, `anyhow::Error`, `serde_json::Error`, and `toml` errors can use `source_err(...)` directly because the crate provides bridges for them.

## Migrating Existing Error Code

When upgrading old code, do the API migration before the reason-shape cleanup:

1. Upgrade `orion-error` and imports.
2. Replace old `.owe()`, `owe_*()`, `into_as(...)`, `upcast()`, `wrap_as(...)`, `err_wrap(...)`, `want(...)`, and `with(...)`.
3. Convert boundary errors with `source_err(...)`, `source_raw_err(...)`, or `conv_err()`.
4. Keep `Reason::X(payload)` temporarily if changing it would create broad constructor churn.
5. After tests stabilize, migrate to unit variants and move payload information to detail/context/field/meta/source.

Pure wrapping `map_err` should usually become `source_err(...)` or `source_raw_err(...)`:

```rust
// Before:
foo().map_err(|e| ExecReason::Io.to_err().with_detail(e.to_string()))?;

// After, for supported source types such as std::io::Error:
foo().source_err(ExecReason::Io, "read config")?;

// After, for third-party StdError boundaries without a dedicated bridge:
foo().source_raw_err(ExecReason::system_error(), "call http api")?;
```

Keep `map_err` for business branching, rewritten user messages, or extra structured context:

```rust
let port = raw.parse::<u32>().map_err(|err| {
    let ctx = OperationContext::doing("parse port").with_field("raw_port", raw);

    ExecReason::Args
        .to_err()
        .with_detail(format!("bad port: {err}"))
        .with_context(ctx)
})?;
```

## Converting Between Layers

```rust
use derive_more::From;
use orion_error::{
    conversion::ConvErr,
    prelude::*,
    runtime::OperationContext,
};

#[derive(Debug, Clone, PartialEq, From, OrionError)]
enum RepoReason {
    #[orion_error(identity = "sys.repo_missing")]
    Missing,
    #[orion_error(transparent)]
    General(UnifiedReason),
}

#[derive(Debug, Clone, PartialEq, From, OrionError)]
enum ServiceReason {
    #[orion_error(identity = "biz.entity_not_found")]
    EntityNotFound,
    #[orion_error(transparent)]
    General(UnifiedReason),
}

impl From<RepoReason> for ServiceReason {
    fn from(value: RepoReason) -> Self {
        match value {
            RepoReason::Missing => ServiceReason::EntityNotFound,
            RepoReason::General(reason) => ServiceReason::General(reason),
        }
    }
}

fn service_call(id: &str) -> Result<Entity, StructError<ServiceReason>> {
    let ctx = OperationContext::doing("service_call").with_field("entity_id", id);

    repo_get(id)
        .doing("repo_get")
        .with_context(&ctx)
        .conv_err()
}
```

Use `conv_err()` only for reason-only conversion. If the upper layer wants a new semantic boundary while preserving the lower structured error as source, use `source_err(...)`:

```rust
use orion_error::prelude::*;

fn service_call(id: &str) -> Result<Entity, StructError<ServiceReason>> {
    repo_get(id)
        .source_err(ServiceReason::system_error(), "repo call failed")
}
```

`err_conv()` is a deprecated compatibility alias; new code should use `conv_err()`.

## Source Attachment

Prefer the `Result`-level entry point for first entry:

```rust
use orion_error::prelude::*;

fn persist() -> Result<(), StructError<UnifiedReason>> {
    do_write().source_err(UnifiedReason::system_error(), "write failed")
}
```

When you must attach a source while building a `StructError` directly, use the builder's downstream-callable methods:

```rust
use orion_error::prelude::*;

fn persist() -> Result<(), StructError<UnifiedReason>> {
    do_write().map_err(|err| {
        StructError::builder(UnifiedReason::system_error())
            .detail("write failed")
            .source_std(err)   // raw StdError
            .finish()
    })
}
```

`source_std(...)` takes a raw `StdError`; `source_struct(...)` takes a lower `StructError<_>`. `with_source(...)` and `builder.source(...)` are not downstream-callable (they carry a `pub(crate)` trait bound), and `with_std_source(...)` / `with_struct_source(...)` are `pub(crate)` — treat those as crate-internal only.

## Interop With Standard Error

```rust
let owned_std = err.clone().into_std();
let borrowed_std = err.as_std();
let boxed_std = err.into_boxed_std();
let dyn_std = err.into_dyn_std();
```

When an API requires `std::error::Error`, use explicit interop APIs. Do not assume `StructError<R>` itself implements `std::error::Error`.

## Report / Protocol / Exposure

```rust
use orion_error::protocol::DefaultExposurePolicy;

let exposure_policy = DefaultExposurePolicy;
let report = err.report();
let rendered = report.render();
let proto = err.exposure(&exposure_policy);
let user_debug = proto.render_user_debug();
let http = proto.to_http_error_json()?;
let id = err.identity_snapshot();
```

Protocol projection uses `exposure(...)` / `into_exposure(...)` and `ErrorProtocolSnapshot`. Stable external identity is `ErrorIdentity.code`, not legacy numeric `ErrorCode`.

## Validation Commands

Run from `orion-error/`:

```bash
cargo fmt --all
cargo clippy --all-targets --all-features -- -D warnings
cargo test --all-features -- --test-threads=1
cargo run --example order_case
cargo run --example logging_example --features log
cargo run --example autolog_guard --features log
mdbook build docs/en
mdbook build docs/zh
```
