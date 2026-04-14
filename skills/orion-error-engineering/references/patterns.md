# Orion Error Patterns

## Minimal Domain Error

```rust
use derive_more::From;
use orion_error::{ErrorCode, StructError, UvsReason};
use thiserror::Error;

#[derive(Debug, Error, PartialEq, Clone, From)]
pub enum AppReason {
    #[error("invalid request")]
    InvalidRequest,
    #[error("entity not found")]
    EntityNotFound,
    #[error("{0}")]
    Uvs(UvsReason),
}

impl ErrorCode for AppReason {
    fn error_code(&self) -> i32 {
        match self {
            Self::InvalidRequest => 1000,
            Self::EntityNotFound => 1001,
            Self::Uvs(uvs) => uvs.error_code(),
        }
    }
}

pub type AppError = StructError<AppReason>;
```

`DomainReason` is automatically available when trait bounds are satisfied, so an empty manual impl is usually unnecessary.

## Local Error Construction

```rust
use orion_error::{ContextRecord, OperationContext, StructError};

fn validate(id: &str) -> Result<(), AppError> {
    let mut ctx = OperationContext::want("validate entity");
    ctx.record("entity_id", id);

    if id.is_empty() {
        return Err(StructError::builder(AppReason::InvalidRequest)
            .detail("entity_id is empty")
            .context_ref(&ctx)
            .finish());
    }

    Ok(())
}
```

## Converting Foreign Errors

```rust
use orion_error::{ErrorOweSource, StructError, UvsReason};

fn load_config() -> Result<String, StructError<UvsReason>> {
    std::fs::read_to_string("config.toml").owe_conf_source()
}

fn call_remote() -> Result<String, StructError<UvsReason>> {
    http_call().owe_net_source()
}
```

Prefer `.owe_*_source()` for normal Rust error types so the real source chain is preserved.
Legacy `.owe_*()` only copies the display string into `detail`.

## Converting Between Layers

```rust
use orion_error::{
    ContextRecord, ErrorConv, ErrorWith, OperationContext, StructError, UvsReason,
};

impl From<RepoReason> for ServiceReason {
    fn from(value: RepoReason) -> Self {
        match value {
            RepoReason::Missing => ServiceReason::Uvs(UvsReason::not_found_error()),
            RepoReason::Uvs(uvs) => ServiceReason::Uvs(uvs),
        }
    }
}

fn service_call(id: &str) -> Result<Entity, StructError<ServiceReason>> {
    let mut ctx = OperationContext::want("service_call");
    ctx.record("entity_id", id);

    repo_get(id)
        .want("repo_get")
        .with(&ctx)
        .err_conv()
}
```

Use `.err_conv()` only when the target reason implements `From<source reason>`.

If the upper layer wants a brand-new reason boundary instead of a reason-type mapping:

```rust
use orion_error::{ErrorWrap, StructError, UvsReason};

fn service_call(id: &str) -> Result<Entity, StructError<ServiceReason>> {
    repo_get(id)
        .err_wrap(ServiceReason::Uvs(UvsReason::external_error()))
}
```

## Logging Scope

```rust
use orion_error::{op_context, ContextRecord};

fn handle(order_id: &str) -> Result<(), AppError> {
    let mut ctx = op_context!("handle order").with_auto_log();
    ctx.record("order_id", order_id);

    do_work(order_id)?;
    ctx.mark_suc();
    Ok(())
}
```

For scoped success:

```rust
let mut ctx = op_context!("handle order").with_auto_log();
{
    let mut scope = ctx.scoped_success();
    scope.record("order_id", order_id);
    do_work(order_id)?;
}
```

## Validation Commands

Run from `orion-error/`:

```bash
cargo fmt --all -- --check
cargo clippy --all-targets --all-features -- -D warnings
cargo test --all-features -- --test-threads=1
cargo run --example order_case
cargo run --example logging_example --features log
```
