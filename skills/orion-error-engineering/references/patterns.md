# Orion Error Patterns

## Minimal Domain Error

```rust
use derive_more::From;
use orion_error::{
    prelude::*,
    reason::UvsReason,
    runtime::OperationContext,
};

#[derive(Debug, Clone, PartialEq, From, OrionError)]
enum AppReason {
    #[orion_error(identity = "biz.invalid_request")]
    InvalidRequest,
    #[orion_error(identity = "biz.entity_not_found")]
    EntityNotFound,
    #[orion_error(transparent)]
    Uvs(UvsReason),
}

pub type AppError = StructError<AppReason>;
```

新代码里，优先让 `OrionError` derive 生成 reason 相关能力，而不是手写 `thiserror::Error` + 多个 trait impl。

## Local Error Construction

```rust
use orion_error::{
    prelude::*,
    reason::UvsReason,
    runtime::OperationContext,
};

fn validate(id: &str) -> Result<(), AppError> {
    let mut ctx = OperationContext::doing("validate entity");
    ctx.record_field("entity_id", id);
    ctx.record_meta("component.name", "entity_service");

    if id.is_empty() {
        return Err(
            StructError::from(AppReason::InvalidRequest)
                .with_detail("entity_id is empty")
                .with_context(&ctx),
        );
    }

    Ok(())
}
```

## Converting Foreign Errors Into The Structured System

```rust
use orion_error::{
    prelude::*,
    reason::UvsReason,
};

fn load_config() -> Result<String, StructError<UvsReason>> {
    std::fs::read_to_string("config.toml")
        .into_as(UvsReason::core_conf(), "read config failed")
}
```

默认主路径是 `into_as(...)`，而不是旧的 `.owe_*()`。

如果要显式接入下游自定义 raw `StdError`，使用 `interop::raw_source(...)`。

## Converting Between Layers

```rust
use derive_more::From;
use orion_error::{
    prelude::*,
    reason::UvsReason,
    runtime::OperationContext,
    conversion::ErrorConv,
};

#[derive(Debug, Clone, PartialEq, From, OrionError)]
enum RepoReason {
    #[orion_error(identity = "sys.repo_missing")]
    Missing,
    #[orion_error(transparent)]
    Uvs(UvsReason),
}

#[derive(Debug, Clone, PartialEq, From, OrionError)]
enum ServiceReason {
    #[orion_error(identity = "biz.entity_not_found")]
    EntityNotFound,
    #[orion_error(transparent)]
    Uvs(UvsReason),
}

impl From<RepoReason> for ServiceReason {
    fn from(value: RepoReason) -> Self {
        match value {
            RepoReason::Missing => ServiceReason::EntityNotFound,
            RepoReason::Uvs(reason) => ServiceReason::Uvs(reason),
        }
    }
}

fn service_call(id: &str) -> Result<Entity, StructError<ServiceReason>> {
    let mut ctx = OperationContext::doing("service_call");
    ctx.record_field("entity_id", id);

    repo_get(id)
        .doing("repo_get")
        .with_context(&ctx)
        .err_conv()
}
```

`err_conv()` 只用于 reason 类型转换，不建立新的语义边界。

如果上层想建立新的语义边界，同时保留下层结构化 source：

```rust
use orion_error::{
    prelude::*,
    reason::UvsReason,
};

fn service_call(id: &str) -> Result<Entity, StructError<ServiceReason>> {
    repo_get(id)
        .wrap_as(ServiceReason::Uvs(UvsReason::external_error()), "repo call failed")
}
```

## Source Attachment

```rust
use orion_error::reason::UvsReason;
use orion_error::StructError;

fn persist() -> Result<(), StructError<UvsReason>> {
    do_write().map_err(|err| {
        StructError::from(UvsReason::system_error())
            .with_detail("write failed")
            .with_source(err)
    })
}
```

`with_source(...)` 是当前推荐主路径。它会自动处理普通 `StdError` 和下层
`StructError<_>` source。`with_std_source(...)` / `with_struct_source(...)`
只在测试、调试或需要显式表达 source 通道时使用。

## Interop With Standard Error

```rust
let owned_std = err.clone().into_std();
let borrowed_std = err.as_std();
let boxed_std = err.into_boxed_std();
```

需要进入 `std::error::Error` 生态时，走 interop API，不要默认把 `StructError<R>` 当成标准错误类型本身。

## Report / Snapshot / Exposure

```rust
let exposure_policy = DefaultExposurePolicy;
let report = err.report();
let proto = err.exposure_snapshot(&exposure_policy);
let text = proto.render_user_debug();
let snapshot = err.snapshot().stable_export();
let http = proto.to_http_error_json()?;
```

当前协议命名统一是 `Exposure*`，不是 `ErrorPolicy*`。

## Validation Commands

Run from `orion-error/`:

```bash
cargo fmt --all
cargo clippy --all-targets --all-features -- -D warnings
cargo test --all-features -- --test-threads=1
cargo run --example order_case
cargo run --example logging_example --features log
```
