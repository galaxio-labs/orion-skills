# Orion Error — Operation Logging (0.9)

Copy these as the sanctioned 0.9 operation-logging patterns. The core idea: a
**pure data** type (`OperationContext`) and a **non-`Clone` drop guard**
(`AutoLogGuard`) play separate roles, so cloning or attaching the operation as
data can never duplicate or defer the log.

> Traceability: this is the fix for
> <https://github.com/galaxio-labs/orion-error/issues/64>. In 0.8, `with_auto_log()`
> returned an armed `OperationContext` whose `Clone`/`Drop` combined data and a
> side effect; 0.9 splits them.

## Roles

| Type | Role | `Clone`? | `Drop` side effect? |
| --- | --- | --- | --- |
| `OperationContext` | operation data (fields, path, result) | yes | no |
| `AutoLogGuard` (`runtime::AutoLogGuard`) | owns the data, writes the outcome log | **no** | yes (once) |
| `OperationScope<'a>` | marks the result of a borrowed context | no | no (marks only) |

## Features

```toml
[dependencies]
orion-error = { version = "0.9", features = ["log"] }      # default backend
# or
orion-error = { version = "0.9", features = ["tracing"] }  # prefers tracing
```

Default features include `log` and `derive`. When both `log` and `tracing` are
enabled, `tracing` wins.

## Pattern 1 — data, then arm

```rust
use orion_error::runtime::OperationContext;

let ctx = OperationContext::doing("renew")
    .with_field("gateway_id", gateway_id)
    .with_meta("component.name", "credential_service");

// Arm only where lifecycle logging is wanted.
let guard = ctx.with_auto_log();
do_renew()?;
guard.mark_success(); // else the default `Fail` logs `fail!` on drop
```

`op_context!("renew")` is the same thing with `module_path!()` attached.

## Pattern 2 — recommended fallible flow (`scope()` + `?`)

`scope()` starts in the **failure** state, so an early `?` return skips
`mark_success()` and the failure is logged correctly. Prefer this for anything
that uses `?`.

```rust
use orion_error::runtime::OperationContext;

fn renew(gateway_id: &str) -> Result<(), AppError> {
    let mut guard = OperationContext::doing("renew credential")
        .with_auto_log()
        .with_field("gateway_id", gateway_id);

    let mut scope = guard.scope();          // default: failure
    let cred = fetch_credential(gateway_id)?; // early return -> fail! on drop
    store_credential(cred)?;                  // early return -> fail! on drop
    scope.mark_success();                     // only on success -> suc!
    Ok(())
}
```

## Pattern 3 — `scoped_success()` only when failures are explicit

`scoped_success()` defaults to success, so it is **not** safe with `?`. Use it
only when every failure branch calls `mark_failure()` (or `cancel()`).

```rust
let mut guard = OperationContext::doing("validate").with_auto_log();
{
    let mut scope = guard.scoped_success();
    if !check_order() {
        scope.mark_failure(); // record the failure explicitly
    }
}
```

## Pattern 4 — attach the operation to an error (data only)

Attach through a shared reference; this copies data and emits **no** log. The
guard stays the single log owner.

```rust
use orion_error::conversion::ToStructError;
use orion_error::runtime::OperationContext;

let guard = OperationContext::doing("renew").with_auto_log();

let value = fetch(gateway_id)
    .map_err(|e| e.with_context(&guard))?; // data copy; no extra log
guard.mark_success();
```

There is intentionally **no** by-value `with_context(guard)` — moving the guard
into the error would defer/repeat the log. `AutoLogGuard` also has no
`From<AutoLogGuard> for OperationContext` for the same reason.

## Pattern 5 — disarm and keep only the data

```rust
let guard = OperationContext::doing("renew").with_auto_log();
let data: OperationContext = guard.into_context(); // no log; plain data
```

Equivalent data-only copies: `ctx.clone()` (when you hold the data), or
`let data: OperationContext = (&guard).into();`.

## Pattern 6 — guard builders and result markers

```rust
use orion_error::runtime::{AutoLogGuard, OperationContext};

let guard: AutoLogGuard = OperationContext::doing("renew")
    .with_auto_log()
    .with_field("gateway_id", gateway_id)   // consuming builder -> Self
    .with_meta("component.name", "svc")
    .with_mod_path("credential::renew");

let mut guard = guard;
guard.mark_success();  // suc!
guard.mark_failure();  // back to fail! (default)
guard.cancel();        // cancel!
// `guard.record(...)`, `guard.info(...)`, `guard.scope()`, `guard.scoped_success()`
// all work through Deref/DerefMut to OperationContext.
```

`OperationContext::mark_fail()` resets a data context's result to failure.

## Migration from 0.8

```rust
// 0.8 and 0.9 — same code, same behavior (guard derefs to the context).
let mut ctx = OperationContext::doing("download").with_auto_log();
ctx.record("url", url);
ctx.mark_suc();
```

What changes:

- `with_auto_log()` returns `AutoLogGuard`, not `OperationContext`.
- Storing/returning that result **as `OperationContext`** no longer compiles → use
  `into_context()` or keep the guard scoped.
- `OperationContext` no longer has `Drop` / `exit_log`; attach `&guard` instead of
  an armed context when you want the context on an error.

## Anti-patterns

- Per-layer `error!` / `info!` logging instead of sparse lifecycle logs + boundary
  projection.
- Moving an `AutoLogGuard` into an error (or storing it in a long-lived struct) to
  "log later".
- `scoped_success()` in `?`-heavy code.
- Treating `OperationContext` as a `Drop` guard — it is pure data.

## Validation

From `orion-error/`:

```bash
cargo run --example autolog_guard --features log
cargo test --all-features -- --test-threads=1
```
